#include "native/protected_storage.hpp"
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <aclapi.h>
#include <dpapi.h>
#include <sddl.h>
#include <algorithm>
#include <cstdint>
#include <random>
#include <stdexcept>
#include <vector>

namespace endfield::native {
namespace {
[[noreturn]] void fail(const char* why) {throw std::runtime_error(why);}
struct Handle {HANDLE value{INVALID_HANDLE_VALUE};~Handle(){if(value!=INVALID_HANDLE_VALUE&&value) CloseHandle(value);}};
struct Local {void* value{};~Local(){if(value) LocalFree(value);}};
std::vector<std::uint8_t> currentUserSid() {
    Handle token;if(!OpenProcessToken(GetCurrentProcess(),TOKEN_QUERY,&token.value)) fail("Current user token is unavailable");
    DWORD size{};GetTokenInformation(token.value,TokenUser,nullptr,0,&size);
    std::vector<std::uint8_t> buffer(size);
    if(!size||!GetTokenInformation(token.value,TokenUser,buffer.data(),size,&size)) fail("Current user SID is unavailable");
    const auto* user=reinterpret_cast<const TOKEN_USER*>(buffer.data());
    const DWORD length=GetLengthSid(user->User.Sid);std::vector<std::uint8_t> sid(length);
    if(!CopySid(length,sid.data(),user->User.Sid)) fail("Current user SID copy failed");
    return sid;
}
// Owner-only, protected (non-inherited) DACL: the Windows equivalent of 0600.
struct OwnerOnlySecurity {
    std::vector<std::uint8_t> sid=currentUserSid();std::vector<std::uint8_t> acl;SECURITY_DESCRIPTOR descriptor{};SECURITY_ATTRIBUTES attributes{};
    OwnerOnlySecurity() {
        const DWORD size=sizeof(ACL)+sizeof(ACCESS_ALLOWED_ACE)+GetLengthSid(sid.data())-sizeof(DWORD);acl.resize(size);
        auto* list=reinterpret_cast<ACL*>(acl.data());
        if(!InitializeAcl(list,size,ACL_REVISION)||!AddAccessAllowedAce(list,ACL_REVISION,FILE_ALL_ACCESS,sid.data())) fail("Owner-only ACL could not be built");
        if(!InitializeSecurityDescriptor(&descriptor,SECURITY_DESCRIPTOR_REVISION)||!SetSecurityDescriptorDacl(&descriptor,TRUE,list,FALSE)||
           !SetSecurityDescriptorControl(&descriptor,SE_DACL_PROTECTED,SE_DACL_PROTECTED)) fail("Owner-only descriptor could not be built");
        attributes.nLength=sizeof attributes;attributes.lpSecurityDescriptor=&descriptor;attributes.bInheritHandle=FALSE;
    }
};
void ordinary(const std::filesystem::path& path,bool directory) {
    const DWORD attributes=GetFileAttributesW(path.c_str());
    if(attributes==INVALID_FILE_ATTRIBUTES) return;
    if(attributes&FILE_ATTRIBUTE_REPARSE_POINT) fail("Protected storage path must not be a reparse point");
    if(directory!=bool(attributes&FILE_ATTRIBUTE_DIRECTORY)) fail("Protected storage path has an unexpected type");
}
// Only the Protected storage directory itself is created owner-only; missing parents
// (normally the host already created the app root) keep inherited security.
void ensureDirectory(const std::filesystem::path& directory,bool ownerOnlyLeaf=true) {
    if(directory.empty()||!directory.is_absolute()||directory==directory.root_path()) fail("An explicit absolute protected storage directory is required");
    ordinary(directory,true);
    if(GetFileAttributesW(directory.c_str())!=INVALID_FILE_ATTRIBUTES) return;
    ensureDirectory(directory.parent_path(),false);
    bool created;
    if(ownerOnlyLeaf) {OwnerOnlySecurity security;created=CreateDirectoryW(directory.c_str(),&security.attributes)!=FALSE;}
    else created=CreateDirectoryW(directory.c_str(),nullptr)!=FALSE;
    if(!created&&GetLastError()!=ERROR_ALREADY_EXISTS) fail("Protected storage directory could not be created");
    ordinary(directory,true);
}
std::wstring randomSuffix() {
    std::random_device random;wchar_t buffer[32];swprintf_s(buffer,L"%08x%08x",random(),random());return buffer;
}
}

void writeOwnerOnlyFile(const std::filesystem::path& path,const std::string& bytes) {
    ensureDirectory(path.parent_path());ordinary(path,false);
    OwnerOnlySecurity security;
    auto temporary=path.parent_path()/(L"."+path.filename().wstring()+L"."+randomSuffix()+L".tmp");
    {
        Handle output;output.value=CreateFileW(temporary.c_str(),GENERIC_WRITE,0,&security.attributes,CREATE_NEW,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
        if(output.value==INVALID_HANDLE_VALUE) fail("Protected storage file could not be written");
        std::size_t offset{};
        while(offset<bytes.size()) {
            DWORD count{};const DWORD requested=static_cast<DWORD>(std::min<std::size_t>(bytes.size()-offset,1<<20));
            if(!WriteFile(output.value,bytes.data()+offset,requested,&count,nullptr)||!count) {CloseHandle(output.value);output.value=INVALID_HANDLE_VALUE;DeleteFileW(temporary.c_str());fail("Protected storage file write failed");}
            offset+=count;
        }
        if(!FlushFileBuffers(output.value)) {CloseHandle(output.value);output.value=INVALID_HANDLE_VALUE;DeleteFileW(temporary.c_str());fail("Protected storage file flush failed");}
    }
    if(!MoveFileExW(temporary.c_str(),path.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)) {DeleteFileW(temporary.c_str());fail("Protected storage file replacement failed");}
}
bool restrictToOwner(const std::filesystem::path& path) {
    ordinary(path,false);
    if(GetFileAttributesW(path.c_str())==INVALID_FILE_ATTRIBUTES) return false;
    OwnerOnlySecurity security;
    const DWORD result=SetNamedSecurityInfoW(const_cast<wchar_t*>(path.c_str()),SE_FILE_OBJECT,DACL_SECURITY_INFORMATION|PROTECTED_DACL_SECURITY_INFORMATION,
        nullptr,nullptr,reinterpret_cast<PACL>(security.acl.data()),nullptr);
    if(result!=ERROR_SUCCESS) fail("Protected storage file security could not be restricted");
    return true;
}
std::optional<std::string> readBoundedFile(const std::filesystem::path& path,std::size_t maximum) {
    ordinary(path,false);
    Handle input;input.value=CreateFileW(path.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
    if(input.value==INVALID_HANDLE_VALUE) {const auto error=GetLastError();if(error==ERROR_FILE_NOT_FOUND||error==ERROR_PATH_NOT_FOUND) return std::nullopt;fail("Protected storage file could not be opened");}
    LARGE_INTEGER size{};if(!GetFileSizeEx(input.value,&size)||size.QuadPart<0||static_cast<unsigned long long>(size.QuadPart)>maximum) fail("Protected storage file is too large");
    std::string bytes(static_cast<std::size_t>(size.QuadPart),'\0');std::size_t offset{};
    while(offset<bytes.size()) {DWORD count{};if(!ReadFile(input.value,bytes.data()+offset,static_cast<DWORD>(bytes.size()-offset),&count,nullptr)||!count) fail("Protected storage file read failed");offset+=count;}
    return bytes;
}
bool ownerOnly(const std::filesystem::path& path) {
    PACL dacl{};PSECURITY_DESCRIPTOR descriptor{};
    if(GetNamedSecurityInfoW(path.c_str(),SE_FILE_OBJECT,DACL_SECURITY_INFORMATION,nullptr,nullptr,&dacl,nullptr,&descriptor)!=ERROR_SUCCESS) return false;
    Local release;release.value=descriptor;
    SECURITY_DESCRIPTOR_CONTROL control{};DWORD revision{};
    if(!dacl||!GetSecurityDescriptorControl(descriptor,&control,&revision)||!(control&SE_DACL_PROTECTED)) return false;
    const auto sid=currentUserSid();
    ACL_SIZE_INFORMATION info{};if(!GetAclInformation(dacl,&info,sizeof info,AclSizeInformation)||info.AceCount==0) return false;
    for(DWORD i=0;i<info.AceCount;++i) {
        void* ace{};if(!GetAce(dacl,i,&ace)) return false;
        const auto* header=static_cast<ACE_HEADER*>(ace);
        if(header->AceType!=ACCESS_ALLOWED_ACE_TYPE) return false;
        const auto* allowed=static_cast<ACCESS_ALLOWED_ACE*>(ace);
        if(!EqualSid(const_cast<DWORD*>(&allowed->SidStart),const_cast<std::uint8_t*>(sid.data()))) return false;
    }
    return true;
}

std::string protectForCurrentUser(std::string_view plain,std::string_view salt,const wchar_t* description) {
    DATA_BLOB input{static_cast<DWORD>(plain.size()),reinterpret_cast<BYTE*>(const_cast<char*>(plain.data()))};
    DATA_BLOB extra{static_cast<DWORD>(salt.size()),reinterpret_cast<BYTE*>(const_cast<char*>(salt.data()))},output{};
    if(!CryptProtectData(&input,description,&extra,nullptr,nullptr,CRYPTPROTECT_UI_FORBIDDEN,&output)) fail("Data could not be protected for this user");
    std::string blob(reinterpret_cast<const char*>(output.pbData),output.cbData);LocalFree(output.pbData);return blob;
}
std::string unprotectForCurrentUser(std::string_view blob,std::string_view salt) {
    DATA_BLOB input{static_cast<DWORD>(blob.size()),reinterpret_cast<BYTE*>(const_cast<char*>(blob.data()))};
    DATA_BLOB extra{static_cast<DWORD>(salt.size()),reinterpret_cast<BYTE*>(const_cast<char*>(salt.data()))},output{};
    if(!CryptUnprotectData(&input,nullptr,&extra,nullptr,nullptr,CRYPTPROTECT_UI_FORBIDDEN,&output)) fail("Data could not be decrypted for this user");
    std::string plain(reinterpret_cast<const char*>(output.pbData),output.cbData);
    SecureZeroMemory(output.pbData,output.cbData);LocalFree(output.pbData);return plain;
}
}
#endif
