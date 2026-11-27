# Run Tiny Heist

## Xcode / iPhone simulator

1. Open `TinyHeist.xcodeproj` in Xcode 15 or newer with an iOS 17+ SDK (development was verified using Xcode 27.1).
2. Select the shared **TinyHeist** scheme and an available iPhone simulator.
3. Press **Run**. Home has a character hero, **PLAY** for a random mission, **Maps** for manual selection, and **Multiplayer** for private rooms. All five maps are available immediately; scroll the map grid to choose Clockwork Gallery, Verdant Conservatory or Lunar Depot. **Random** is also available in the picker. Random selection avoids the previous map within this app session; retry keeps the map. This selects among validated authored maps rather than generating new layouts.
4. Drag the joystick to move, tap **SNEAK** for quiet movement, and **DASH** for a loud burst. Tap **TAKEDOWN** from behind for an instant hit; guards recover after 15s. Hold **COLLECT** near relics and **EXTRACT** at the exit. The first capture drops the latest relic and respawns with 2s protection; the second ends the run. Every mission starts at 180s.
5. Midnight Museum and Neon Archive retain quota-only extraction (750 / 1,000 points) with optional side tasks. The three new maps require **three tasks and loot quota**: Clockwork 750, Conservatory 1,000, Depot 1,000. Their bonus quotas are 1,250 / 1,750 / 2,000. Completed tasks add up to 6s, capped at the original time limit, once per run. Tasks never award loot.
6. Cyan markers open **TASK**: repeat a symbol sequence, match four switches to their visible targets, or rotate and lock a dial. Tasks run live, so guards keep moving; close the panel or use its Pause button if necessary in solo play. Online menus leave the shared match running. Capture closes the task. Pause freezes the full simulation, including sabotage and cooldowns; restart resets the run.
7. New-map sabotage begins with a **blackout at 6s for 18s** and an **exit seal at 40s for 20s**. The blackout dims the environment and reduces guard vision range to 60%; the exit seal actually blocks extraction. The blue console near spawn opens **REPAIR** with a switch pattern. Repair ends the active event early; otherwise its visible countdown restores the system automatically. These are fictional game events.
8. Violet paired markers open **PASSAGE**, an instant trip to the matching marker with a 3s cooldown and hearing pulses at both ends. Holding/missing the press cannot arm a future teleport. The minimap shows tasks, passages and active repair in addition to relics, exit and player.
9. Results provide retry, Home and either **Next mission** or **Random map**. Winning saves each map's best score/stars. Stars unlock Echo at 2 and Runner at 4; replaying a map improves its best rather than farming extra unlock stars. Existing progress/settings and completed classic missions are preserved. Map locks are removed to support direct selection/random play.

## Physical iPhone

1. Connect an iPhone running iOS 17+ to the Mac and select it in Xcode.
2. In the TinyHeist target's **Signing & Capabilities**, choose your Personal Team and change the bundle identifier if Xcode requests a unique one.
3. Enable Developer Mode on the phone if prompted, approve device trust, then Run from Xcode. Personal signing is managed by Xcode and may expire; no service is purchased by this project.
4. Hold the phone in landscape. Playtest the joystick, haptics, interruption/resume behavior and legibility. Physical-device checks have not been performed here.

## Command-line verification

```sh
# Core tests on macOS; no simulator or third-party dependency required.
swift test --scratch-path .build

# Discover an available simulator UUID.
xcrun simctl list devices available

# Full native tests include online host/guest checks: first start the local room service below.
# Use an actual UUID from the list (this is the verified iPhone 16 Pro simulator).
xcodebuild -project TinyHeist.xcodeproj -scheme TinyHeist \
  -destination 'platform=iOS Simulator,id=F9376E65-95F9-4ADD-9DE5-996160AFD250' \
  -derivedDataPath .derivedData -parallel-testing-enabled NO \
  test CODE_SIGNING_ALLOWED=NO

# Core-only simulator checks:
xcodebuild -project TinyHeist.xcodeproj -scheme TinyHeist \
  -destination 'platform=iOS Simulator,id=F9376E65-95F9-4ADD-9DE5-996160AFD250' \
  -derivedDataPath .derivedData -only-testing:TinyHeistTests \
  test CODE_SIGNING_ALLOWED=NO
```

The project and shared scheme are checked in as files; no generator installation is necessary. To regenerate project membership after adding Swift files, run `python3 Scripts/generate_project.py`. Generate the original icon with `python3 Scripts/generate_icon.py`. These scripts use only Python's standard library. `python3 Scripts/generate_missions.py` reproduces the three new authored map/mission files.

Core package sources are also compiled directly into the native app target; this keeps the Xcode project independent of package resolution. Core test imports switch automatically between the app module and the Swift package.

## Layout and source ownership

| Path | Responsibility |
| --- | --- |
| `App/` | SwiftUI navigation, menus, HUD, pause, results, settings, app metadata and original icon |
| `GameCore/` | Framework-independent campaign/progress, models, data validation, collision, navigation, visibility and 30 Hz mission rules |
| `GameRender/` | SpriteKit follow camera, detailed generated stone/wood/wall/prop textures, scenery, miniature characters and lighting |
| `Input/` | Joystick and held-action touch controls |
| `Services/` | Simulation/UI adapter, Codable local preferences/bests and optional Core Haptics |
| `TinyHeistTests/` | Core rule and data tests, run in SwiftPM or hosted XCTest |
| `TinyHeistUITests/` | Native touch, menu, pause/restart, extraction, next-level and saved-unlock UI tests with screenshots |
| `Scripts/` | Reproducible project and icon generation |
| `GameData/`, `designs/`, `docs/`, `contracts/` | Preserved starter specification/data; future network contracts are not an active transport |
| `artifacts/` | Local verification logs, test result bundles and exported screenshots |

