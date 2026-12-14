# Allen Scripts unified interface

The Helluva Boss preset uses original online artwork: SpindleHorse portraits, logo and promotional background/cast images, plus the Stolas series render cataloged by Hellaverse Wiki. Image sources are recorded in [assets/helluva/SOURCES.md](assets/helluva/SOURCES.md). Customization → Characters contains the cast selector and decoration switch. Images load asynchronously and cache locally; gameplay controls do not wait for artwork. The new palette applies once, then later appearance preferences remain saved.

Run `node ui/build_helluva_ui.mjs` from the repository root after changing the Helluva components or shared library. It embeds the component sources and synchronizes the backend's bundled `AllenInterface` with the standalone library.

Customization → Characters → Animated Scene adds optional Blitzø, Loona and Stolas loops, with Scene Speed adjustable from 50–200%. It defaults to Off. PNG sprite sheets preserve the GIF frame delays; one shared Heartbeat pauses playback when the window, page, banner or decorations are hidden. Static cast art remains visible until an atlas finishes loading. Only the chosen atlas is downloaded and cached.

Rebuild the atlases on Windows with `./ui/build_helluva_sprites.ps1`, then run the UI build command above. Each atlas stays below 1024×1024, with two-pixel gutters. Source GIF URLs and frame counts are fixed in the converter so a changed source fails the build explicitly. Roblox's AnimatedImage importer is currently a Studio beta, so live playback uses the stable ImageLabel crop properties.

allen_scripts_hub.lua detects the game and opens its game entry script directly. Generic games use top-level tabs from the shared runtime. Forsaken and Hajime Rising entries now prepare their original backend source with explicit UI control metadata, then display the same MoroElite-based Allen Scripts interface via ui/dedicated_game_interface.lua. Their gameplay adapters remain unchanged.

The preparation is idempotent and validates its source anchors before executing anything. Original standalone backend files remain preserved. Their game entry files provide the unified interface when launched through the universal loadstring.

Cobalt Remote Spy's bundled code and feature entry are removed from allen_scripts_backend.lua. The Allen10111 title, watermark, silent cat/startup sounds, right-click camera movement, top-level tabs, profile/configuration actions and cleanup are retained.

UI source: https://github.com/Morozhka144/GUI2222, upstream c4173cd6c63bd836d626583289d0785808a24287. Source attribution and Lucide MIT notice remain.

Checks: both prepared game scripts compile with Luau; repeated preparation does not duplicate the interface; mocked Forsaken/Hajime controls update settings, actions execute, dropdown changes propagate, and unload clears the interface and backend. Generic Ink Game UI and dispatcher routes were previously tested. Live Forsaken/Hajime game behavior and physical Android/iOS testing remain pending.
