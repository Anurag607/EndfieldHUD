#include "core/localization.hpp"
#include <algorithm>
#include <array>
#include <charconv>
#include <mutex>
#include <stdexcept>
#include <unordered_map>
#include <vector>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <icu.h>
#define EHUD_LOCALIZATION_ICU 1
#elif defined(EHUD_LOCALIZATION_ICU)
#include <unicode/ustring.h>
#include <unicode/utrans.h>
#endif

namespace endfield::core {
namespace {
constexpr TranslationEntry entries[]{
#include "core/localization_catalog.inc"
};
constexpr std::array<std::string_view,6> settings{"system","english","simplifiedChinese","traditionalChinese","japanese","korean"};
std::string_view selected(const TranslationEntry& e,Language l){switch(l){
case Language::simplifiedChinese:return e.simplifiedChinese;case Language::traditionalChinese:return e.traditionalChinese;
case Language::japanese:return e.japanese;case Language::korean:return e.korean;default:return e.english;}}

}
std::optional<Language>languageFromSetting(std::string_view value)noexcept{for(std::size_t i=0;i<settings.size();++i)if(settings[i]==value)return static_cast<Language>(i);return{};}
std::string_view languageSetting(Language value)noexcept{const auto i=static_cast<std::size_t>(value);return i<settings.size()?settings[i]:settings[0];}
Language resolveLanguage(std::span<const std::string_view> preferred){
    return Language::english;
    }
bool isChinese(Language l)noexcept{
    return false;
    }
bool isCJK(Language l)noexcept{
    return false;
    }
std::string_view regionTag(TextRegion r)noexcept{return r==TextRegion::traditionalChinese?"zh-Hant":r==TextRegion::japanese?"ja":r==TextRegion::korean?"ko":"zh-Hans";}
std::optional<TextRegion>regionFromTag(std::string_view tag)noexcept{for(const auto r:textRegions)if(regionTag(r)==tag)return r;return{};}
std::optional<TextRegion>regionNaming(Language l)noexcept{switch(l){
    case Language::simplifiedChinese:return TextRegion::simplifiedChinese;case Language::traditionalChinese:return TextRegion::traditionalChinese;
    case Language::japanese:return TextRegion::japanese;case Language::korean:return TextRegion::korean;
    case Language::english:case Language::system:break;}return{};}
TextRegion firstRegion(std::span<const std::string_view> preferred){
    for(const auto id:preferred)if(const auto r=regionNaming(resolveLanguage(std::span(&id,1))))return *r;
    return TextRegion::simplifiedChinese;}
TextRegion regionFor(Language l,TextRegion systemRegion)noexcept{return regionNaming(l).value_or(systemRegion);}
std::span<const TranslationEntry> translationCatalog()noexcept{return entries;}
const TranslationEntry*translationEntry(std::string_view english,std::string_view simplified)noexcept{
    const auto found=std::lower_bound(std::begin(entries),std::end(entries),std::pair{english,simplified},[](const auto&e,const auto&key){return e.english<key.first||(e.english==key.first&&e.simplifiedChinese<key.second);});
    return found!=std::end(entries)&&found->english==english&&found->simplifiedChinese==simplified?found:nullptr;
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
std::optional<std::string> hansToHant(std::string_view) { return {}; }
std::string localized(std::string_view english,std::string_view simplified,Language language,std::span<const std::string_view>arguments){
    if (auto value = renderTranslation(english, arguments)) return *value;
    throw std::invalid_argument("Localization arguments do not match placeholders");
    }
}
