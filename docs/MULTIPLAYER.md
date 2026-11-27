# Multiplayer architecture
## Local Wi-Fi (no hosting fee)
One iPhone hosts authoritative game simulation. Discover rooms with Bonjour and Network.framework TCP or UDP as appropriate; begin with framed TCP for simplicity. Declare NSLocalNetworkUsageDescription and NSBonjourServices (_tinyheist._tcp) in Info.plist. Handle permission denial and networks with client isolation. No internet required on functioning shared LAN. Manual IP join fallback for development. Host departure ends match in MVP. Test on two actual iPhones; simulator is insufficient to verify network permission and real-device discovery.

## Remote play (development first)
Node.js LTS + TypeScript + ws, local Mac server first. Public WSS endpoint via a free WebSocket-compatible host only after user approves. Render free tier is a candidate, not guaranteed capacity; check actual quotas, sleep/cold start and availability before deployment. No automatic paid upgrade. No persistent background clients; no guarantee of uninterrupted free service. Apple GameKit is a possible future transport, not required for MVP.

## Protocol
Version 1 JSON; see contracts/messages.json. Client sends input sequence, direction, action and tick; server validates range/rate, identity, role and cooldown. Never accept client positions, loot awards, capture or score as authority. Server sends role-filtered snapshots and reliable logical events. Lobby: create/join/ready/start/leave. Match state machine: waiting → countdown → active → finished. Short room codes plus unguessable session tokens; rate-limit guesses, max room size 6, expire idle rooms, reconnect within 10 s. Never log secrets. Public online use TLS. Reject oversized or malformed packets. Use sequence IDs to avoid duplicate actions. No exact hidden enemy positions in snapshots.

## Synchronization
30 Hz host tick, 10–15 Hz snapshots; interpolate remote entities, server correction for local movement. Send input at bounded rate (max 30/s). Reliable events for loot, capture, start/end; deduplicate by event ID. Reconnect sends full permitted snapshot. Match result computed by host/server only. Online room cap initially 2–4 players, expand after testing. Private rooms before public matchmaking. LAN host is trusted by friends; malicious host fairness is not guaranteed.

## Budget
Local play and local development $0 software hosting. Free cloud online testing conditional on provider limits and latency. WSS over TCP may exhibit head-of-line blocking; measure responsiveness, do not promise competitive-grade latency. No Redis, database, paid relay or account system in MVP. App distribution and existing hardware/subscription are separate costs.
