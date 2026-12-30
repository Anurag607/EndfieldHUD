#include "native/volume_strings.hpp"

namespace endfield::native {
namespace {
std::string replaceAll(std::string text,std::string_view from,std::string_view to){
    for(std::size_t at=text.find(from);at!=std::string::npos;at=text.find(from,at+to.size()))text.replace(at,from.size(),to);
    return text;
}
}
VolumeProviderErrorText volumeErrorText(core::Language language){
    return [language](VolumeProviderFailure failure)->std::string{
        using Kind=VolumeProviderFailureKind;
        switch(failure.kind){
        case Kind::unavailable:return core::localized("Audio device information is unavailable","Audio device information is unavailable",language);
        case Kind::unsupported:return core::localized("This device does not support this control","This device does not support this control",language);
        case Kind::deviceChanged:return core::localized("The audio device changed. Try the control again","The audio device changed. Try the control again",language);
        case Kind::invalidValue:return core::localized("The audio control value is invalid","The audio control value is invalid",language);
        case Kind::native:break;
        }
        return replaceAll(core::localized("macOS could not complete the audio operation","macOS could not complete the audio operation",language),"macOS","Windows")+" ("+std::to_string(failure.status)+")";
    };
}
} // namespace endfield::native
