#include "core/localization.hpp"
#include <algorithm>
#include <array>
#include <charconv>
#include <stdexcept>
#include <vector>
namespace endfield::core {
namespace {
constexpr TranslationEntry entries[]{
#include "core/localization_catalog.inc"
};

}
std::optional<Language> languageFromSetting(std::string_view value) noexcept {
    // Every former UI-language preference migrates without rejecting the
    // remainder of the user's settings or exposing a non-English interface.
    return value == "system" ? Language::system : Language::english;
}
std::string_view languageSetting(Language) noexcept { return "english"; }
Language resolveLanguage(std::span<const std::string_view>) { return Language::english; }
bool isCJK(Language) noexcept { return false; }
std::string_view regionTag(TextRegion region) noexcept {
    switch(region) {
    case TextRegion::han: return "zh-Hans";
    case TextRegion::hanVariant: return "zh-Hant";
    case TextRegion::kana: return "ja";
    case TextRegion::hangul: return "ko";
    }
    return "en";
}
std::optional<TextRegion> regionFromTag(std::string_view tag) noexcept {
    for (const auto region : textRegions) if (regionTag(region) == tag) return region;
    return {};
}
std::optional<TextRegion> regionNaming(Language) noexcept { return {}; }
TextRegion firstRegion(std::span<const std::string_view>) { return TextRegion::han; }
TextRegion regionFor(Language, TextRegion) noexcept { return TextRegion::han; }
std::span<const TranslationEntry> translationCatalog()noexcept{return entries;}
const TranslationEntry*translationEntry(std::string_view english,std::string_view simplified)noexcept{
    const auto found=std::lower_bound(std::begin(entries),std::end(entries),std::pair{english,simplified},[](const auto&e,const auto&key){return e.english<key.first||(e.english==key.first&&e.alternate<key.second);});
    return found!=std::end(entries)&&found->english==english&&found->alternate==simplified?found:nullptr;
}
std::optional<std::string>renderTranslation(std::string_view value,std::span<const std::string_view>arguments){
    std::vector<bool>used(arguments.size());std::string result;result.reserve(value.size());std::size_t at{};
    while(at<value.size()){
        if(value[at]=='{'&&at+1<value.size()&&value[at+1]>='0'&&value[at+1]<='9'){
            std::size_t end=at+1;while(end<value.size()&&value[end]>='0'&&value[end]<='9')++end;
            if(end<value.size()&&value[end]=='}'){
                std::size_t index{};const auto parsed=std::from_chars(value.data()+at+1,value.data()+end,index);
                if(parsed.ec!=std::errc{}||index>=arguments.size())return{};
                result+=arguments[index];used[index]=true;at=end+1;continue;
            }
        }result+=value[at++];
    }
    if(std::find(used.begin(),used.end(),false)!=used.end())return{};return result;
}
std::string localized(std::string_view english,std::string_view,Language,std::span<const std::string_view>arguments){
    if (auto value = renderTranslation(english, arguments)) return *value;
    throw std::invalid_argument("Localization arguments do not match placeholders");
    }
}
