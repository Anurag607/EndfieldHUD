#include "app/areas/update_module.hpp"

namespace endfield::areas {

// Keep the registered factory so module wiring stays stable. Local-only builds
// create no update owner, scheduler, transport, downloaded file or setup process.
std::unique_ptr<app::ModuleOwner> windowsUpdatesModule(
    const app::ApplicationModuleContext&) {
    return nullptr;
}

} // namespace endfield::areas
