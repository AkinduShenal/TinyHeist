# Milestone 1 implementation plan

1. Preserve and inspect the starter documents, all seven SVG references, sample game data and version 1 multiplayer contracts.
2. Create a dependency-free native Xcode project, shared scheme and iOS 17 landscape iPhone target, plus a Swift package for portable core tests.
3. Implement Codable data loading and strict map/mission validation, vector math, fixed 30 Hz simulation, collision, guard patrol/vision, relic interaction, extraction, capture, timer and scoring. Keep all rules outside SpriteKit.
4. Build original procedural museum art, characters, guard vision and clear objective feedback. Add safe-area SwiftUI home/mission/result/pause screens, analog joystick, held interaction, and instant retry. Show future modes as unavailable.
5. Add meaningful automated core and UI tests. Build and test using an actual available simulator; inspect home, gameplay and results at two iPhone landscape sizes. Record exact outcomes and any unverified device checks.
6. Update STATUS.md and add run instructions, asset credits and a file inventory. Stop at the M1 gate for user playtesting; do not implement or deploy future multiplayer services.

# Playtest revision — larger environments and mission progression

Authorized by user feedback after M1: enlarge the playable map and its on-screen scale, improve the environmental realism, and enable a working Next mission flow.

1. Preserve the original specification pack and M1 fixture; add an expanded museum and a distinct playable Neon Archive.
2. Add a validated campaign catalog and per-mission Codable completion records. Unlock the second mission on success, persist progress, and offer Next mission only when a real level exists.
3. Replace the small centered board with a close follow-camera, a useful overview/minimap, detailed original procedural floor/wall/furniture textures, framed art, glass exhibits, rugs, directional lighting and character shadows.
4. Make mission names, quotas, result labels, retry and selection data-driven. Add meaningful campaign, progression/persistence and touch-driven Next mission tests.
5. Run Swift tests and native simulator tests, inspect full-screen captures on large/small landscape iPhones, and record actual results and hardware limitations.

# Stealth and feedback update — approved after recommendations

Scope: the recommended first slice, smart guards + Sneak/Dash + sound. Rare-loot systems, randomized layouts, new challenges/decoys and multiplayer are not part of this update.

1. Extend the 30 Hz rules engine with held sneak, edge-triggered dash, fixed cooldown/duration, collision-safe movement and abstract movement noise. Preserve mission progression and current assets.
2. Separate guard perception/navigation into a pure Swift controller: patrol, suspicious, investigate heard/last-seen locations, chase visible targets, timed search and return. Never track an occluded player's current position without a legitimate new stimulus.
3. Add clear guard-status/noise feedback, responsive 44+ point Sneak/Dash controls, cooldown indicators and help on both landscape sizes.
4. Generate original short PCM sound effects and ambience locally; add pooled AVFoundation playback, audio/haptic preferences, pause/background/interruption behavior and silent fallback when a route is unavailable.
5. Test perception/memory, hearing vs walls, cooldown abuse, sneak/dash speed/collision, capture/reset and audio assets/persistence. Re-run playable campaign and native UI checks with the new stealth rules, inspect screenshots, and record actual results.

# Operatives and temporary takedowns — approved 2026-11-27

Scope: temporary non-graphic guard takedowns, three playable original operatives (Shade/Echo/Runner), character selection and star-based unlocks. No multiplayer, Nova, cosmetics store or unrelated challenge system.

1. Add simulation-owned behind-the-guard held takedowns, recovery/cooldown and legitimate discovery of downed teammates.
2. Shade starts unlocked with silent takedowns; Echo unlocks at 2 campaign stars and projects a bounded replay hologram; Runner unlocks at 4 stars with two sequentially recharging dash charges and a bag limited to the mission's achievable bonus quota.
3. Persist only valid unlocked selections, migrate existing saves, and snapshot the chosen operative for retry/next mission. Keep original game data/specifications intact.
4. Add original distinct costumes/portraits, a readable character/unlock screen, real in-game ability/context controls, recovery/decoy feedback and original local sound cues.
5. Test eligibility/occlusion, disabled-guard recovery, body discovery, decoy priority/memory/abuse, dash recharge/capacity, unlocks/persistence, campaign compatibility and native small/large landscape flows. Record actual build/test and hardware limits.

