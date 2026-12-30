#include "modules/hypergryph_account_strings.hpp"
#include <array>

namespace endfield::modules::hypergryph {
namespace {
struct Variant {std::string_view english,simplified,traditional,japanese,korean;};
// Windows wording for the two Keychain references (same sentences otherwise).
constexpr Variant consent{
    "Sign in to the official website in a private session. Aster will save only this community session, encrypted for your Windows account on this PC, to read your game profile. Your password and passport token are not collected. This is an unofficial integration", "Sign in to the official website in a private session. Aster will save only this community session, encrypted for your Windows account on this PC, to read your game profile. Your password and passport token are not collected. This is an unofficial integration", "Sign in to the official website in a private session. Aster will save only this community session, encrypted for your Windows account on this PC, to read your game profile. Your password and passport token are not collected. This is an unofficial integration", "Sign in to the official website in a private session. Aster will save only this community session, encrypted for your Windows account on this PC, to read your game profile. Your password and passport token are not collected. This is an unofficial integration", "Sign in to the official website in a private session. Aster will save only this community session, encrypted for your Windows account on this PC, to read your game profile. Your password and passport token are not collected. This is an unofficial integration"};
constexpr Variant vault{
    "The saved sign-in could not be updated. Try again", "The saved sign-in could not be updated. Try again", "The saved sign-in could not be updated. Try again", "The saved sign-in could not be updated. Try again", "The saved sign-in could not be updated. Try again"};
// WebView2 Runtime explanation (Windows only; see the header).
constexpr Variant runtimeTitle{
    "Microsoft Edge WebView2 Runtime required", "Microsoft Edge WebView2 Runtime required", "Microsoft Edge WebView2 Runtime required", "Microsoft Edge WebView2 Runtime required", "Microsoft Edge WebView2 Runtime required"};
constexpr Variant runtimeDetail{
    "The official sign-in page opens in Microsoft Edge WebView2, which is not installed on this PC. Aster does not include it. Download the Evergreen Runtime from Microsoft’s official page, install it, then choose Check Again", "The official sign-in page opens in Microsoft Edge WebView2, which is not installed on this PC. Aster does not include it. Download the Evergreen Runtime from Microsoft’s official page, install it, then choose Check Again", "The official sign-in page opens in Microsoft Edge WebView2, which is not installed on this PC. Aster does not include it. Download the Evergreen Runtime from Microsoft’s official page, install it, then choose Check Again", "The official sign-in page opens in Microsoft Edge WebView2, which is not installed on this PC. Aster does not include it. Download the Evergreen Runtime from Microsoft’s official page, install it, then choose Check Again", "The official sign-in page opens in Microsoft Edge WebView2, which is not installed on this PC. Aster does not include it. Download the Evergreen Runtime from Microsoft’s official page, install it, then choose Check Again"};
constexpr Variant runtimeDownload{
    "Open Microsoft Download Page", "Open Microsoft Download Page", "Open Microsoft Download Page", "Open Microsoft Download Page", "Open Microsoft Download Page"};
constexpr Variant runtimeCheck{"Check Again", "Check Again", "Check Again", "Check Again", "Check Again"};
constexpr Variant runtimeStillMissing{
    "WebView2 Runtime is still not installed", "WebView2 Runtime is still not installed", "WebView2 Runtime is still not installed", "WebView2 Runtime is still not installed", "WebView2 Runtime is still not installed"};
constexpr Variant runtimeStatus{
    "Sign-in needs the Microsoft Edge WebView2 Runtime", "Sign-in needs the Microsoft Edge WebView2 Runtime", "Sign-in needs the Microsoft Edge WebView2 Runtime", "Sign-in needs the Microsoft Edge WebView2 Runtime", "Sign-in needs the Microsoft Edge WebView2 Runtime"};
std::string_view pick(const Variant& v,core::Language language) {
    switch(language) {
        case core::Language::simplifiedChinese: return v.simplified;
        case core::Language::traditionalChinese: return v.traditional;
        case core::Language::japanese: return v.japanese;
        case core::Language::korean: return v.korean;
        case core::Language::system: case core::Language::english: break;
    }
    return v.english;
}
}
std::string accountText(std::string_view english,std::string_view chinese,core::Language language,AccountWording wording) {
    if(wording==AccountWording::windows) {
        if(english==macConsentDetail&&chinese==macConsentDetailChinese) return std::string(pick(consent,language));
        if(english==macVaultFailure&&chinese==macVaultFailureChinese) return std::string(pick(vault,language));
    }
    return core::localized(english,chinese,language);
}
WebView2RuntimeStrings webView2RuntimeStrings(core::Language language) {
    const auto text=[language](const Variant& v){return std::string(pick(v,language));};
    return {text(runtimeTitle),text(runtimeDetail),std::string(webView2DownloadURL),text(runtimeDownload),text(runtimeCheck),text(runtimeStillMissing),text(runtimeStatus)};
}
}
