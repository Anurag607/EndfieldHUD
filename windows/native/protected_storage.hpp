#pragma once
#include <cstddef>
#include <filesystem>
#include <optional>
#include <string>
#include <string_view>

// Shared existing Windows storage protections for local classified documents.
// No service account, sign-in, network or credential-cache implementation.
namespace endfield::native {
#ifdef _WIN32
void writeOwnerOnlyFile(const std::filesystem::path&, const std::string&);
bool restrictToOwner(const std::filesystem::path&);
std::optional<std::string> readBoundedFile(const std::filesystem::path&, std::size_t maximum);
bool ownerOnly(const std::filesystem::path&);
std::string protectForCurrentUser(std::string_view plain, std::string_view entropy, const wchar_t* description);
std::string unprotectForCurrentUser(std::string_view blob, std::string_view entropy);
#endif
}
