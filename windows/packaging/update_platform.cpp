#include "packaging/update_platform.hpp"
#ifdef _WIN32
#include "packaging/package_io.hpp"
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <softpub.h>
#include <wincrypt.h>
#include <wintrust.h>

#include <algorithm>
#include <deque>
#include <fstream>
#include <map>
#include <mutex>
#include <span>
#include <stdexcept>
#include <utility>
#include <vector>

namespace endfield::packaging::updates {
namespace fs = std::filesystem;
namespace {
std::wstring wide(std::string_view text) {
    if (text.empty()) return {};
    const int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(), static_cast<int>(text.size()), nullptr, 0);
    if (size <= 0) throw std::invalid_argument("Invalid UTF-8 text");
    std::wstring out(static_cast<std::size_t>(size), L'\0');
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(), static_cast<int>(text.size()), out.data(), size);
    return out;
}
std::string narrow(std::wstring_view text) {
    if (text.empty()) return {};
    const int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
    std::string out(static_cast<std::size_t>(std::max(size, 0)), '\0');
    if (size > 0) WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size, nullptr, nullptr);
    return out;
}
std::string lowerASCII(std::string s) {
    for (auto& c : s) if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    return s;
}
bool samePath(const fs::path& a, const fs::path& b) {
    std::error_code e1, e2;
    const auto x = fs::weakly_canonical(a, e1), y = fs::weakly_canonical(b, e2);
    if (e1 || e2) return false;
    auto l = x.native(), r = y.native();
    while (l.size() > 3 && (l.back() == L'\\' || l.back() == L'/')) l.pop_back();
    while (r.size() > 3 && (r.back() == L'\\' || r.back() == L'/')) r.pop_back();
    return CompareStringOrdinal(l.c_str(), static_cast<int>(l.size()), r.c_str(), static_cast<int>(r.size()), TRUE) == CSTR_EQUAL;
}
using Failure = TransportResponse::Failure;
} // namespace

// No networking implementation exists in the local-only build.
struct WinHttpTransport::Impl {std::deque<std::pair<std::uint64_t,Completion>> queued;std::uint64_t next{1};};
WinHttpTransport::WinHttpTransport(Options):impl_(std::make_shared<Impl>()){}
WinHttpTransport::~WinHttpTransport()=default;
std::uint64_t WinHttpTransport::start(TransportRequest,Completion done){auto id=impl_->next++;impl_->queued.emplace_back(id,std::move(done));return id;}
void WinHttpTransport::cancel(std::uint64_t id)noexcept{auto& q=impl_->queued;std::erase_if(q,[id](const auto& v){return v.first==id;});}
std::size_t WinHttpTransport::drain(){auto ready=std::move(impl_->queued);impl_->queued.clear();for(auto& entry:ready){TransportResponse response;response.failure=Failure::network;entry.second(std::move(response));}return ready.size();}
std::optional<double> WinHttpTransport::nextDeadline()const{return {};}
bool WinHttpTransport::deadline(double){return false;}
std::size_t WinHttpTransport::active()const{return impl_->queued.size();}
bool WinHttpTransport::sessionOpen()const noexcept{return false;}
std::uint64_t WinHttpTransport::sessionOpens()const noexcept{return 0;}

