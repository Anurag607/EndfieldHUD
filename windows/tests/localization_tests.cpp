#include "core/localization.hpp"
#include <array>
#include <iostream>
#include <stdexcept>
using namespace endfield::core;
void check(bool value) { if (!value) throw std::runtime_error("English interface contract failed"); }
int main() {
    try {
        const std::array<std::string_view, 2> preferences{"fr-FR", "de-DE"};
        check(resolveLanguage(preferences) == Language::english);
        check(languageFromSetting("retired-selection") == Language::english);
        check(languageSetting(Language::system) == "english");
        for (auto choice : {Language::system, Language::english}) {
            check(localized("Local files", "unused", choice) == "Local files");
            check(!isCJK(choice) && !regionNaming(choice));
        }
        const std::array<std::string_view, 2> values{"{1}", "Unicode \xF0\x9F\x8C\xB1"};
        check(renderTranslation("{0}: {1}", values) == "{1}: Unicode \xF0\x9F\x8C\xB1");
        check(!renderTranslation("{3}", values));
        check(!renderTranslation("{0}", values));
        std::cout << "English interface and safe placeholder contracts passed\n";
        return 0;
    } catch (const std::exception& error) { std::cerr << error.what() << '\n'; return 1; }
}
