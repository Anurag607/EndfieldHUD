#include "native/now_playing_web.hpp"
#include "native/now_playing_web_cache.hpp"
#include <algorithm>
#include <cmath>
#include <mutex>
#include <stdexcept>
#include <thread>
#include <utility>
#include <vector>

namespace endfield::native {
namespace {
void need(bool value,const char*why){if(!value)throw std::invalid_argument(why);}
std::string lower(std::string_view value){std::string out(value);for(auto&c:out)if(c>='A'&&c<='Z')c=static_cast<char>(c-'A'+'a');return out;}
}
std::size_t nowPlayingWebLimit(NowPlayingWeb::Kind kind)noexcept{
    return kind==NowPlayingWeb::Kind::lyrics?modules::nowPlayingMaximumLyricsResponseBytes:modules::nowPlayingMaximumArtworkBytes;
}
bool nowPlayingWebAccepts(NowPlayingWeb::Kind kind,int status,std::string_view mediaType,std::optional<std::uint64_t>length)noexcept{
    if(length&&*length>nowPlayingWebLimit(kind))return false;
    const auto media=lower(mediaType);
    if(kind==NowPlayingWeb::Kind::lyrics)return status==200&&(media=="application/json"||media=="text/plain");
    return status>=200&&status<=299&&media.size()>6&&media.compare(0,6,"image/")==0;
}
std::optional<std::string>nowPlayingWebReferer(std::string_view url){
    // Exactly the catalog host (source NowPlayingCatalog sets this Referer).
    const auto value=lower(url);
    std::string_view rest(value);
    if(rest.rfind("https://",0)==0)rest.remove_prefix(8);
    else if(rest.rfind("http://",0)==0)rest.remove_prefix(7);
    else return std::nullopt;
    const auto end=rest.find_first_of("/?#:");
    if(rest.substr(0,end)=="music.163.com")return std::string("https://music.163.com/");
    return std::nullopt;
}
std::string nowPlayingWebMediaType(std::string_view value){
    const auto end=value.find(';');
    auto media=value.substr(0,end);
    while(!media.empty()&&(media.front()==' '||media.front()=='\t'))media.remove_prefix(1);
    while(!media.empty()&&(media.back()==' '||media.back()=='\t'))media.remove_suffix(1);
    return std::string(media);
}

struct NowPlayingWeb::Impl:std::enable_shared_from_this<Impl>{
    // A request is first looked up in the disk cache (loading) when the cache
    // lists it, else (or after a miss) sent through the transport.
    struct Pending {
        std::uint64_t id{};Request request;std::shared_ptr<Task>task;std::function<void()>cancelLoad;
        std::function<void(modules::NowPlayingBody)>completion;double deadline{};bool loading{};
        void stop(){auto load=std::move(cancelLoad);cancelLoad=nullptr;if(load)load();if(task)task->cancel();}
    };
    struct Finished {std::uint64_t id{};modules::NowPlayingBody body;bool cached{};};
    Transport transport;std::function<void()>notify;std::function<double()>now;double timeout;std::shared_ptr<NowPlayingWebCache>cache;
    const std::thread::id owner=std::this_thread::get_id();
    std::vector<Pending>pending;std::uint64_t next{1};Stats counts;bool alive{true};
    std::mutex mutex;std::vector<Finished>finished;bool notified{};
    Impl(Transport t,std::function<void()>n,std::function<double()>c,double bound,std::shared_ptr<NowPlayingWebCache>store)
        :transport(std::move(t)),notify(std::move(n)),now(std::move(c)),timeout(bound),cache(std::move(store)){
        need(bool(transport)&&bool(notify)&&bool(now)&&std::isfinite(timeout)&&timeout>0&&timeout<=60,"Now Playing web needs transport, owner wake, clock and bounded timeout");
        pending.reserve(maximumInFlight);
    }
    void check()const{if(owner!=std::this_thread::get_id())throw std::logic_error("Now Playing web belongs to its owner thread");}
    // Any thread. Coalesces wakes exactly like the service's message slot.
    void post(std::uint64_t id,modules::NowPlayingBody body,bool cached=false){
        bool wake{};{std::lock_guard lock(mutex);finished.push_back({id,std::move(body),cached});wake=!notified;notified=true;}
        if(wake)try{notify();}catch(...){std::lock_guard lock(mutex);notified=false;}
    }
    Pending*find(std::uint64_t id){
        const auto found=std::find_if(pending.begin(),pending.end(),[&](const auto&p){return p.id==id;});
        return found==pending.end()?nullptr:&*found;
    }
    std::optional<Pending>take(std::uint64_t id){
        const auto found=std::find_if(pending.begin(),pending.end(),[&](const auto&p){return p.id==id;});
        if(found==pending.end())return {};auto value=std::move(*found);pending.erase(found);return value;
    }
    void cancel(std::uint64_t id){if(auto value=take(id)){++counts.cancelled;value->stop();}}
    // Owner thread: the network request of a pending entry.
    bool startNetwork(Pending&p){
        const std::weak_ptr<Impl>weak=weak_from_this();const auto id=p.id;
        std::shared_ptr<Task>task;
        try{task=transport(p.request,[weak,id](modules::NowPlayingBody body){if(auto self=weak.lock())self->post(id,std::move(body));});}catch(...){task.reset();}
        if(!task)return false;
        ++counts.started;p.task=std::move(task);return true;
    }
    // Owner thread (executor drain, or synchronously from a full queue).
    void cached(std::uint64_t id,modules::NowPlayingBody body){
        auto*p=find(id);if(!p||!p->loading)return; // cancelled or timed out meanwhile
        p->loading=false;p->cancelLoad=nullptr;
        if(body){++counts.cacheHits;post(id,std::move(body),true);return;}
        ++counts.cacheMisses;
        if(!startNetwork(*p))post(id,nullptr);
    }
    static std::function<void()>fetch(const std::shared_ptr<Impl>&i,Request request,std::function<void(modules::NowPlayingBody)>completion){
        i->check();need(bool(completion),"Now Playing web fetch needs a completion");
        const bool allowed=request.kind==Kind::lyrics?modules::nowPlayingLyricsURLAllowed(request.url):modules::nowPlayingArtworkURLAllowed(request.url);
        if(!i->alive||!allowed||i->pending.size()>=maximumInFlight){++i->counts.rejected;completion(nullptr);return []{};}
        const auto time=i->now();need(std::isfinite(time),"Now Playing web clock must be finite");
        const auto id=i->next++;const std::weak_ptr<Impl>weak=i;
        Pending entry{id,std::move(request),nullptr,nullptr,std::move(completion),time+i->timeout,false};
        const auto cancel=[weak,id]{if(auto self=weak.lock()){self->check();self->cancel(id);}};
        if(i->cache&&i->cache->contains(entry.request)){
            entry.loading=true;const auto key=entry.request;
            i->pending.push_back(std::move(entry));
            auto stop=i->cache->load(key,[weak,id](modules::NowPlayingBody body){if(auto self=weak.lock())self->cached(id,std::move(body));});
            if(auto*p=i->find(id);p&&p->loading)p->cancelLoad=std::move(stop);
            return cancel;
        }
        if(!i->startNetwork(entry)){++i->counts.rejected;entry.completion(nullptr);return []{};}
        i->pending.push_back(std::move(entry));
        return cancel;
    }
};
NowPlayingWeb::NowPlayingWeb(Transport transport,std::function<void()>notify,std::function<double()>now,double timeout,std::shared_ptr<NowPlayingWebCache>cache)
    :impl_(std::make_shared<Impl>(std::move(transport),std::move(notify),std::move(now),timeout,std::move(cache))){}
NowPlayingWeb::~NowPlayingWeb(){impl_->alive=false;cancelAll();}
std::function<void()>NowPlayingWeb::fetch(Request request,std::function<void(modules::NowPlayingBody)>completion){return Impl::fetch(impl_,std::move(request),std::move(completion));}
modules::NowPlayingFetch NowPlayingWeb::lyricsFetch(){
    const std::weak_ptr<Impl>weak=impl_;
    return [weak](const std::string&url,std::function<void(modules::NowPlayingBody)>completion)->std::function<void()>{
        if(const auto self=weak.lock())return Impl::fetch(self,{url,Kind::lyrics},std::move(completion));
        completion(nullptr);return []{};
    };
}
bool NowPlayingWeb::drain(){
    auto i=impl_;i->check();std::vector<Impl::Finished>done;
    {std::lock_guard lock(i->mutex);done.swap(i->finished);i->notified=false;}
    bool ran{};
    for(auto&f:done){
        auto value=i->take(f.id);if(!value)continue; // cancelled or timed out: never delivered
        auto body=std::move(f.body);
        if(body&&body->size()>nowPlayingWebLimit(value->request.kind))body.reset();
        if(body)++i->counts.completed;else ++i->counts.failed;
        // Only a body the transport accepted is kept on disk.
        if(body&&!f.cached&&i->cache){i->cache->store(value->request,body);++i->counts.cacheStores;}
        ran=true;value->completion(std::move(body));
    }
    const auto time=i->now();
    for(;;){
        const auto expired=std::find_if(i->pending.begin(),i->pending.end(),[&](const auto&p){return p.deadline<=time;});
        if(expired==i->pending.end())break;
        auto value=std::move(*expired);i->pending.erase(expired);++i->counts.timedOut;
        value.stop();ran=true;value.completion(nullptr);
    }
    return ran;
}
std::optional<double>NowPlayingWeb::nextWakeTime()const{
    impl_->check();std::optional<double>out;
    for(const auto&p:impl_->pending)out=out?std::min(*out,p.deadline):p.deadline;
    return out;
}
void NowPlayingWeb::cancelAll(){
    auto i=impl_;i->check();auto values=std::move(i->pending);i->pending.clear();
    for(auto&value:values){++i->counts.cancelled;value.stop();}
}
void NowPlayingWeb::prepare(){auto i=impl_;i->check();if(i->cache)i->cache->prepare();}
NowPlayingWeb::Stats NowPlayingWeb::stats()const{impl_->check();auto s=impl_->counts;s.inFlight=impl_->pending.size();return s;}
}

#ifdef _WIN32
namespace endfield::native {

// Preserve callers without linking an HTTP implementation into the HUD.
struct NowPlayingHttp::Impl {};

NowPlayingHttp::NowPlayingHttp() : NowPlayingHttp(Options{}) {}
NowPlayingHttp::NowPlayingHttp(Options) : impl_(std::make_shared<Impl>()) {}
NowPlayingHttp::~NowPlayingHttp() = default;

NowPlayingWeb::Transport NowPlayingHttp::transport() {
    return [](const NowPlayingWeb::Request&, NowPlayingWeb::Done)
        -> std::shared_ptr<NowPlayingWeb::Task> { return nullptr; };
}

void NowPlayingHttp::setRetained(bool) {}
NowPlayingHttp::Stats NowPlayingHttp::stats() const { return {}; }
NowPlayingWeb::Transport windowsNowPlayingTransport() {
    return NowPlayingHttp{}.transport();
}

} // namespace endfield::native
#endif
