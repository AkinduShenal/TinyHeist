# Milestones and acceptance gates
M1 — Offline vertical slice: native project, home, one sample map, joystick, walls, loot, exit, timer, one AI sentinel, result/retry. Unit tests for map, collisions, loot, scoring; actual simulator build if available. Gate: user can win and lose, retry without stale state. No online buttons falsely functional.
M2 — Stealth and polish: vision occlusion, abstract noise, AI state transitions, sneak/dash, lighting, audio, haptics, accessibility settings. Gate: stable frame rate target measured on device; clear cues; tests for vision and cooldowns.
M3 — Campaign: 3 fictional maps, stars, local persistence, seeded variations, map validator and original assets. Gate: unlocks and progress survive restart; every generated map reachable.
M4 — LAN co-op: discovery, room lobby, 2–4 players, host-authoritative rules, snapshots, reconnect/leave, shared quota. Gate: two physical iPhones on same network complete a match without internet; duplicate loot prevented. Permission denial handled.
M5 — Competitive LAN: role assignment, role-filtered visibility, guard vs thief, rematch. Gate: roles balanced enough for initial playtest; hidden entities absent from unauthorized snapshots.
M6 — Online private rooms: local Node server, versioned WSS protocol, matching rule tests, optional free-host deployment with approval. Gate: remote devices complete match; test latency, disconnect, cold start, invalid messages and quota. Do not imply free hosting is production-ready.
M7 — Release polish: assets, more maps, feedback, device testing, privacy, credits, App Store preparation. Paid membership only with approval. Public matchmaking and ranking deferred.

After each gate update STATUS.md: scope, changed files, build/test commands with actual outcome, manual test status, blockers, next milestone. Commit only if user requests. Never claim unrun checks passed.
