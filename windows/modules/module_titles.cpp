#include "modules/module_titles.hpp"
#include <array>
#include <utility>

namespace endfield::modules {
namespace {
struct Title {std::string_view id,english,simplifiedChinese;};
constexpr std::array<Title,24> titles{{
    {"notes","Notes","Notes"},{"fileShelf","Temporary File Shelf","File Shelf"},{"clipboard","Clipboard Cache","Clipboard Cache"},
    {"volume","Volume","Volume"},{"account","Account Linking","Account"},{"nowPlaying","Now Playing","Now Playing"},
    {"projection","Projection","Projection"},{"reader","E-Reader","E-Reader"},{"archive","Archive","Archive"},
    {"mediaAssembly","Media Assembly","Media Assembly"},{"calendar","Calendar","Calendar"},{"minigame","Closure's Minigame","Closure's Minigame"},
    {"workMode","Work Mode","Work Mode"},{"eventLog","Event Log","Event Log"},{"map","Map","Map"},{"addApp","+ Add App","+ Add App"},
    {"system","System","System"},{"display","Display","Display"},{"hotkeys","Hotkeys","Hotkeys"},{"about","About","About"},
    {"storage","Storage","Storage"},{"activityMonitor","Activity Monitor","Activity"},{"power","Power","Source"},{"profile","Personal Profile","PERSONAL PROFILE"}}};
}
std::optional<std::string> moduleTitle(std::string_view rawValue,core::Language language){
    for(const auto&t:titles)if(t.id==rawValue)return core::localized(t.english,t.simplifiedChinese,language);
    return std::nullopt;
}
}
