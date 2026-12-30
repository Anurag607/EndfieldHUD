# Now Playing

Now Playing reads metadata and controls from supported local music applications.
It can show embedded artwork and timed lyrics supplied by the player. It never
queries LRCLIB, NetEase or a cover-art service. When a player supplies only a web
artwork URL, the cover remains unavailable rather than downloading it.

Music controls may require Automation or Accessibility permission. The HUD's
local-only policy does not control the music application's own network behavior.
