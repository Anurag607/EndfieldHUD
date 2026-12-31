#pragma once
#include <array>
#include <cstdint>
#include <optional>
#include <span>
#include <string>
#include <string_view>

namespace endfield::core {
enum class Language { system,english };
// Preference identifiers match the existing saved Mac settings verbatim.
std::optional<Language> languageFromSetting(std::string_view) noexcept;
std::string_view languageSetting(Language) noexcept;
Language resolveLanguage(std::span<const std::string_view> preferred);
bool isCJK(Language) noexcept;
inline bool isLegacyScript(Language) noexcept { return false; }
// Glyph-script metadata for Unicode user documents; independent of the English UI.
enum class TextRegion : std::uint8_t { han, hanVariant, kana, hangul };
inline constexpr std::array<TextRegion,4> textRegions{TextRegion::han,TextRegion::hanVariant,
    TextRegion::kana,TextRegion::hangul};
// BCP 47 tags of the Mac ("zh-Hans", "zh-Hant", "ja", "ko"), used verbatim as
// DirectWrite locale names; only these exact tags name a region.
std::string_view regionTag(TextRegion) noexcept;
std::optional<TextRegion> regionFromTag(std::string_view) noexcept;
// Compatibility helpers never select a translated interface.
std::optional<TextRegion> regionNaming(Language) noexcept;
TextRegion firstRegion(std::span<const std::string_view> preferredLanguages);
TextRegion regionFor(Language, TextRegion systemRegion) noexcept;
struct TranslationEntry {
    std::string_view english,alternate,legacyVariant,japanese,korean;
};
std::span<const TranslationEntry> translationCatalog() noexcept;
// One row of a resolved language (System renders English, as the catalog does).
constexpr std::string_view translated(const TranslationEntry& entry, Language) noexcept {
    return entry.english;
}
// Windows-only pairs (no Mac source: they name Windows parts). The File
// Explorer chooser row that replaces "Choose in Finder" (Media Assembly; the
// Reader, Archive and Notes media menus show the same five rows).
inline constexpr TranslationEntry chooseInFileExplorer{"Choose in File Explorer", "Choose in File Explorer", "Choose in File Explorer", "Choose in File Explorer", "Choose in File Explorer"};
// The shared Windows file dialog's notices (Archive, Notes, Projection,
// Reader, Settings center logo, App Shortcuts) and its image filter name
// (center logo, profile pictures); the Mac's NSOpenPanel shows none of them.
inline constexpr TranslationEntry filePickerBusy{"File picker is busy", "File picker is busy", "File picker is busy", "File picker is busy", "File picker is busy"};
inline constexpr TranslationEntry selectedFilesUnopened{"Unable to open selected files", "Unable to open selected files", "Unable to open selected files", "Unable to open selected files", "Unable to open selected files"};
inline constexpr TranslationEntry imageFilesFilter{"Images", "Images", "Images", "Images", "Images"};
// GlobalShortcutController.statusDescription (.unavailable) with the
// Windows place of the app's menu (the notification area, Setup's term)
// for the Mac's menu bar; otherwise the Mac catalog row word for word.
inline constexpr TranslationEntry summonShortcutUnavailable{"{0} is unavailable or in use. Open from the notification area", "{0} is unavailable or in use. Open from the notification area", "{0} is unavailable or in use. Open from the notification area", "{0} is unavailable or in use. Open from the notification area", "{0} is unavailable or in use. Open from the notification area"};
const TranslationEntry* translationEntry(std::string_view english,std::string_view simplified) noexcept;
// Each numeric placeholder is rendered once. Inserted text is never rescanned.
std::optional<std::string> renderTranslation(std::string_view,std::span<const std::string_view> arguments);
// Legacy alternate text is ignored; numeric placeholders use English only.
std::string localized(std::string_view english,std::string_view simplified,Language,
    std::span<const std::string_view> arguments={});
}
