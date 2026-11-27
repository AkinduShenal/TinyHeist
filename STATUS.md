# Tiny Heist — character Home and online private rooms

Updated 2026-11-27. The user approved online private rooms over the internet and, having no existing server/account, requested preparation for free hosting. Native client, authoritative room service, Docker image and Render Free configuration are implemented. Local macOS, Linux-container and simulator checks are recorded below. **No public service has been deployed; internet play still requires a hosting account, deployment and the resulting secure server URL.**

## Implemented

- Clean character-led Home: original transparent Shade key art replaces the map preview; large title and PLAY, Maps and Multiplayer, with Crew/Settings icons. PLAY keeps the five-map random/no-immediate-repeat behavior. No statistics or small promotional paragraphs. Landscape safe areas, full touch targets and Reduce Motion are retained.
- Native Create / Join / Ready / map choice / countdown / Start flow, six-character room codes, sharing and a 2–4-player roster. All guests must be connected and ready; changing the map resets readiness. A departing/disconnecting member cancels countdown. No fake public endpoint: multiplayer setup explicitly asks for the room server address.
- Shared-map co-op using the real Swift `GameCore` authority at 30 Hz. Clients send sequenced inputs, never positions, loot awards or wins. Server owns movement/collision, guards, instant takedowns, operative abilities, shared loot/tasks, sabotage, passages, captures and team extraction. One eligible survivor extracts to win. Co-op does not award solo bests/unlock stars.
- Native 15 Hz snapshots with render interpolation, visible named teammates/decoys, personal cooldowns/bag limits and shared objectives. Captured players spectate surviving crew. Menus keep the match live; backgrounding clears input. Guest reconnection uses a random in-memory token with 10s grace; permanent departure restores carried relics, and host departure ends the room. Host rematch returns the team to its lobby.
- Node WebSocket gateway with pinned MIT `ws` dependency, version/content checks, payload/rate/room/connection bounds, finite input clamping, stale-input neutralization, latched one-shot commands, heartbeat and bounded buffered output. Swift authority preflights all bundled map content. Rooms are in memory, expire while idle and disappear on restart.
- Free-hosting preparation: root `render.yaml`, `.dockerignore`, `Server/Dockerfile`, exact local/container instructions and public WSS setup in `Server/README.md`. Native URL validation requires WSS for public hosts and permits insecure WS only on loopback for development. The shipped public server URL is empty.

## Existing solo game retained

Five authored maps remain directly selectable or available through PLAY/Random: Midnight Museum (24×17), Neon Archive (28×19), Clockwork Gallery (26×20), Verdant Conservatory (28×21), Lunar Depot (30×19). New three maps require three tasks plus quota; classic maps keep optional side tasks and quota extraction. All have paired passages; new three have timed blackout and exit seal with repair. Instant behind-guard takedowns, 15s recovery, Shade/Echo/Runner, saved per-map bests/star unlocks, next mission, retry, guard perception, original local sound and comfort settings remain implemented. All 22 supplied starter files stay byte-identical.

## Actual verification

Environment: Xcode 27.1 (27A9275), iOS 18.1 simulators; macOS SwiftPM; Docker Engine 29.6.1, local Linux ARM64 image using official Swift 6.2 / Node 24 images. Public hosting and AMD64 deployment have not been tested.

| Check | Actual result / evidence |
| --- | --- |
| SwiftPM pure rules | **67 passed**, 0 failures. `artifacts/online-core-coop.log`. Existing 58 plus 9 co-op tests. |
| Complete native iPhone 16 Pro suite | **84 passed** (78 unit + 6 UI), 0 failures/skips/runtime warnings; xcresult summary checked. `artifacts/online-final-pro.xcresult`, `online-final-pro-summary.json`. Includes real WS second peer, actual solo extraction/Next/relaunch/Echo, live puzzles/repair/passage, random/retry, Home/settings and Crew. |
| iPhone SE native UI | **3 passed**, 0 failures. `artifacts/online-final-SE.xcresult`. Home/settings, Crew and native host with real WS peer. |
| macOS gateway/Swift service integration | **5 passed**, 0 failures/skips. `artifacts/online-server-final-tests.log`. Version/unknown-code failures, host-only map/readiness/start, four-player capacity/leave, countdown cancellation, real server movement/100-point shared collection, forged state rejection and token resume. |
| Linux hosting image | **Build succeeded**. `artifacts/online-docker-final-build.log`. Release Swift authority compiled inside Linux, non-root runtime and healthy HTTP service. |
| Integration against exact Linux image | **5 passed**, 0 failures/skips. `artifacts/online-docker-tests.log`. Real WebSockets reached the container and its Swift authority. |
| Latest native guest/host against Linux image | **3 passed** (1 URL-validation unit + 2 UI), 0 failures/skips/runtime warnings; summary checked. `artifacts/online-linux-native-SE-clean.xcresult`, `online-linux-native-SE-clean-summary.json`. Native guest Join/Ready/Play/Leave and native host Create/Start/movement/Leave both use the real Linux authority. |
| Metadata / preservation | Project and app plist pass `plutil -lint`; transparent hero is 1254×1254 RGBA PNG. All **22 original starter files** match the ZIP byte-for-byte: `artifacts/online-integrity.json`. |

The complete 84-test run and initial SE checks preceded only a correction to optional-task footer wording and clearing a previously open room menu on returning to the lobby. The passing final focused native run rebuilds these changes and adds the app's guest Join/Ready path against the Linux service. No additional full-suite run is inferred from that focused check.

