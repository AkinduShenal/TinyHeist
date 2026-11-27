# Milestone 1 file inventory

All 22 supplied starter files are preserved byte-for-byte. No pre-existing app code was replaced. The following files were added (STATUS.md is maintained during development):

- `App/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
- `App/Assets.xcassets/AppIcon.appiconset/Contents.json`
- `App/Assets.xcassets/Contents.json`
- `App/Assets.xcassets/LaunchBackground.colorset/Contents.json`
- `App/GameplayView.swift`
- `App/Info.plist`
- `App/ResultView.swift`
- `App/RootView.swift`
- `App/SettingsView.swift`
- `App/Theme.swift`
- `App/TinyHeistApp.swift`
- `GameCore/Collision.swift`
- `GameCore/GameData.swift`
- `GameCore/Geometry.swift`
- `GameCore/MapValidator.swift`
- `GameCore/Simulation.swift`
- `GameRender/MuseumScene.swift`
- `GameRender/ProceduralArt.swift`
- `Input/JoystickView.swift`
- `Scripts/generate_icon.py`
- `Scripts/generate_project.py`
- `Services/GameSession.swift`
- `Services/Preferences.swift`
- `TinyHeist.xcodeproj/project.pbxproj`
- `TinyHeist.xcodeproj/xcshareddata/xcschemes/TinyHeist.xcscheme`
- `TinyHeistTests/GameCoreTests.swift`
- `TinyHeistUITests/TinyHeistUITests.swift`
- `.gitignore`
- `Package.swift`
- `IMPLEMENTATION_PLAN.md`
- `STATUS.md`
- `RUNNING.md`
- `ASSET_CREDITS.md`
- `CHANGED_FILES.md`

Local verification outputs are under `artifacts/`; generated build caches are ignored by `.gitignore`. No commit, deployment, signup or purchase was performed.

## Larger-map and progression revision

Added:

- `GameCore/Campaign.swift`
- `GameData/campaign.json`
- `GameData/maps/museum_gallery.json` and `GameData/maps/neon_archive.json`
- `GameData/missions/gallery_01.json` and `GameData/missions/archive_02.json`
- `GameRender/EnvironmentArt.swift` and `GameRender/MuseumEnvironment.swift`
- `App/MissionMinimap.swift`
- `TinyHeistTests/CampaignTests.swift` and `TinyHeistTests/PreferencesTests.swift`

Updated:

- `App/RootView.swift`, `App/GameplayView.swift`, `App/ResultView.swift`, `App/SettingsView.swift`
- `GameCore/GameData.swift`, `GameCore/MapValidator.swift`
- `GameRender/MuseumScene.swift`
- `Services/GameSession.swift`, `Services/Preferences.swift`
- `TinyHeistUITests/TinyHeistUITests.swift`
- `TinyHeist.xcodeproj/project.pbxproj` (regenerated membership)
- `IMPLEMENTATION_PLAN.md`, `STATUS.md`, `RUNNING.md`, `ASSET_CREDITS.md`, `CHANGED_FILES.md`

Original starter documents, JSON, SVG references and message contracts remain preserved.

## Smart guards, Sneak/Dash and sound update

Added:

- `GameCore/SentinelController.swift` — perception, finite guard states, hearing and path memory
- `Services/GameAudio.swift` — prepared local AVFoundation voices and pause/volume behavior
- `Scripts/generate_audio.py` and all 11 `GameData/audio/*.wav` files — original offline synthesized audio
- `TinyHeistTests/StealthTests.swift` and `TinyHeistTests/AudioSessionTests.swift`

Updated:

- `GameCore/Simulation.swift`, `GameCore/GameData.swift`
- `Input/JoystickView.swift`, `App/GameplayView.swift`, `App/RootView.swift`, `App/SettingsView.swift`
- `Services/GameSession.swift`, `Services/Preferences.swift`, `GameRender/MuseumScene.swift`
- `TinyHeistTests/GameCoreTests.swift`, `TinyHeistTests/CampaignTests.swift`, `TinyHeistTests/PreferencesTests.swift`
- `TinyHeistUITests/TinyHeistUITests.swift`, generated Xcode membership and the implementation/status/run/credit documents

No supplied starter specification or original game JSON was replaced.

## Operatives, takedowns and unlocks (2026-11-27)

Added `GameCore/Operatives.swift`, `App/CharacterSelectionView.swift`, `TinyHeistTests/OperativeTests.swift`, and `GameData/audio/takedown.wav` / `hologram.wav`.

Updated core simulation/guard perception/campaign star totals; session/preferences/audio; Home/mission/gameplay/result navigation and controls; original character rendering and camera clearance; native persistence, campaign and UI coverage; the audio generator, Xcode membership, implementation plan, run instructions, status and asset credits. Existing source assets/specifications remain preserved; no package dependency or online service was added.

## Instant takedown follow-up

Updated `GameCore/Simulation.swift` (separate edge-triggered takedown, pre-patrol resolution), `Services/GameSession.swift` (queued one-shot input), `Input/JoystickView.swift` (touch-down and per-touch action latch), gameplay/crew help, core/session regression tests, and managed run/status/plan documentation. No original starter file, map, cooldown, audio asset or loot/extraction hold duration changed.

## Mission systems, five maps and random/manual start

Added `GameCore/MissionSystems.swift`, `App/PuzzleView.swift`, `Scripts/generate_missions.py`, `TinyHeistTests/MissionSystemsTests.swift`, three new `GameData/maps/` files (`clockwork_gallery`, `verdant_conservatory`, `lunar_depot`) and matching `GameData/missions/` files (`clockwork_03`, `verdant_04`, `lunar_05`).

Updated `GameData/campaign.json` and optional systems on the two expanded classic maps; core typed input/state, validation and extraction rules; session/context/modal lifecycle; audio event mapping; Home/map/results/crew/HUD/minimap UI; original environment tints/markers/blackout feedback; held-action touch cancellation; campaign, preferences, session and actual-touch UI tests; generated Xcode membership; plan/status/run/credits. All five maps are now available directly; per-map earned bests and operative star unlocks remain. Starter map/mission/character tuning, design documents, SVGs and future network contracts remain preserved.

## Character Home and online private co-op rooms

Added `App/HomeView.swift`, `App/OnlineLobbyView.swift`, `App/OnlineGameplayView.swift`, the original transparent `App/Assets.xcassets/HomeHeroShade.imageset/` character asset, `Services/MuseumSession.swift`, `Services/OnlineSession.swift`, `GameCore/OnlineProtocol.swift`, `GameCore/CooperativeGame.swift`, `TinyHeistTests/CooperativeTests.swift`, and `TinyHeistTests/OnlineSessionTests.swift`.

Added `Server/Authority/main.swift`, `Server/server.mjs`, `Server/tests/rooms.test.mjs`, pinned Node package/lock files, server README and dependency notices, `Server/Dockerfile`, `.dockerignore`, and `render.yaml`. Updated pure model Codable support and shared simulation hooks; room authority reuses the real Swift movement, AI, tasks, loot and extraction rules. Updated the session/renderer abstraction for remote crew, interpolation and spectating, generic puzzle UI, root navigation/audio lifecycle, app metadata, SwiftPM products, generated Xcode membership, native peer integration coverage, run/status/plan/credit documents. All 22 original supplied starter files remain byte-identical.

The public server URL is intentionally empty until a hosting service is deployed. No account, signup, public deployment or purchase was performed.


## GitHub upload preparation

Updated `.gitignore` to exclude all local artifacts, build-cache variants and private environment folders. Added `designs/home-hero-prompt.txt` as the tracked generation prompt and updated asset credits/status. No game behavior or supplied starter file changed. The user explicitly authorized uploading the full source project to `AkinduShenal/TinyHeist`.