// --- Installed copy, verification, hand-off -----------------------------------------------
fs::path runningExecutable() {
    std::wstring buffer(32768, L'\0');
    const auto n = GetModuleFileNameW(nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    if (!n || n >= buffer.size()) throw std::runtime_error("The running executable cannot be located");
    buffer.resize(n);
    return fs::path(buffer);
}
bool installedCopy(const fs::path& executable, const ProductVersion& current, std::wstring_view uninstallKey) {
    try {
        if (CompareStringOrdinal(executable.filename().c_str(), -1, L"Aster.exe", -1, TRUE) != CSTR_EQUAL) return false;
        const auto folder = executable.parent_path();
        std::ifstream input(folder / std::string(installManifestName), std::ios::binary);
        if (!input) return false;
        std::string bytes;
        bytes.resize(maximumManifestBytes + 1);
        input.read(bytes.data(), static_cast<std::streamsize>(bytes.size()));
        bytes.resize(static_cast<std::size_t>(input.gcount()));
        if (bytes.size() > maximumManifestBytes) return false;
        const auto manifest = decodeInstallManifest(bytes);
        if (!(manifest.version == current)) return false;
        HKEY key{};
        if (RegOpenKeyExW(HKEY_CURRENT_USER, std::wstring(uninstallKey).c_str(), 0, KEY_QUERY_VALUE, &key) != ERROR_SUCCESS) return false;
        std::wstring location(MAX_PATH * 4, L'\0');
        DWORD size = static_cast<DWORD>(location.size() * sizeof(wchar_t));
        const auto status = RegGetValueW(key, nullptr, L"InstallLocation", RRF_RT_REG_SZ, nullptr, location.data(), &size);
        RegCloseKey(key);
        if (status != ERROR_SUCCESS || size < sizeof(wchar_t)) return false;
        location.resize(size / sizeof(wchar_t) - 1);
        return samePath(fs::path(location), folder);
    } catch (...) {
        return false;
    }
}
std::optional<std::string> authenticodeSigner(const fs::path& file) {
    WINTRUST_FILE_INFO info{};
    info.cbStruct = sizeof info;
    info.pcwszFilePath = file.c_str();
    WINTRUST_DATA data{};
    data.cbStruct = sizeof data;
    data.dwUIChoice = WTD_UI_NONE;
    data.fdwRevocationChecks = WTD_REVOKE_NONE;
    data.dwUnionChoice = WTD_CHOICE_FILE;
    data.pFile = &info;
    data.dwStateAction = WTD_STATEACTION_VERIFY;
    data.dwProvFlags = WTD_CACHE_ONLY_URL_RETRIEVAL;
    GUID action = WINTRUST_ACTION_GENERIC_VERIFY_V2;
    const LONG status = WinVerifyTrust(static_cast<HWND>(INVALID_HANDLE_VALUE), &action, &data);
    std::optional<std::string> signer;
    if (status == ERROR_SUCCESS)
        if (auto* provider = WTHelperProvDataFromStateData(data.hWVTStateData))
            if (auto* sgnr = WTHelperGetProvSignerFromChain(provider, 0, FALSE, 0); sgnr && sgnr->csCertChain && sgnr->pasCertChain && sgnr->pasCertChain[0].pCert) {
                wchar_t name[512]{};
                if (CertGetNameStringW(sgnr->pasCertChain[0].pCert, CERT_NAME_SIMPLE_DISPLAY_TYPE, 0, nullptr, name, 512) > 1) signer = narrow(name);
            }
    data.dwStateAction = WTD_STATEACTION_CLOSE;
    WinVerifyTrust(static_cast<HWND>(INVALID_HANDLE_VALUE), &action, &data);
    return signer;
}
void verifySetup(const fs::path& setup, const std::string& sha256, const ProductVersion& expected, const fs::path& running) {
    if (lowerASCII(fileSha256Hex(setup)) != lowerASCII(sha256)) throw PackageError("The download does not match its published SHA-256");
    {
        const auto payload = SetupPayload::open(setup); // verifies the payload hash and manifest
        const auto& m = payload.manifest();
        if (!(m.version == expected)) throw PackageError("The download installs " + m.version.display() + ", not " + expected.display());
        if (!m.complete) throw PackageError("The download is an incomplete developer package");
        if (m.architecture != "x64") throw PackageError("The download is not an x64 package");
    }
    // Publisher continuity once builds are signed (none are yet).
    if (const auto signer = running.empty() ? std::nullopt : authenticodeSigner(running)) {
        const auto other = authenticodeSigner(setup);
        if (!other || *other != *signer) throw PackageError("The download is not signed by this build's publisher");
    }
}
std::shared_ptr<void> holdSetup(const fs::path& setup, const std::string& sha256) {
    HANDLE handle = CreateFileW(setup.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL | FILE_FLAG_SEQUENTIAL_SCAN, nullptr);
    if (handle == INVALID_HANDLE_VALUE) throw PackageError("The verified download cannot be opened");
    std::shared_ptr<void> held(handle, [](void* h) { CloseHandle(h); });
    Sha256Stream hash;
    std::vector<std::uint8_t> buffer(1 << 20);
    while (true) {
        DWORD read{};
        if (!ReadFile(handle, buffer.data(), static_cast<DWORD>(buffer.size()), &read, nullptr)) throw PackageError("The verified download cannot be read");
        if (read == 0) break;
        hash.update(std::span(buffer.data(), read));
    }
    const auto digest = hash.finish();
    if (hex(digest) != lowerASCII(sha256)) throw PackageError("The verified download changed before installation");
    return held;
}
std::wstring commandLineArgument(std::wstring_view value) {
    std::wstring out = L"\"";
    std::size_t backslashes = 0;
    for (const auto c : value) {
        if (c == L'\\') { ++backslashes; out += c; continue; }
        if (c == L'"') out.append(backslashes + 1, L'\\');
        backslashes = 0;
        out += c;
    }
    out.append(backslashes, L'\\');
    return out + L"\"";
}
namespace {
struct ExitNotice { HWND window{}; UINT message{}; WPARAM wParam{}; };
VOID CALLBACK setupExitedCallback(PVOID data, BOOLEAN) {
    const auto* n = static_cast<ExitNotice*>(data);
    PostMessageW(n->window, n->message, n->wParam, 0);
}
class LaunchedSetup final : public SetupProcess {
public:
    LaunchedSetup(HANDLE process, std::unique_ptr<ExitNotice> notice) : process_(process), notice_(std::move(notice)) {
        if (!RegisterWaitForSingleObject(&wait_, process_, setupExitedCallback, notice_.get(), INFINITE, WT_EXECUTEONLYONCE)) wait_ = nullptr;
    }
    ~LaunchedSetup() override {
        if (wait_) UnregisterWaitEx(wait_, INVALID_HANDLE_VALUE); // waits for a running callback
        CloseHandle(process_);
    }
    LaunchedSetup(const LaunchedSetup&) = delete;
    LaunchedSetup& operator=(const LaunchedSetup&) = delete;
    std::optional<int> exitCode() const override {
        if (WaitForSingleObject(process_, 0) != WAIT_OBJECT_0) return std::nullopt;
        DWORD code{};
        if (!GetExitCodeProcess(process_, &code)) return 1;
        return static_cast<int>(code);
    }
private:
    HANDLE process_{};
    HANDLE wait_{};
    std::unique_ptr<ExitNotice> notice_;
};
} // namespace
std::unique_ptr<SetupProcess> launchSetup(const fs::path& setup, const std::vector<std::string>& arguments, void* window, std::uint32_t message,
                                          std::uintptr_t wParam, const ForegroundGrant& grant) {
    std::wstring command = commandLineArgument(setup.native());
    for (const auto& a : arguments) command += L" " + commandLineArgument(wide(a));
    const auto folder = setup.parent_path();
    // Setup outlives this run (it closes and restarts EndfieldHUD): leave a
    // job that would end it with us when the job allows breaking away. It
    // starts suspended until it holds this run's right to take the
    // foreground, which it passes on to the Aster it reopens (--open).
    auto started = startWithForeground(setup, command, folder, CREATE_BREAKAWAY_FROM_JOB, grant);
    if (!started && GetLastError() == ERROR_ACCESS_DENIED) started = startWithForeground(setup, command, folder, 0, grant);
    if (!started) throw std::runtime_error("Setup could not be started (" + std::to_string(GetLastError()) + ")");
    auto notice = std::make_unique<ExitNotice>();
    notice->window = static_cast<HWND>(window);
    notice->message = message;
    notice->wParam = static_cast<WPARAM>(wParam);
    return std::make_unique<LaunchedSetup>(static_cast<HANDLE>(started->process), std::move(notice));
}
} // namespace endfield::packaging::updates
#endif
