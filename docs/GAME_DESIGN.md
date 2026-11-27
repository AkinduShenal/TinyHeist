# Game design document
## Identity
Tiny Heist (working title) — Every Move Matters. iPhone landscape, top-down 2D simulation with semi-realistic lighting and stylized props. Fictional museum fantasy challenges, not simulations of real buildings or security systems. Accessible casual controls with skill-based replayability.

## Core loop
Choose mission → move through abstract rooms → collect glowing relic tokens → avoid sentinel vision and magical alert zones → reach exit with quota before timer → score → instant retry/rematch. Each match 90–180 seconds initially. No forced ads, streak penalties or paid advantages.

## Controls
Left floating joystick for analog movement; right contextual interact (collect / rescue / exit); hold sneak button for slower movement, tap dash (cooldown). Optional left-handed layout later. Pause available offline only; online pause cannot stop the match. Use proximity and visible prompts, not complex menus.

## Initial tuning (playtest required)
Simulation 30 ticks/s; render target 60 fps. Walk 3 tiles/s; sneak 1.5; dash 5 for 0.4 s with 5 s cooldown. Player has 2 capture strikes; first strike drops carried token and respawns at safe spawn with 2 s invulnerability, second eliminates in solo. Sentinel cone 75 degrees, range 4 tiles, 0.6 s exposure threshold; walls block line of sight. Abstract noise pulses generated from movement state, not device microphone. Token values 100/250/500; initial mission quota 500. Collect by holding interact 0.4 s within 0.6 tile. A token can be collected only once. Exit succeeds only when quota reached and player interacts within zone. Time expiry loses. All thresholds configurable.

## Modes
- Solo: AI sentinels, 1 player, offline; fixed missions with up to 3 stars (completion, quota bonus, no capture). Resume only between missions.
- Co-op: 2–4 thieves vs AI; shared quota, team wins if at least one eligible player exits with quota banked; captured players spectate initially, rescue later. No duplicate token claims.
- Versus: 2–6 players; default 3 thieves vs 1 guard for 4 players, 4 vs 2 for 6; 2 players 1v1. Thieves win by banking quota before timer; guards win by preventing quota or eliminating all thieves. Alternate roles for rematch. Guard sees only permitted visible entities.
- Loot Race (later): players compete on banked tokens, ties by earlier exit; bots optional.

## Distinctive mechanics
Echo decoys (fictional hologram) replay last 2 seconds of player motion; shared relics require two players standing on glowing pads; shifting magical doors change routes on a visible countdown. These are game abstractions. Introduce one mechanic at a time after core fun is proven. Make counterplay obvious and cooldowns visible.

## Progression
Three initial chapters after M1: Midnight Museum, Neon Archive, Clockwork Gallery. Unlock with mission completion; cosmetics only. Seeded variations of token locations and sentinel patrols after map validation. Use explicit seed for rematch. No loot boxes or paid power.