Operative update verification complete: 41 SwiftPM tests, 50 final native tests (47 unit + 3 UI), and 2 small-screen UI tests passed. Final screenshot review, asset integrity and original starter preservation passed. Details and remaining physical-device/balance checks are recorded in STATUS.md.

# Instant takedown follow-up — approved 2026-11-27

Replace the 0.4s takedown hold with one touch-down action resolved before guard patrol movement. Keep the behind/range/sight checks, full 15s recovery, existing cooldowns and held loot/extraction. Prevent a held/missed press from attacking a future target or becoming an accidental loot hold. Update touch labels/help; verify moving-target timing, queued short presses, cooldown abuse, recovery, native controls and campaign regressions.

Instant takedown verification complete: 43 SwiftPM tests, 53 native simulator tests and 2 small-screen UI checks passed; final result summaries and both-size help screenshots inspected.

# Tasks, sabotage, passages and map choice — approved 2026-11-27

Implement the recommended offline slice plus the user's explicit map/random-start request. Add Clockwork Gallery, Verdant Conservatory and Lunar Depot (five authored maps total). All maps become selectable; wins still save per-map best stars and unlock operatives. Random start chooses a validated map and avoids an immediate repeat. Retry retains the chosen map; results support another random run.

Add pure simulation-owned symbol sequence, switch matching and dial puzzles; timed blackout and exit-seal events with a repair console and visible timeout; paired passages with range, collision validation, sound and cooldown. New maps require their tasks plus quota to extract. Existing museum/archive keep optional side tasks and their previous quota-only extraction. Keep instant takedowns and existing abilities. Puzzles run live, can be closed and are dismissed on capture/pause/outcome.

Author distinct original environments and markers/minimap, readable native puzzle panels and a scrollable map picker. Test malformed content, objective/reward deduplication, sabotage repair/expiry/extraction, passages/hold abuse, reset/pause, random selection and actual playable new-map routes. Run native regression/UI flows on two landscape sizes and inspect screenshots. Preserve supplied starter resources and saves; no multiplayer, voting, secret roles or store are included.

Mission-system verification complete: 58 final SwiftPM tests, 72-test clean full iPhone run (67 unit + 5 UI), 69-test SE run (67 unit + 2 UI), plus 68 final native rule tests after the narrow last-dash-tick fix. Both landscape sizes were visually reviewed; all 22 original starter files remain byte-identical. Exact artifact paths and the distinction between full-run and final-rule coverage are recorded in STATUS.md.

# Character-led Home redesign — requested 2026-11-27

Replace the technical map preview and small statistics/copy with a large original character hero, clean title, one short line and a prominent Play action. Keep working Maps/Crew/Settings navigation and random-start behavior. Generate original transparent artwork through the built-in imagegen tool, copy it into the app asset catalog and preserve the exact generation prompt/provenance. Respect landscape safe areas, 44-point targets and Reduce Motion; validate the real menu/navigation on two simulator sizes and visually inspect captures. Multiplayer is currently unimplemented; a clarification about Local Wi-Fi versus online versus Home-only is pending while independent Home work proceeds.

User clarified: online private rooms over the internet, with no existing server/account; prepare for free hosting. Implement a native Create/Join/Ready/Start flow and an authoritative WebSocket room server, using the Swift rules engine instead of trusting clients. Validate locally before public hosting; public service/account deployment is not authorized or claimed. Provide Docker/Render preparation and explicit connection setup, expiry/disconnection handling and meaningful network/rule tests.


Character Home and online implementation complete: original built-in-generated key art is bundled; native private rooms share the Swift authority through a bounded WebSocket gateway; Docker/Render Free files and setup instructions are included. SwiftPM 67, full native 84, initial SE UI 3, macOS service 5 and Linux-container service 5 tests passed. Final focused native guest/host verification is recorded in STATUS.md. Public hosting/account setup and cross-network physical-device acceptance remain outside the completed local preparation; no deployment is claimed.
