# Settings

The interface is English. Previously saved language selections load safely and
resolve to English. Set the appearance, overlay placement, clock, shortcut and
launch-at-login behavior here.

Recording mode hides private HUD content for presentations; it does not create
a recording. Local features request OS permissions where needed. Review optional
audio capture, music automation, Accessibility and notifications in OS settings.

About shows the app/version plate and local update status. Network, author,
credits and license rows are omitted; required license files remain distributed.
Remote update checks, automatic downloads,
external feedback forms and release links are disabled. Build a reviewed checkout
manually to update. See the [feature catalog](feature-catalog.md) for retained
features and [removed features](../REMOVED_FEATURES.md) for intentional omissions.

## Desktop backdrop

While the HUD is open, its full-screen backdrop defaults to a uniform 60% black
overlay over the local wallpaper with a 20-point Gaussian blur (20% of the 0–100-point radius range). The backdrop fades out with the HUD;
it stays dark in both light and dark themes. No extra vignette darkens the edges.
The existing Background brightness and Blur amount controls can override these
defaults. Previously saved custom values remain in effect; restore display defaults
or set brightness to 40% and blur to 20% to use these values.

On macOS, wallpaper rendering uses local image data and never a desktop screenshot.
Low Power visual mode sets the blur radius to zero. If a readable wallpaper is
unavailable, an original geometric backdrop is rendered locally with the same
blur radius. Native material is the last fallback if image rendering fails. The Windows port retains its prior native material blend. See
[HUD presentation](system-overlay.md) for decoding bounds and layout limitations.

## Monitor scaling

The HUD fits a 1000 x 640 logical canvas plus navigation margins into the active
monitor. Its layout now grows with larger logical displays instead of stopping
at the previous laptop-sized scale ceiling. Retina/high-DPI backing density is
handled separately, so equivalent logical sizes retain the same visual proportions.
Moving between displays triggers layout and raster-density refresh. Glyph buffers
have an explicit 8-pixel-per-point cap to bound memory use on very large displays.

The user-selected HUD scale remains available. Extreme manual zoom or offsets
can intentionally move content outside the screen; restore display defaults to
return to the automatic fit.

The default heading is **COMMAND DECK / LOCAL OPERATIONS**. Aster remains the app name. Title text remains customizable.
