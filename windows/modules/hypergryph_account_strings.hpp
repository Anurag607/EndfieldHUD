#pragma once
#include "core/localization.hpp"
#include <string>
#include <string_view>

// Account text with the Windows credential-store wording. Two Mac strings
// name the Mac's Keychain, which does not exist on Windows (credentials live
// in a DPAPI current-user record, native/hypergryph_account_vault.*). Windows
// wording replaces only those references, in all five languages; every other
// string is the unchanged Mac text from the shared catalog. `mac` keeps the
// Mac text byte-for-byte (oracle replays compare against the Mac sources).
namespace endfield::modules::hypergryph {
enum class AccountWording {windows,mac};
inline constexpr std::string_view macConsentDetail=
    "Sign in to the official website in a private session. Aster will save only this community session in this Mac’s Keychain to read your game profile. Your password and passport token are not collected. This is an unofficial integration";
inline constexpr std::string_view macConsentDetailChinese=
    "Sign in to the official website in a private session. Aster will save only this community session in this Mac’s Keychain to read your game profile. Your password and passport token are not collected. This is an unofficial integration";
inline constexpr std::string_view macVaultFailure="Keychain could not be updated. Try again";
inline constexpr std::string_view macVaultFailureChinese="Keychain could not be updated. Try again";
std::string accountText(std::string_view english,std::string_view chinese,core::Language,AccountWording);

// Windows only: the official sign-in needs the Microsoft Edge WebView2
// Runtime (Evergreen), which Aster does not bundle. The Mac signs in
// through WKWebView, which is always present, so these texts have no Mac
// counterpart; they appear only when the loader finds no installed runtime.
// The explanation page links to Microsoft's official download page (opened
// in the user's browser) instead of shipping the bootstrapper.
inline constexpr std::string_view webView2DownloadURL="https://developer.microsoft.com/microsoft-edge/webview2/#download-section";
struct WebView2RuntimeStrings {
    std::string title,detail,site,downloadLabel,checkLabel,stillMissing; // explanation page in the login window
    std::string status;                                                  // Account face status line after the page closes
};
WebView2RuntimeStrings webView2RuntimeStrings(core::Language);
}
