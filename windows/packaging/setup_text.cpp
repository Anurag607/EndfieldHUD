#include "packaging/setup_text.hpp"
#include <array>
#include <stdexcept>
#include <vector>

namespace endfield::packaging {
namespace {
struct Entry {
    SetupText id;
    std::string_view en, zhHans, zhHant, ja, ko;
};
using T = SetupText;
// "Launch at login" and the module names follow the app's own catalog.
constexpr std::array<Entry, static_cast<std::size_t>(T::count)> entries{{
    {T::setupTitle, "Aster Setup", "Aster Setup", "Aster Setup", "Aster Setup", "Aster Setup"},
    {T::uninstallTitle, "Uninstall Aster", "Uninstall Aster", "Uninstall Aster", "Uninstall Aster", "Uninstall Aster"},
    {T::installHeading, "Install Aster {0}", "Install Aster {0}", "Install Aster {0}", "Install Aster {0}", "Install Aster {0}"},
    {T::installBody,
     "Aster will be installed for your Windows account in:\n{0}\n\nAdministrator permission is not needed. Your Aster data stays in:\n{1}", "Aster will be installed for your Windows account in:\n{0}\n\nAdministrator permission is not needed. Your Aster data stays in:\n{1}", "Aster will be installed for your Windows account in:\n{0}\n\nAdministrator permission is not needed. Your Aster data stays in:\n{1}", "Aster will be installed for your Windows account in:\n{0}\n\nAdministrator permission is not needed. Your Aster data stays in:\n{1}", "Aster will be installed for your Windows account in:\n{0}\n\nAdministrator permission is not needed. Your Aster data stays in:\n{1}"},
    {T::upgradeHeading, "Update Aster to {0}", "Update Aster to {0}", "Update Aster to {0}", "Update Aster to {0}", "Update Aster to {0}"},
    {T::upgradeBody,
     "Aster {0} is installed in:\n{1}\n\nSetup will replace it with {2}. Your notes, settings and other data are kept", "Aster {0} is installed in:\n{1}\n\nSetup will replace it with {2}. Your notes, settings and other data are kept", "Aster {0} is installed in:\n{1}\n\nSetup will replace it with {2}. Your notes, settings and other data are kept", "Aster {0} is installed in:\n{1}\n\nSetup will replace it with {2}. Your notes, settings and other data are kept", "Aster {0} is installed in:\n{1}\n\nSetup will replace it with {2}. Your notes, settings and other data are kept"},
    {T::repairHeading, "Repair Aster {0}", "Repair Aster {0}", "Repair Aster {0}", "Repair Aster {0}", "Repair Aster {0}"},
    {T::repairBody,
     "This version is already installed in:\n{0}\n\nSetup will restore its files. Your notes, settings and other data are kept", "This version is already installed in:\n{0}\n\nSetup will restore its files. Your notes, settings and other data are kept", "This version is already installed in:\n{0}\n\nSetup will restore its files. Your notes, settings and other data are kept", "This version is already installed in:\n{0}\n\nSetup will restore its files. Your notes, settings and other data are kept", "This version is already installed in:\n{0}\n\nSetup will restore its files. Your notes, settings and other data are kept"},
    {T::launchAtLogin, "Launch at login", "Launch at login", "Launch at login", "Launch at login", "Launch at login"},
    {T::installButton, "Install", "Install", "Install", "Install", "Install"},
    {T::updateButton, "Update", "Update", "Update", "Update", "Update"},
    {T::repairButton, "Repair", "Repair", "Repair", "Repair", "Repair"},
    {T::continueButton, "Close Aster and continue", "Close Aster and continue", "Close Aster and continue", "Close Aster and continue", "Close Aster and continue"},
    {T::openButton, "Open Aster", "Open Aster", "Open Aster", "Open Aster", "Open Aster"},
    {T::closeButton, "Close", "Close", "Close", "Close", "Close"},
    {T::runningHeading, "Aster is running", "Aster is running", "Aster is running", "Aster is running", "Aster is running"},
    {T::runningInstallBody,
     "Setup will close Aster after saving your data, and reopen it when the update is finished", "Setup will close Aster after saving your data, and reopen it when the update is finished", "Setup will close Aster after saving your data, and reopen it when the update is finished", "Setup will close Aster after saving your data, and reopen it when the update is finished", "Setup will close Aster after saving your data, and reopen it when the update is finished"},
    {T::runningUninstallBody,
     "Aster will be closed after saving your data, then removed", "Aster will be closed after saving your data, then removed", "Aster will be closed after saving your data, then removed", "Aster will be closed after saving your data, then removed", "Aster will be closed after saving your data, then removed"},
    {T::installingHeading, "Installing EndfieldHUD…", "Installing EndfieldHUD…", "Installing EndfieldHUD…", "Installing EndfieldHUD…", "Installing EndfieldHUD…"},
    {T::stepExtract, "Copying files…", "Copying files…", "Copying files…", "Copying files…", "Copying files…"},
    {T::stepStop, "Closing EndfieldHUD…", "Closing EndfieldHUD…", "Closing EndfieldHUD…", "Closing EndfieldHUD…", "Closing EndfieldHUD…"},
    {T::stepRegister, "Registering EndfieldHUD…", "Registering EndfieldHUD…", "Registering EndfieldHUD…", "Registering EndfieldHUD…", "Registering EndfieldHUD…"},
    {T::stepFinish, "Finishing…", "Finishing…", "Finishing…", "Finishing…", "Finishing…"},
    {T::installedHeading, "Aster is installed", "Aster is installed", "Aster is installed", "Aster is installed", "Aster is installed"},
    {T::updatedHeading, "Aster is updated", "Aster is updated", "Aster is updated", "Aster is updated", "Aster is updated"},
    {T::repairedHeading, "Aster is repaired", "Aster is repaired", "Aster is repaired", "Aster is repaired", "Aster is repaired"},
    {T::installedBody,
     "Open Aster from the Start menu. It runs in the notification area", "Open Aster from the Start menu. It runs in the notification area", "Open Aster from the Start menu. It runs in the notification area", "Open Aster from the Start menu. It runs in the notification area", "Open Aster from the Start menu. It runs in the notification area"},
    {T::failedHeading, "Aster was not installed", "Aster was not installed", "Aster was not installed", "Aster was not installed", "Aster was not installed"},
    {T::failedBody,
     "Setup restored the previous state; nothing was changed\n\n{0}", "Setup restored the previous state; nothing was changed\n\n{0}", "Setup restored the previous state; nothing was changed\n\n{0}", "Setup restored the previous state; nothing was changed\n\n{0}", "Setup restored the previous state; nothing was changed\n\n{0}"},
    {T::refusedHeading, "Setup did not change anything", "Setup did not change anything", "Setup did not change anything", "Setup did not change anything", "Setup did not change anything"},
    {T::refusedNewer, "A newer Aster ({0}) is already installed", "A newer Aster ({0}) is already installed", "A newer Aster ({0}) is already installed", "A newer Aster ({0}) is already installed", "A newer Aster ({0}) is already installed"},
    {T::refusedForeign, "The folder {0} already exists and was not created by Aster Setup", "The folder {0} already exists and was not created by Aster Setup", "The folder {0} already exists and was not created by Aster Setup", "The folder {0} already exists and was not created by Aster Setup", "The folder {0} already exists and was not created by Aster Setup"},
    {T::refusedIncomplete, "This setup is an incomplete developer build and cannot be installed", "This setup is an incomplete developer build and cannot be installed", "This setup is an incomplete developer build and cannot be installed", "This setup is an incomplete developer build and cannot be installed", "This setup is an incomplete developer build and cannot be installed"},
    {T::refusedPath, "The install folder path is too long or cannot be used:\n{0}", "The install folder path is too long or cannot be used:\n{0}", "The install folder path is too long or cannot be used:\n{0}", "The install folder path is too long or cannot be used:\n{0}", "The install folder path is too long or cannot be used:\n{0}"},
    {T::refusedWindows,
     "Aster requires Windows 11 (build 22000 or later). This PC runs Windows build {0}", "Aster requires Windows 11 (build 22000 or later). This PC runs Windows build {0}", "Aster requires Windows 11 (build 22000 or later). This PC runs Windows build {0}", "Aster requires Windows 11 (build 22000 or later). This PC runs Windows build {0}", "Aster requires Windows 11 (build 22000 or later). This PC runs Windows build {0}"},
    {T::damagedPayload, "This setup file is damaged. Download it again", "This setup file is damaged. Download it again", "This setup file is damaged. Download it again", "This setup file is damaged. Download it again", "This setup file is damaged. Download it again"},
    {T::busy, "Another Aster Setup is already running", "Another Aster Setup is already running", "Another Aster Setup is already running", "Another Aster Setup is already running", "Another Aster Setup is already running"},
    {T::closeFailed, "Aster could not be closed. Quit it from the notification area and try again", "Aster could not be closed. Quit it from the notification area and try again", "Aster could not be closed. Quit it from the notification area and try again", "Aster could not be closed. Quit it from the notification area and try again", "Aster could not be closed. Quit it from the notification area and try again"},
    {T::details, "Details", "Details", "Details", "Details", "Details"},
    {T::uninstallHeading, "Uninstall Aster {0}?", "Uninstall Aster {0}?", "Uninstall Aster {0}?", "Uninstall Aster {0}?", "Uninstall Aster {0}?"},
    {T::uninstallBody,
     "Aster will be removed from:\n{0}\n\nUnless you choose to delete them, your notes, settings and other data are kept in:\n{1}", "Aster will be removed from:\n{0}\n\nUnless you choose to delete them, your notes, settings and other data are kept in:\n{1}", "Aster will be removed from:\n{0}\n\nUnless you choose to delete them, your notes, settings and other data are kept in:\n{1}", "Aster will be removed from:\n{0}\n\nUnless you choose to delete them, your notes, settings and other data are kept in:\n{1}", "Aster will be removed from:\n{0}\n\nUnless you choose to delete them, your notes, settings and other data are kept in:\n{1}"},
    {T::deleteData, "Also delete my Aster data", "Also delete my Aster data", "Also delete my Aster data", "Also delete my Aster data", "Also delete my Aster data"},
    {T::uninstallButton, "Uninstall", "Uninstall", "Uninstall", "Uninstall", "Uninstall"},
    {T::confirmDataHeading, "Delete all Aster data?", "Delete all Aster data?", "Delete all Aster data?", "Delete all Aster data?", "Delete all Aster data?"},
    {T::confirmDataBody,
     "This permanently deletes your notes, settings, profile, calendar, archive, Reader library, map, saved sign-in and other Aster data in:\n{0}\n\nThis cannot be undone", "This permanently deletes your notes, settings, profile, calendar, archive, Reader library, map, saved sign-in and other Aster data in:\n{0}\n\nThis cannot be undone", "This permanently deletes your notes, settings, profile, calendar, archive, Reader library, map, saved sign-in and other Aster data in:\n{0}\n\nThis cannot be undone", "This permanently deletes your notes, settings, profile, calendar, archive, Reader library, map, saved sign-in and other Aster data in:\n{0}\n\nThis cannot be undone", "This permanently deletes your notes, settings, profile, calendar, archive, Reader library, map, saved sign-in and other Aster data in:\n{0}\n\nThis cannot be undone"},
    {T::deleteDataButton, "Delete data and uninstall", "Delete data and uninstall", "Delete data and uninstall", "Delete data and uninstall", "Delete data and uninstall"},
    {T::keepDataButton, "Keep my data", "Keep my data", "Keep my data", "Keep my data", "Keep my data"},
    {T::uninstallingHeading, "Removing EndfieldHUD…", "Removing EndfieldHUD…", "Removing EndfieldHUD…", "Removing EndfieldHUD…", "Removing EndfieldHUD…"},
    {T::uninstalledHeading, "Aster was uninstalled", "Aster was uninstalled", "Aster was uninstalled", "Aster was uninstalled", "Aster was uninstalled"},
    {T::dataKept, "Your data was kept in:\n{0}", "Your data was kept in:\n{0}", "Your data was kept in:\n{0}", "Your data was kept in:\n{0}", "Your data was kept in:\n{0}"},
    {T::dataDeleted, "Your Aster data was deleted", "Your Aster data was deleted", "Your Aster data was deleted", "Your Aster data was deleted", "Your Aster data was deleted"},
    {T::uninstallFailedHeading, "Aster was not removed completely", "Aster was not removed completely", "Aster was not removed completely", "Aster was not removed completely", "Aster was not removed completely"},
    {T::uninstallFailedBody,
     "Close programs that use these files, then run the uninstaller again\n\n{0}", "Close programs that use these files, then run the uninstaller again\n\n{0}", "Close programs that use these files, then run the uninstaller again\n\n{0}", "Close programs that use these files, then run the uninstaller again\n\n{0}", "Close programs that use these files, then run the uninstaller again\n\n{0}"},
    {T::notInstalled, "Aster is not installed in this folder", "Aster is not installed in this folder", "Aster is not installed in this folder", "Aster is not installed in this folder", "Aster is not installed in this folder"},
    {T::keptFiles,
     "These files were not created by Setup or are in use, and were kept:\n{0}", "These files were not created by Setup or are in use, and were kept:\n{0}", "These files were not created by Setup or are in use, and were kept:\n{0}", "These files were not created by Setup or are in use, and were kept:\n{0}", "These files were not created by Setup or are in use, and were kept:\n{0}"},
}};

constexpr bool ordered() {
    for (std::size_t n = 0; n < entries.size(); ++n)
        if (static_cast<std::size_t>(entries[n].id) != n) return false;
    return true;
}
static_assert(ordered(), "Setup text entries must follow the SetupText order");
} // namespace

std::string_view setupText(SetupText id, core::Language language) noexcept {
    const auto index = static_cast<std::size_t>(id);
    if (index >= entries.size()) return {};
    const auto& e = entries[index];
    switch (language) {
    case core::Language::simplifiedChinese: return e.zhHans;
    case core::Language::traditionalChinese: return e.zhHant;
    case core::Language::japanese: return e.ja;
    case core::Language::korean: return e.ko;
    case core::Language::system:
    case core::Language::english: break;
    }
    return e.en;
}

std::string setupText(SetupText id, core::Language language, std::initializer_list<std::string_view> arguments) {
    const std::vector<std::string_view> values(arguments);
    if (auto rendered = core::renderTranslation(setupText(id, language), values)) return std::move(*rendered);
    throw std::invalid_argument("Setup text arguments do not match its placeholders");
}

std::size_t setupTextArguments(SetupText id) noexcept {
    const auto text = setupText(id, core::Language::english);
    std::size_t count = 0;
    for (std::size_t at = 0; at + 2 < text.size(); ++at)
        if (text[at] == '{' && text[at + 1] >= '0' && text[at + 1] <= '9' && text[at + 2] == '}') ++count;
    return count;
}
} // namespace endfield::packaging
