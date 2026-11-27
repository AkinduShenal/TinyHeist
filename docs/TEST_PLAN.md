# Test matrix
- Map: valid fixture loads, malformed rows rejected, blocked spawn/exit rejected, unreachable quota rejected, unknown tile rejected.
- Movement: wall collision, bounds, diagonal normalization, fixed-step stability, dash cooldown, sneak speed.
- AI: wall blocks vision, outside cone not detected, exposure accumulates then resets, capture only once per event; path finds legal tiles.
- Rules: token unique collection, timer expiry, quota before exit, capture strikes, retry resets state, stars awarded only on completion.
- UI: home/start/retry/back, safe area, permission denial, reduced motion, large text, no fake buttons.
- LAN/online: host/join, invalid room, room full, ready/start, duplicate sequence, disconnect/reconnect, host departure, server authority, hidden entities not serialized, malformed payload, oversized packet, rate limit.
- Performance: measure frame time, CPU, memory, network messages and RTT on actual hardware; test 2 then 4 players and simulated latency/loss. Document device and results.

Suggested commands once project exists: `xcodebuild -list -project TinyHeist.xcodeproj`; `xcrun simctl list devices booted`; `xcodebuild -project TinyHeist.xcodeproj -scheme TinyHeist -destination 'platform=iOS Simulator,id=<SIMULATOR_UUID>' test`. Use actual available simulator ID. Server: `npm ci` after lockfile exists, `npm test`, `npm run build`. No executable project is included yet.
