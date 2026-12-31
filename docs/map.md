# Map

Explore an offline terrain map with country outlines. Drag to pan, scroll or pinch to zoom, and use the zoom controls for smaller steps. Reset returns to 3× zoom around the approximate local country. The default comes from the Mac’s time zone, with its region as a fallback, using the OS’s bundled time-zone table. The time zone takes priority over language/formatting region. This is a coarse reference, not verified physical location; a manually configured or outdated time zone can be wrong. If neither setting resolves, the map uses the world origin.

Right-click to add a pin. Click a pin to cycle its marker style; right-click it again to delete it. Clicking the map dismisses the selected pin's coordinates. Country highlighting follows the map's center.

The map uses simplified terrain and boundaries for a decorative overview. It does not call a location service, scan nearby networks, or load street maps. The region reference is computed at launch and is never sent anywhere. Saved custom cameras and all pins remain intact; only former fixed starting cameras migrate to the new default. Pins stay on this Mac.

Older time-zone aliases and canonical zone paths resolve before the region fallback.
Former starter coordinates migrate even when saved in version 4 at an old zoom.
Windows uses its configured OS geographic region offline, with a neutral origin
when it is unavailable; native Windows execution has not been verified here.

A saved pan and zoom are restored when reopening the HUD. The Region Reference
panel continues to show the OS-derived default country while you explore elsewhere.
To return to that default, click the **↺ button beneath −** on the left of the map.
Reset returns to 3× zoom and keeps all pins. Pin coordinates belong to the marker;
they do not report the computer’s physical location.
