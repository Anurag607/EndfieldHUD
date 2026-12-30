# Settings

The interface is English. Previously saved language selections load safely and
resolve to English. Set the appearance, overlay placement, clock, shortcut and
launch-at-login behavior here.

Recording mode hides private HUD content for presentations; it does not create
a recording. Local features request OS permissions where needed. Review optional
audio capture, music automation, Accessibility and notifications in OS settings.

About shows the version and credits. Remote update checks, automatic downloads,
external feedback forms and release links are disabled. Build a reviewed checkout
manually to update. See the [feature catalog](feature-catalog.md) for retained
features and [removed features](../REMOVED_FEATURES.md) for intentional omissions.

## Desktop backdrop

While the HUD is open, its full-screen backdrop defaults to a uniform 60% black
overlay with 20% native blur intensity. The backdrop fades out with the HUD;
it stays dark in both light and dark themes. No extra vignette darkens the edges.
The existing Background brightness and Blur amount controls can override these
defaults. Previously saved custom values remain in effect; restore display defaults
or set brightness to 40% and blur to 20% to use these values.

Blur uses the operating system's native material blend, rather than a percentage
of a Gaussian radius. Low-power mode and OS accessibility/transparency policies
can disable or reduce native blur. No screenshot is taken for this effect.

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
