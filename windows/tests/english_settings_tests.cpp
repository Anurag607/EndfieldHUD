#include "core/data/data_store.hpp"
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>

namespace {
struct Temporary {
    std::filesystem::path path=std::filesystem::canonical(std::filesystem::temp_directory_path())/
        ("aster-english-settings-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));
    Temporary(){std::filesystem::create_directory(path);}
    ~Temporary(){std::error_code ignored;std::filesystem::remove_all(path,ignored);}
};
void require(bool value,const char* message){if(!value)throw std::runtime_error(message);}
}
int main(){
    try{
        Temporary temporary;
        ehud::data::SettingsStore initial(temporary.path);
        auto envelope=ehud::data::Json::Object{};
        auto settings=initial.value().fields;
        settings["language"]="retired-selection";
        settings["theme"]="light";
        settings["futureField"]="keep";
        ehud::data::Json document(envelope);
        document["version"]=1;document["settings"]=std::move(settings);
        {std::ofstream output(initial.path());output<<document.encode();require(bool(output),"Fixture write failed");}
        ehud::data::SettingsStore loaded(temporary.path);
        require(loaded.value().string("language")=="english","Legacy selection must resolve to English");
        require(loaded.value().string("theme")=="light"&&loaded.value().string("futureField")=="keep","Language migration must retain other preferences");
        auto next=loaded.value();next.set("theme","dark");loaded.update(next);
        ehud::data::SettingsStore reopened(temporary.path);
        require(reopened.value().string("language")=="english"&&reopened.value().string("futureField")=="keep","English preference and unknown fields survive save/reopen");
        std::cout<<"English preference migration preserves unrelated settings\n";
        return 0;
    }catch(const std::exception& error){std::cerr<<error.what()<<'\n';return 1;}
}
