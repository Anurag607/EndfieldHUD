#include "native/desktop_backdrop.hpp"
#include "core/source_desktop_chrome.hpp"
#include <cassert>
#include <cmath>
#include <iostream>
int main() {
    for (bool dark : {false, true}) {
        const auto style = endfield::native::desktopBackdropStyle(dark);
        assert(style.tintWhite == 0);
        assert((style.vignetteAlpha == std::array<double, 3>{0, 0, 0}));
    }
    using endfield::core::source::desktopBaseDesignScale;
    const auto hd = desktopBaseDesignScale({0, 0, 1920, 1080});
    const auto uhd = desktopBaseDesignScale({0, 0, 3840, 2160});
    assert(std::abs(uhd - 2 * hd) < 1e-9);
    std::cout << "Portable backdrop and large-display scaling passed.\n";
}
