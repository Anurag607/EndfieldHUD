#include "native/font_resources.hpp"
#include <array>
#include <stdexcept>
#include <iostream>
using namespace endfield::core;
using namespace endfield::native;
int main() {
    try {
        const std::array<std::string_view, 2> preferences{"fr-FR", "de-DE"};
        if (firstRegion(preferences) != TextRegion::han) throw std::runtime_error("Glyph fallback must not select an interface language");
        for (auto choice : {Language::system, Language::english}) {
            if (regionNaming(choice) || regionFor(choice, TextRegion::hangul) != TextRegion::han)
                throw std::runtime_error("Interface language must remain English");
        }
        // Explicit script metadata remains available for Unicode user documents.
        if (regionFromTag("zh-Hant") != TextRegion::hanVariant || regionFromTag("ja") != TextRegion::kana)
            throw std::runtime_error("Unicode font script tags must remain readable");
        if (layerSystemFontFamily(LayerFontLanguage::hangul).empty()) throw std::runtime_error("Missing font fallback");
        std::cout << "English interface and Unicode font fallback passed\n";
        return 0;
    } catch (const std::exception& error) { std::cerr << error.what() << '\n'; return 1; }
}