Pure co-op tests cover solo movement/dash parity and one global clock, simultaneous relic deduplication, teammate extraction using shared quota, departure restoring loot, shared task progress/time rewards/sabotage timing, personal passage cooldowns, all-captured outcome, timeout priority, malformed crews/injected fields and bounded snapshots without replay histories. Existing solo tests still use active guards and real gameplay. Network/native tests use actual input and server snapshots; no authoritative position, score or victory is injected.

## Visual review and artifacts

The original Home design and both-screen native navigation were reviewed using full-screen simulator screenshots. The character is visible in the built app, the title/buttons fit, Maps/Crew/Settings still navigate, and online lobby/HUD show both real actors. Final large-screen screenshots are under `artifacts/online-final-pro-review`; small-screen Home/room screenshots are under `artifacts/online-final-SE-review`; latest guest-ready/host/actual co-op screenshots are under `artifacts/online-linux-native-SE-clean-review`. All were visually inspected at 874×402 and 667×375 landscape points. Hero generation used the built-in imagegen tool; exact prompt: `artifacts/home-hero-prompt.txt`; asset: `App/Assets.xcassets/HomeHeroShade.imageset/shade-hero.png`; provenance: `ASSET_CREDITS.md`.

Earlier milestone evidence and the pre-change status are retained in `artifacts/status-before-character-home.md` and earlier named result bundles. Native WebSocket peers can emit socket-close diagnostics when intentionally leaving; completed xcresult summaries determine failures/runtime warnings. No product crash or public connectivity result is inferred from those diagnostics.

## Reproduce / remaining boundary

See `RUNNING.md` and `Server/README.md`. Start the local service before running the online UI tests. `swift test --scratch-path .build` runs pure rules without a service; `cd Server` then `npm test` starts an isolated integration service after the release authority is built. The Docker instructions package the same authority and data.

A local review container is temporarily available at `ws://127.0.0.1:8787/rooms` (health `http://127.0.0.1:8787/health`), also published on port 18888 for gateway tests. This loopback address works on this Mac's simulators; it is not an internet server address. Stop this session's container with `docker stop tiny-heist-rooms-review` when finished.

No hosting signup, credentials, public deployment, purchase or commit was performed. The next internet acceptance gate is deploying the prepared Free-plan service, setting its `wss://.../rooms` address and testing actual create/join/gameplay from separate networks. Render Free has cold starts/idle and usage limits; it is a playtest option. Two physical iPhones, device speaker/haptics, frame rate, thermal behavior and latency feel remain unverified. Social-deduction roles, voting, public matchmaking and a cosmetic store are not implemented.


## Final verification note

The initial focused guest test failed because its test peer stopped calling receive while XCTest configured the app, causing the server heartbeat to close that peer. The actual native app already receives continuously. The test peer now uses the same continuous-receive behavior, retains bounded messages and closes explicitly; its main-actor helpers compile without the earlier concurrency warnings. That failed runner became stuck finalizing, was interrupted and then terminated, and was confirmed exited before booting the simulator and starting the passing clean run. An intervening test-only async-assert compile error was corrected before execution. Neither failed artifact is counted as passing evidence. No production heartbeat was weakened to make the test pass.

Final clean native guest/host tests passed against the Linux hosting image. Docker inspection confirms `healthy`, non-root `tinyheist` user and `linux/arm64`. The latest build has no source/compiler warnings from the app/tests; Xcode emits its standard optional AppIntents metadata-extraction notice because this game has no AppIntents dependency. Public WSS/account deployment and two-device cross-network verification remain pending as explicitly stated above. All authorized local implementation and free-hosting preparation are complete.


## GitHub source upload — authorized 2026-11-27

The user requested uploading this project to `https://github.com/AkinduShenal/TinyHeist.git` for the Render setup. The remote was inspected and has no branches/commits. Source publication completed on `main`; initial source commit `9236998bc9a74b0784c381332f13a0446ebd81fa` was pushed and independently matched against GitHub using `git ls-remote`. The existing app/server implementation is retained; build caches, `node_modules`, local test results/screenshots and private environment folders are excluded through `.gitignore`. The generated character's exact prompt is also saved at tracked `designs/home-hero-prompt.txt` so asset provenance remains available without uploading local artifacts.

All references to `artifacts/` in prior verification sections refer to local evidence, which is intentionally excluded from the source repository. All 22 supplied starter files remain preserved. This upload does not create or deploy a Render service and does not make public internet play live. Earlier statements about no commits/publication describe the pre-upload milestone.


Upload validation: 120 tracked source/resource/document files, approximately 2.49 MB before Git compression; required app/server/Docker/Render files are included. No build/test artifacts or dependency/cache/private environment folders were tracked. Sensitive literal-pattern review found no matches; all 22 supplied starter files still match the original ZIP. `git diff --cached --check` and project/app plist validation passed. Game/runtime source did not change, so the previously recorded passing rule/native/server tests were not repeated for this publication-only update. Local upload evidence is retained in `artifacts/github-upload-review.json` and `artifacts/github-push-verification.json`.

Render setup can now select repository `AkinduShenal/TinyHeist`, branch `main`, Docker runtime, Dockerfile `Server/Dockerfile`, empty Root Directory and the Free instance type. The upload itself did not create, configure or deploy a Render service.
