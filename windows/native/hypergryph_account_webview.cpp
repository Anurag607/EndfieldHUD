#include "native/hypergryph_account_webview.hpp"
#if defined(_WIN32) && defined(EHUD_HAS_WEBVIEW2)
namespace endfield::native {
namespace h = modules::hypergryph;

// No WebView2 environment, profile folder, page or credential bridge is created.
struct WebViewLoginPresenter::Impl {};

WebViewLoginPresenter::WebViewLoginPresenter(WebViewLoginOptions)
    : impl_(std::make_shared<Impl>()) {}
WebViewLoginPresenter::~WebViewLoginPresenter() = default;

std::optional<std::wstring> WebViewLoginPresenter::runtimeVersion() { return {}; }
void WebViewLoginPresenter::present(
    h::Region,
    std::function<void(std::optional<h::LoginResult>, h::LoginFailure)> done) {
    done(std::nullopt, h::LoginFailure::runtimeUnavailable);
}
void WebViewLoginPresenter::cancel() {}
bool WebViewLoginPresenter::isPresenting() const { return false; }
void WebViewLoginPresenter::setLanguage(core::Language) {}
void WebViewLoginPresenter::setAccent(const std::array<double, 3>&) {}
std::optional<double> WebViewLoginPresenter::nextDeadline() const { return {}; }
void WebViewLoginPresenter::deadline(double) {}

} // namespace endfield::native
#endif
