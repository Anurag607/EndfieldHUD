#pragma once
#include "app/application.hpp"
#include <memory>

namespace endfield::areas {
// The local-only build intentionally leaves the update area absent.
std::unique_ptr<app::ModuleOwner> windowsUpdatesModule(
    const app::ApplicationModuleContext&);
} // namespace endfield::areas
