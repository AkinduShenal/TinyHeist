# Native iOS architecture
Proposed iOS 17+ Swift 5.9 or newer compatible toolchain, SwiftUI + SpriteKit, no third-party runtime dependencies. Use Xcode project and shared scheme. Project creation may require Mac tooling; do not pretend it exists in this pack.

## Modules
App/UI (SwiftUI, observable view models); GameCore (pure Swift models, fixed timestep, collision, rules, AI); GameRender (SKScene, SKTileMapNode, sprites, lighting); Input (joystick and contextual commands); Data (Codable JSON loader, validator, seeded PRNG); Networking (transport protocol, LAN, WebSocket); Audio/Haptics; Persistence (local settings/progress using Codable or SwiftData); Tests. Avoid massive single SKScene. Use dependency injection for clock, RNG and transport. Main actor for UI/rendering; isolate network/simulation state with actors or serial queues. No force unwraps for user data.

## Simulation
Grid coordinate system: x right, y down, origin top-left; cell center x+0.5,y+0.5. Convert to SpriteKit y-up in renderer. Use fixed 1/30 s step, axis-separated movement collision against solid cells, bounded player radius. Rules own state; renderer never decides captures or rewards. Seeded random for reproducible matches; AI states patrol, suspicious, investigate, chase, return using A* on fictional tile grid. Visibility computed with angle/distance and grid raycast. Guard capture only after exposure threshold. Use snapshots for network; no requirement that SpriteKit physics be deterministic across devices.

## Data schema
See GameData examples. Map rows rectangular, allowed symbols # wall, . floor; spawn, exit, relic and patrol coordinates must lie on floor; validate reachability via BFS, unique IDs and quota feasibility. Use bundle resources and explicit decoding errors. Sample map is a fictional arena.

## Server evolution
LAN host runs same Swift GameCore. Online Node.js/TypeScript authoritative server implements matching abstract rules using shared versioned JSON and golden test vectors. Avoid assuming Swift and JS floating point/physics match exactly; server is source of truth. Later consider shared core only if practical. Keep transports replaceable. No database required for MVP; rooms in memory. Persistent accounts/rankings deferred.

## Performance
Target 60 fps rendering on supported devices, 30 Hz simulation, 10–15 Hz network snapshots initially. Interpolate remote entities, local prediction later. Use texture atlases, culling, bounded effects. Profile on real devices; targets are not verified results.
