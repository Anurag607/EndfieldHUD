#include "native/hypergryph_account_transport.hpp"
#ifdef _WIN32
#include <deque>
#include <utility>

namespace endfield::native {
namespace h = modules::hypergryph;

// Compatibility adapter: keep owner-thread delivery without creating a network
// session. Existing callers receive an unavailable result through normal drain.
struct WinHttpAccountTransport::Impl {
    std::deque<std::function<void()>> posted;
    std::function<void()> notify;
};

AccountResponseHead classifyAccountResponseHead(
    int, std::optional<unsigned long long>, std::size_t, bool,
    std::optional<std::string>, bool) {
    return {h::Error{h::ErrorKind::transport}, false};
}

WinHttpAccountTransport::WinHttpAccountTransport(Options options)
    : impl_(std::make_shared<Impl>()) {
    impl_->notify = std::move(options.notify);
}
WinHttpAccountTransport::~WinHttpAccountTransport() = default;

h::RequestHandle WinHttpAccountTransport::start(
    h::HttpRequest, std::function<void(h::HttpOutcome)> done) {
    post([done = std::move(done)] { done({h::Error{h::ErrorKind::transport}}); });
    return {};
}

h::RequestHandle WinHttpAccountTransport::startImage(
    const std::string&, std::size_t, std::function<void(h::HttpOutcome)> done) {
    post([done = std::move(done)] { done({h::Error{h::ErrorKind::transport}}); });
    return {};
}

void WinHttpAccountTransport::post(std::function<void()> callback) {
    const bool needsWake = impl_->posted.empty();
    impl_->posted.push_back(std::move(callback));
    if (needsWake && impl_->notify) impl_->notify();
}

std::size_t WinHttpAccountTransport::drain() {
    auto ready = std::move(impl_->posted);
    impl_->posted.clear();
    for (auto& callback : ready) callback();
    return ready.size();
}

std::optional<double> WinHttpAccountTransport::nextDeadline() const { return {}; }
bool WinHttpAccountTransport::deadline(double) { return false; }
std::size_t WinHttpAccountTransport::activeRequests() const { return 0; }
void WinHttpAccountTransport::setRetained(bool) {}
WinHttpAccountTransport::SessionStats WinHttpAccountTransport::sessionStats() const {
    return {};
}
} // namespace endfield::native
#endif
