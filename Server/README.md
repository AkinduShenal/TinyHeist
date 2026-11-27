# Tiny Heist private-room service

The Node gateway manages private room codes, readiness, input limits and reconnect tokens. A dedicated Swift process runs the same `GameCore` rules as the iPhone app at a fixed 30 Hz, emitting snapshots at 15 Hz. Clients send inputs; positions, collision, loot, tasks, sabotage, guard AI, captures and team results are computed by the authority. A team of 2–4 shares loot and objectives; one eligible escape wins. Solo best stars are not awarded for co-op.

## Run on this Mac

```sh
swift build --scratch-path .build -c release --product TinyHeistRoomHost
cd Server
npm ci --omit=dev --omit=optional --ignore-scripts
npm start
```

Health: `http://127.0.0.1:8787/health`. In each simulator, Home → Multiplayer → Connection, set `ws://127.0.0.1:8787/rooms`. Create a room on one client, join its six-character code on another, mark the guest ready and start as host. This local address does not provide internet access. Public clients must use a deployed `wss://.../rooms` address. The app deliberately has no fake public endpoint.

`AUTHORITY_BIN` can point at an explicitly built binary. `HOST`, `PORT` and `ROOM_LIMIT` configure the gateway. `npm test` runs real WebSocket integration checks using a separate localhost port. No account, secret or paid dependency is required for local testing. `ws` is MIT-licensed; `package-lock.json` pins the dependency.

## Prepared free-hosting path

`Server/Dockerfile`, root `.dockerignore` and `render.yaml` prepare a Docker web service on the **Free** plan. No service has been created, published or billed by this project. After you create a hosting account and choose to deploy this repository, use the generated service address with the `/rooms` WebSocket path in the app. You may also set the public address in the `TinyHeistServerURL` app plist entry before building for players; it is a public URL, not a secret.

1. Build/test locally: `docker build -f Server/Dockerfile -t tiny-heist-rooms:review .` then `docker run --rm -p 10000:10000 tiny-heist-rooms:review`.
2. Deploy a Docker Web Service using the root blueprint or Dockerfile. Keep one instance, the Free plan and `/health` as the health path. It listens on the provider's `PORT` on `0.0.0.0`.
3. Configure `wss://YOUR-SERVICE.onrender.com/rooms` in both apps. Verify create/join and an actual match from separate networks before considering internet play verified.

[Render's WebSocket documentation](https://render.com/docs/websocket) requires secure WSS publicly and describes connection interruption/reconnect behavior. [Its Free-instance documentation](https://render.com/docs/free) describes idle spin-down/cold starts, ephemeral storage and usage limits; this is a playtest option, not an always-on or permanently free production guarantee. No account signup, public deployment or paid upgrade was performed here.

## Room behavior and boundaries

Rooms are in memory, at most eight by default, four players each. All members must be connected/ready to start; host map changes reset guest readiness. Inputs are bounded and sequenced, one-shot actions are latched across network bursts, payloads/rates are limited, and the server never accepts client positions, score or results. Resume tokens are random, sent only to their owner and kept in app memory. Room codes/tokens are not logged. A stale input stops movement after 0.5s; a disconnected member has 10s to reconnect. Permanent guest departure restores their carried loot. Host departure ends the room. Idle lobbies and finished rooms expire after 10 minutes. A departure or disconnect during countdown returns the team to the lobby. Service restart loses rooms; there is no database or matchmaking.

Online menus do not pause the match. App backgrounding clears input; long suspension can exceed the reconnect window. Captured players can watch their crew continue. The host can return a finished match to the lobby for a rematch. No chat, social-deduction roles, public matchmaking or competitive mode is implemented.

Runtime images use the [official Swift container packaging approach](https://docs.swift.org/latest/documentation/swiftlinux/packaging/) and official Node image. See project `STATUS.md` for exact executed local/container/simulator checks and unverified public/device limits.