The offline game has five authored maps: Midnight Museum (24×17), Neon Archive (28×19), Clockwork Gallery (26×20), Verdant Conservatory (28×21), and Lunar Depot (30×19). The original 15×11 map remains a regression fixture. Tasks, timed sabotage, passages, original sound and Shade/Echo/Runner are implemented. Online private co-op rooms are implemented; public internet availability requires deploying the included server and setting its secure URL. Secret roles and voting remain future work. Physical-device sound quality, haptics, thermal behavior and frame rate still require hardware playtesting. See `STATUS.md` for actual verification results and the next acceptance gate.

## Sound and comfortable controls

Sound effects and ambience volumes are saved locally and adjusted under Settings. The AVFoundation session respects Silent Mode and mixes with other audio. The game never records microphone input; hearing is calculated from simulation events. App backgrounding and audio interruptions pause an offline mission; press Resume to continue. An unavailable audio route never blocks gameplay, and the settings screen reports unavailable audio.

Sneak is a clearly indicated tap-to-toggle button rather than requiring a third held touch alongside joystick/interact. Its simulation intent remains a held boolean; pause/retry clears it. Dash is edge-triggered, so holding or rapidly repeating requests cannot bypass its cooldown. Guard statuses and noise rings provide visual alternatives to sound; Reduce Motion suppresses dash trails and animated noise expansion.

Original audio can be regenerated without external tools or services:

```sh
python3 Scripts/generate_audio.py
```

## Crew and takedowns

- **Shade** starts available. Tap **TAKEDOWN** within 0.85 tile behind an unaware sentinel. The action fires on touch-down in the next simulation tick, before the guard’s next patrol step; no hold is needed. A successful takedown disables that guard for 15s and recharges in 20s. Shade makes no guard-hearing pulse, but teammates can still see the downed guard.
- **Echo** unlocks at **2 campaign stars**. Tap **DECOY** to project a 4s hologram replaying your last 2s of movement. It attracts guards through vision and abstract hearing; it never collects loot or captures anyone. Guards prioritize a visible real player and dispel a decoy on reaching it. Ability recharge: 18s. Takedown recharge: 25s, with a 5-tile noise pulse.
- **Runner** unlocks at **4 campaign stars**. Two dash charges refill one at a time, every 5s. A second charge cannot interrupt the current burst. The bag limit equals the mission's bonus target (1,250 / 1,750), so both normal and bonus goals remain possible; choose relics that fit. Takedowns have Echo's noise/recharge.

Crew selection is saved locally and used when starting missions. Retry preserves the session's operative. Each mission's **best** stars count once: escape, reach the bonus quota, and avoid captures, up to 3 stars per mission. Replays improve a best rather than farming extra unlock points. Old progress and audio settings are retained.

The right-hand specialty panel is passive information for Shade/Runner and a real DECOY button for Echo. A recovering guard has no active vision cone and displays its recovery countdown. Takedown recharge is shown above the action control.

Takedown uses a separate one-shot input: holding the touch cannot automatically attack a future target, and a takedown press cannot turn into a loot hold after the target falls. COLLECT and EXTRACT still use 0.4s holds. The 15s guard recovery and character cooldowns are unchanged.

## Online private rooms (2–4 players)

The app and server are implemented and tested locally. No public service or hosting account has been created. See [Server/README.md](Server/README.md) for the Docker/Render Free hosting preparation and exact setup steps.

1. Build the authority: `swift build --scratch-path .build -c release --product TinyHeistRoomHost`.
2. In `Server/`, run `npm ci --omit=dev --omit=optional --ignore-scripts`, then `npm start`.
3. Home → Multiplayer → Connection: simulators on this Mac use `ws://127.0.0.1:8787/rooms`. This is local development only; physical iPhones need the same deployed **WSS** address, such as the URL supplied by your hosting service with `/rooms` appended. The app ships with an empty public URL.
4. Create a room and share its six-character code. Guests enter the code and mark themselves ready. The host picks any of the five maps; changing maps resets guest readiness. Two to four connected, ready players are required. A guest leaving/disconnecting cancels an active countdown.
5. Everyone uses their chosen operative. Loot, tasks, sabotage, guards and the mission clock are shared and computed by the Swift server. One eligible teammate extracting wins for the team. Co-op does not award solo campaign bests or unlock stars.
6. The match continues while a player's menu is open. Backgrounding clears movement; a connection has a 10s reconnect grace, after which a guest is removed and their carried loot is restored. Host departure ends the room. Captured players spectate a surviving teammate. The host can return a finished match to its lobby for a rematch.

Local gateway verification: `cd Server` then `npm test`. A native online UI test also needs the localhost server running on port 8787; the remaining unit/solo tests run independently. Container verification can use `TEST_PORT=18888 TEST_EXTERNAL_SERVICE=1 npm test` against a container published on localhost port 18888. Tests use genuine input and server snapshots; they do not inject authoritative positions or wins.

Public WSS, cross-network play and physical-device multiplayer have not been verified. Render Free has idle/cold-start and usage limits; rooms are in memory and do not survive service restarts. No credentials or paid services are required by the local implementation.
