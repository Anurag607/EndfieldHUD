#include "modules/media_assembly_model.hpp"
#include <algorithm>
#include <cmath>
#include <limits>
#include <numbers>
#include <stdexcept>

namespace endfield::modules {namespace {
using Item=MediaAssemblyCatalogItem;using P=core::Point;using R=core::Rect;
using Fi=MediaAssemblyFilter;using St=MediaAssemblyStickerKind;
template<class Kind>struct Row {Kind kind;Item item;};
// Source enum cases with their raw values and titles, in allCases order.
constexpr std::array filterRows{
    Row<Fi>{Fi::none,{"none","None","None"}},Row<Fi>{Fi::special1,{"sp_filter_1","Black Gold","Black Gold"}},Row<Fi>{Fi::special2,{"sp_filter_2","Warm","Warm"}},
    Row<Fi>{Fi::special3,{"sp_filter_3","Pale","Pale"}},Row<Fi>{Fi::special4,{"sp_filter_4","Film","Film"}},Row<Fi>{Fi::special5,{"sp_filter_5","Hope","Hope"}},
    Row<Fi>{Fi::special6,{"sp_filter_6","Blood Memory","Blood Memory"}},Row<Fi>{Fi::special7,{"sp_filter_7","Wuling Impression","Wuling Impression"}},
    Row<Fi>{Fi::filter1,{"filter_1","Bright","Bright"}},Row<Fi>{Fi::filter2,{"filter_2","Cool","Cool"}},Row<Fi>{Fi::filter3,{"filter_3","Fresh","Fresh"}},
    Row<Fi>{Fi::filter4,{"filter_4","Dim","Dim"}},Row<Fi>{Fi::filter5,{"filter_5","Monochrome","Monochrome"}},Row<Fi>{Fi::filter6,{"filter_6","Spring","Spring"}},
    Row<Fi>{Fi::filter7,{"filter_7","Renaissance","Renaissance"}},Row<Fi>{Fi::filter8,{"filter_8","Blue Orange","Blue Orange"}}};
constexpr std::array stickerRows{
    Row<St>{St::sticker1,{"sticker_bp_1","Memory","Memory"}},Row<St>{St::sticker2,{"sticker_bp_2","Fortune","Fortune"}},Row<St>{St::sticker3,{"sticker_bp_3","Behemoth Heart","Behemoth Heart"}},
    Row<St>{St::sticker4,{"sticker_bp_4","Sword Anchor","Sword Anchor"}},Row<St>{St::sticker5,{"sticker_bp_5","Sea Sentinel","Sea Sentinel"}},Row<St>{St::sticker6,{"sticker_bp_6","Dreamcatcher","Dreamcatcher"}},
    Row<St>{St::sticker29,{"sticker_bp_7","Line Aggelos","Line Aggelos"}},
    Row<St>{St::sticker7,{"sticker_1","Endfield","Endfield"}},Row<St>{St::sticker8,{"sticker_2","Union","Union"}},Row<St>{St::sticker9,{"sticker_3","High Voltage","High Voltage"}},
    Row<St>{St::sticker10,{"sticker_4","Explosion","Explosion"}},Row<St>{St::sticker11,{"sticker_5","Hongshan Academy","Hongshan Academy"}},Row<St>{St::sticker12,{"sticker_6","Engineering Center","Engineering Center"}},
    Row<St>{St::sticker13,{"sticker_7","Ellipsis","Ellipsis"}},Row<St>{St::sticker14,{"sticker_8","To Be Continued","To Be Continued"}},Row<St>{St::sticker15,{"sticker_9","Knockout","Knockout"}},
    Row<St>{St::sticker16,{"sticker_10","Round One","Round One"}},Row<St>{St::sticker17,{"sticker_11","The End","The End"}},Row<St>{St::sticker18,{"sticker_activity_1","Frontier Festival","Frontier Festival"}},
    Row<St>{St::sticker19,{"sticker_activity_2","Wuling Chef","Wuling Chef"}},Row<St>{St::sticker20,{"sticker_activity_3","Contingency Contract","Contingency Contract"}},Row<St>{St::sticker21,{"sticker_activity_4","Dawn","Dawn"}},
    Row<St>{St::sticker22,{"sticker_channel_v1d3d6_1","Safety Helmet","Safety Helmet"}},Row<St>{St::sticker30,{"sticker_activity_5","Hazard Cleared","Hazard Cleared"}},
    Row<St>{St::sticker31,{"sticker_channel_v1d6_1","Great Wall","Great Wall"}},
    Row<St>{St::sticker27,{"sticker_birthday_2026","First Birthday","First Birthday"}},Row<St>{St::sticker28,{"sticker_giftpack_1","Suppressor","Suppressor"}},
    Row<St>{St::sticker32,{"sticker_giftpack_3","Look Around","Look Around"}},Row<St>{St::sticker33,{"sticker_giftpack_4","Serious Stare","Serious Stare"}},
    Row<St>{St::sticker34,{"sticker_giftpack_5","Uh-Oh…","Uh-Oh…"}}};
template<class Kind,std::size_t N>constexpr bool declarationOrder(const std::array<Row<Kind>,N>&rows){
    for(std::size_t n=0;n<N;++n){if(rows[n].kind!=Kind(n))return false;for(std::size_t m=0;m<n;++m)if(rows[m].item.id==rows[n].item.id)return false;}return true;}
// The enum is declared in allCases order, so code that still indexes a grid by
// ordinal stays on the same case; ids are unique.
static_assert(filterRows.size()==mediaAssemblyFilterCount&&stickerRows.size()==mediaAssemblyStickerCount&&declarationOrder(filterRows)&&declarationOrder(stickerRows));
template<class Kind,std::size_t N>constexpr std::array<Item,N>items(const std::array<Row<Kind>,N>&rows){std::array<Item,N>out{};for(std::size_t n=0;n<N;++n)out[n]=rows[n].item;return out;}
constexpr auto filters=items(filterRows);constexpr auto stickers=items(stickerRows);
template<class Kind,std::size_t N>const Item&item(const std::array<Row<Kind>,N>&rows,Kind kind){
    const auto at=std::find_if(rows.begin(),rows.end(),[=](const auto&r){return r.kind==kind;});if(at==rows.end())throw std::invalid_argument("Unknown original Media Assembly asset");return at->item;}
template<class Kind,std::size_t N>std::optional<Kind>kind(const std::array<Row<Kind>,N>&rows,std::string_view id)noexcept{
    const auto at=std::find_if(rows.begin(),rows.end(),[=](const auto&r){return r.item.id==id;});if(at==rows.end())return {};return at->kind;}
bool between(double x,double lo,double hi)noexcept{return std::isfinite(x)&&x>=lo&&x<=hi;}
P center(R r)noexcept{return {r.x+r.width*.5,r.y+r.height*.5};}
template<class F>R mapRect(R r,F&&transform)noexcept{
    const std::array points{transform(P{r.x,r.y}),transform(P{r.x+r.width,r.y}),transform(P{r.x,r.y+r.height}),transform(P{r.x+r.width,r.y+r.height})};
    double x=points[0].x,y=points[0].y,right=x,bottom=y;
    for(const auto p:points){x=std::min(x,p.x);y=std::min(y,p.y);right=std::max(right,p.x);bottom=std::max(bottom,p.y);}return {x,y,right-x,bottom-y};
}
}
std::span<const Item>mediaAssemblyFilters()noexcept{return filters;}
std::string mediaAssemblyErrorMessage(MediaAssemblyError e,core::Language l){
    switch(e){
    case MediaAssemblyError::unsupported:return core::localized("This media format is not supported for editing","This media format is not supported for editing",l);
    case MediaAssemblyError::invalidAdjustment:return core::localized("Choose a valid crop, adjustment or trim range","Choose a valid crop, adjustment or trim range",l);
    case MediaAssemblyError::unavailable:return core::localized("The original media is unavailable","The original media is unavailable",l);
    case MediaAssemblyError::changedOnDisk:return core::localized("The original changed. Open it again before exporting","The original changed. Open it again before exporting",l);
    case MediaAssemblyError::unsupportedExport:{
        // Source sentence with this platform's name and Windows' writable
        // formats; MOV is absent because Media Foundation has no MOV sink.
        switch(l){
        case core::Language::simplifiedChinese:return "This PC cannot export the selected format. Choose PNG, JPEG, TIFF, HEIC or MP4";
        case core::Language::traditionalChinese:return "This PC cannot export the selected format. Choose PNG, JPEG, TIFF, HEIC or MP4";
        case core::Language::japanese:return "This PC cannot export the selected format. Choose PNG, JPEG, TIFF, HEIC or MP4";
        case core::Language::korean:return "This PC cannot export the selected format. Choose PNG, JPEG, TIFF, HEIC or MP4";
        default:return "This PC cannot export the selected format. Choose PNG, JPEG, TIFF, HEIC or MP4";
        }
    }
    case MediaAssemblyError::exportFailed:return core::localized("Export failed. The original file was preserved","Export failed. The original file was preserved",l);
    case MediaAssemblyError::cancelled:return core::localized("Export cancelled","Export cancelled",l);
    case MediaAssemblyError::exists:return core::localized("The destination already exists. Confirm overwrite or choose another name","The destination already exists. Confirm overwrite or choose another name",l);
    case MediaAssemblyError::sourceUnavailable:return core::localized("The original media file is unavailable. Choose it again to restore access","The original media file is unavailable. Choose it again to restore access",l);
    }
    throw std::invalid_argument("Unknown Media Assembly error");
}
std::span<const Item>mediaAssemblyStickers()noexcept{return stickers;}
const Item&mediaAssemblyFilterItem(MediaAssemblyFilter f){return item(filterRows,f);}
const Item&mediaAssemblyStickerItem(MediaAssemblyStickerKind k){return item(stickerRows,k);}
std::optional<MediaAssemblyFilter>mediaAssemblyFilter(std::string_view id)noexcept{return kind(filterRows,id);}
std::optional<MediaAssemblyStickerKind>mediaAssemblySticker(std::string_view id)noexcept{return kind(stickerRows,id);}
std::string mediaAssemblyFilterTitle(MediaAssemblyFilter f,core::Language l){const auto&i=item(filterRows,f);return core::localized(i.english,i.chinese,l);}
std::string mediaAssemblyStickerTitle(MediaAssemblyStickerKind k,core::Language l){const auto&i=item(stickerRows,k);return core::localized(i.english,i.chinese,l);}
P mediaAssemblyStickerPixelSize(MediaAssemblyStickerKind k){
    item(stickerRows,k);double edge=320;
    switch(k){case St::sticker21:edge=324;break;case St::sticker29:case St::sticker30:case St::sticker31:case St::sticker32:case St::sticker33:case St::sticker34:edge=640;break;default:break;}
    return {edge,edge};
}
bool MediaAssemblyCrop::valid()const noexcept{return std::isfinite(x)&&std::isfinite(y)&&std::isfinite(width)&&std::isfinite(height)&&x>=0&&y>=0&&width>=.01&&height>=.01&&x+width<=1.000001&&y+height<=1.000001;}
bool MediaAssemblySticker::valid()const noexcept{return between(x,0,1)&&between(y,0,1)&&between(size,.02,1)&&between(rotation,-360,360);}
bool MediaAssemblyAdjustments::valid()const noexcept{
    return crop.valid()&&rotationQuarterTurns>=-3&&rotationQuarterTurns<=3&&between(brightness,-1,1)&&between(contrast,0,4)
        &&between(saturation,0,2)&&between(temperature,2000,12000)&&between(tint,-200,200)&&between(highlights,0,1)&&between(shadows,0,1)
        &&between(exposure,-4,4)&&std::all_of(curve.begin(),curve.end(),[](double n){return between(n,0,1);})
        &&between(levelsBlack,0,.99)&&between(levelsWhite,.01,1)&&levelsWhite-levelsBlack>=.01&&between(levelsGamma,.1,4)
        &&std::isfinite(trimStart)&&trimStart>=0&&(!trimEnd||(std::isfinite(*trimEnd)&&*trimEnd>trimStart))
        &&stickers.size()<=16&&std::all_of(stickers.begin(),stickers.end(),[](const auto&s){return s.valid();});
}
std::optional<MediaAssemblyTimeRange>MediaAssemblyAdjustments::timeRange(double duration)const noexcept{
    const double end=std::min(duration,trimEnd.value_or(duration));
    if(!valid()||!std::isfinite(duration)||duration<=0||trimStart>=end||end-trimStart<.05)return {};
    const double start=trimStart*600,span=(end-trimStart)*600;
    if(start>=double(std::numeric_limits<std::int64_t>::max())||span>=double(std::numeric_limits<std::int64_t>::max()))return {};
    // Original CMTime(seconds:preferredTimescale:) truncates toward zero.
    return MediaAssemblyTimeRange{static_cast<std::int64_t>(start),static_cast<std::int64_t>(span)};
}
void MediaAssemblyViewport::reset()noexcept{zoom_=1;pan_={};}
R MediaAssemblyViewport::imageRect(P size,R view)const noexcept{
    if(!(size.x>0)||!(size.y>0))return view;
    const double fit=std::min(view.width/size.x,view.height/size.y)*zoom_,w=size.x*fit,h=size.y*fit;const auto c=center(view);
    return {c.x-w*.5+pan_.x,c.y-h*.5+pan_.y,w,h};
}
void MediaAssemblyViewport::magnify(double factor,P at,P size,R view)noexcept{
    if(!std::isfinite(factor)||factor<=0)return;const auto old=center(imageRect(size,view));const double next=std::clamp(zoom_*factor,1.,20.),ratio=next/zoom_;zoom_=next;
    const auto c=center(view);pan_={at.x-(at.x-old.x)*ratio-c.x,at.y-(at.y-old.y)*ratio-c.y};clamp(size,view);
}
void MediaAssemblyViewport::zoomBy(double factor,P size,R view)noexcept{if(!std::isfinite(factor)||factor<=0)return;zoom_=std::clamp(zoom_*factor,1.,20.);clamp(size,view);}
void MediaAssemblyViewport::move(P delta,P size,R view)noexcept{if(!std::isfinite(delta.x)||!std::isfinite(delta.y))return;pan_.x+=delta.x;pan_.y+=delta.y;clamp(size,view);}
void MediaAssemblyViewport::clamp(P size,R view)noexcept{const auto r=imageRect(size,view);const auto x=std::max(0.,(r.width-view.width)*.5),y=std::max(0.,(r.height-view.height)*.5);pan_.x=std::clamp(pan_.x,-x,x);pan_.y=std::clamp(pan_.y,-y,y);}
R MediaAssemblyViewport::stickerRect(const MediaAssemblySticker&s,R image){const auto size=mediaAssemblyStickerPixelSize(s.kind);const double f=std::min(image.width,image.height)*s.size/std::max(size.x,size.y),w=size.x*f,h=size.y*f;return {image.x+image.width*s.x-w*.5,image.y+image.height*s.y-h*.5,w,h};}
P MediaAssemblyViewport::unrotate(P p,P c,double degrees)noexcept{const double a=-degrees*std::numbers::pi/180,x=p.x-c.x,y=p.y-c.y;return {c.x+x*std::cos(a)-y*std::sin(a),c.y+x*std::sin(a)+y*std::cos(a)};}
P MediaAssemblyViewport::displayPoint(P p,int turns,bool mirror)noexcept{if(mirror)p.x=1-p.x;switch((turns%4+4)%4){case 1:return {1-p.y,p.x};case 2:return {1-p.x,1-p.y};case 3:return {p.y,1-p.x};default:return p;}}
P MediaAssemblyViewport::sourcePoint(P p,int turns,bool mirror)noexcept{switch((turns%4+4)%4){case 1:p={p.y,1-p.x};break;case 2:p={1-p.x,1-p.y};break;case 3:p={1-p.y,p.x};break;default:break;}if(mirror)p.x=1-p.x;return p;}
R MediaAssemblyViewport::displayCrop(MediaAssemblyCrop crop,int turns,bool mirror)noexcept{return mapRect({crop.x,crop.y,crop.width,crop.height},[=](P p){return displayPoint(p,turns,mirror);});}
MediaAssemblyCrop MediaAssemblyViewport::sourceCrop(R display,int turns,bool mirror)noexcept{const auto r=mapRect(display,[=](P p){return sourcePoint(p,turns,mirror);});const double x=std::clamp(r.x,0.,.99),y=std::clamp(r.y,0.,.99);return {x,y,std::min(std::max(.01,r.width),1-x),std::min(std::max(.01,r.height),1-y)};}
R MediaAssemblyViewport::dragCrop(R crop,int corner,P to)noexcept{
    const double u=std::clamp(to.x,0.,1.),v=std::clamp(to.y,0.,1.);double x0=crop.x,y0=crop.y,x1=crop.x+crop.width,y1=crop.y+crop.height;
    if(corner%2==0)x0=std::min(u,x1-.05);else x1=std::max(u,x0+.05);
    if(corner<2)y0=std::min(v,y1-.05);else y1=std::max(v,y0+.05);
    return {x0,y0,x1-x0,y1-y0};
}
std::array<P,4>MediaAssemblyViewport::cropHandleOrigins(R crop,R image,P stage)noexcept{
    std::array<P,4>out{};constexpr std::array<P,4>corners{{{0,0},{1,0},{0,1},{1,1}}};
    for(std::size_t n=0;n<4;++n){const auto c=corners[n];
        out[n]={std::min(stage.x-18,std::max(4.,image.x+(crop.x+c.x*crop.width)*image.width-(c.x>0?11:3))),std::min(stage.y-18,std::max(4.,image.y+(crop.y+c.y*crop.height)*image.height-(c.y>0?11:3)))};}
    return out;
}
std::array<std::pair<MediaAssemblyHandle,P>,6>MediaAssemblyViewport::handleCentres(P s)noexcept{
    using K=MediaAssemblyHandle::Kind;
    return {{{{K::rotate,0},{s.x/2,-25}},{{K::remove,0},{s.x+13,-13}},{{K::corner,0},{-.5,-.5}},{{K::corner,1},{s.x+.5,-.5}},{{K::corner,2},{-.5,s.y+.5}},{{K::corner,3},{s.x+.5,s.y+.5}}}};
}
std::optional<MediaAssemblyHandle>MediaAssemblyViewport::handle(P point,R rect,double rotation)noexcept{
    const auto local=unrotate(point,center(rect),rotation);const P p{local.x-rect.x,local.y-rect.y};
    for(const auto&[handle,c]:handleCentres({rect.width,rect.height}))
        if(handle.kind==MediaAssemblyHandle::Kind::corner?std::abs(p.x-c.x)<=7&&std::abs(p.y-c.y)<=7:std::hypot(p.x-c.x,p.y-c.y)<=11)return handle;
    return std::nullopt;
}
MediaAssemblyGeometry MediaAssemblyGeometry::make(int turns,bool mirrored,MediaAssemblyCrop crop)noexcept{return {(turns%4+4)%4,mirrored,crop};}
MediaAssemblyGeometry MediaAssemblyGeometry::of(const MediaAssemblyAdjustments&a,bool cropPreview)noexcept{return make(a.rotationQuarterTurns,a.mirrored,cropPreview?MediaAssemblyCrop{}:a.crop);}
// Int((angle / 90).rounded()): Swift rounds half away from zero, as std::round.
bool MediaAssemblyPictureTransform::swapsAxes()const noexcept{return static_cast<long long>(std::round(angle/90))%2!=0;}
bool MediaAssemblyPictureTransform::isIdentity()const noexcept{return static_cast<long long>(std::round(angle/90))%4==0&&scaleX==1&&scaleY==1;}
MediaAssemblyPictureTransform::Delta MediaAssemblyPictureTransform::delta(const MediaAssemblyGeometry&shown,const MediaAssemblyGeometry&target)noexcept{
    if(shown.mirrored==target.mirrored)return {((target.quarterTurns-shown.quarterTurns)%4+4)%4,false};
    return {(target.quarterTurns+shown.quarterTurns)%4,true};
}
MediaAssemblyPictureTransform MediaAssemblyPictureTransform::nearest(int turns,bool reflected)const noexcept{
    const double base=double(turns)*90;
    const std::array<std::array<double,3>,2>candidates=reflected?std::array<std::array<double,3>,2>{{{base,-1,1},{base+180,1,-1}}}:std::array<std::array<double,3>,2>{{{base,1,1},{base+180,-1,-1}}};
    auto best=*this;double bestCost=std::numeric_limits<double>::infinity();
    for(const auto&[degrees,sx,sy]:candidates){
        const double below=degrees+360*std::floor((angle-degrees)/360),above=below+360,unwrapped=angle-below<above-angle?below:above;
        const double cost=std::abs(unwrapped-angle)+(sx!=scaleX?45:0)+(sy!=scaleY?45:0);
        if(cost<bestCost){bestCost=cost;best={unwrapped,sx,sy};}
    }
    return best;
}
}
