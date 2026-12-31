# HUD navigation and battery

Press Ctrl + backtick or choose Open overlay from the menu bar. Use the side buttons to switch sections, scroll the right-side list for more, and click the lower-left card for your profile. Storage and Activity Monitor sit below the center.

Escape backs out of editing or a menu before closing the HUD. Closing keeps Aster running. The red power button asks before playing the closing animation and quitting.

The battery bar expands on hover and otherwise becomes a circle after its initial display. Charge/battery notifications use English. CHARGE MODE describes the visual charging state; it does not promise a higher charging speed. Device readings depend on what macOS and the accessory expose.

Display settings control appearance, tilt, animations and which screen hosts the HUD. Work Mode can continue while the HUD is hidden.

## Wallpaper and margin instruments (macOS)

The HUD covers the underlying windows with the configured local wallpaper,
rendered in memory. The default black tint is 60%. Blur amount is a normalized
radius: 20% means a 20-point Gaussian blur on a 0–100-point scale, not 20% opacity
of a blurred image. Low Power visual mode sets the radius to zero. The wallpaper
is decoded to at most 3072 pixels per side on a serial worker; it is never saved
as a screenshot. If macOS cannot provide a readable wallpaper (including some
video/dynamic wallpapers or a deleted original image), a bounded original
geometric pattern is drawn locally and receives the same Gaussian blur. If
image rendering itself fails, native material is the last fallback; macOS
controls that material’s blur radius. No Screen Recording permission is requested.

The wallpaper currently uses centered aspect-fill. Unusual tiled/stretch
wallpaper layouts and animated wallpaper frames may differ from the desktop.
The tint and backdrop share the HUD’s finite deployment/retraction envelope.
The final model opacity is retained after the animation ends.

Wide displays show four passive peripheral instrument panels: workstation
cores/memory/battery, approximate region, local workspace and network policy.
They use existing snapshots and static OS metadata, with no new polling, timers,
or interactive targets. Compact screens hide these panels to protect the main
controls. Colors, routing ticks and corner brackets are original vector work,
using industrial visual cues reviewed in the [official Endfield material](https://endfield.gryphline.com/en-us/news/1340)
and [hub interface reference](https://gamewith.net/akendfield/72426).

These refinements are implemented for the installed macOS app. The Windows port
retains its previous native backdrop/map presentation and has not been tested
on Windows; it does not yet have the wallpaper renderer or margin instruments.
Account Linking navigation/owner registration has been removed from both ports.

The default heading is **COMMAND DECK / LOCAL OPERATIONS**, separately from the
Aster application name. Test runs deliberately show the temporary Endministrator
profile. Close the test instance and launch normally to use the saved local
profile and Mac account identity. `--ui-test --interactive-review --power
--no-onboarding` keeps a temporary review overlay open across app-focus changes;
it does not alter normal preferences.
