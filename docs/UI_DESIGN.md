# UI and interaction specification
## Visual system
Landscape 844×390 reference canvas, scale to actual safe area; SwiftUI menus, SpriteKit gameplay overlay. Charcoal #101722, panel #1D2936, muted teal #50C9BC, gold #F5C56B, danger #F16D75, text #F1F4F8, muted #A4B0BD. SF Pro system fonts; title bold 36–44, heading 22–26, body 15–17, HUD 13–16. Rounded panels 12–16 pt; 44 pt minimum touch target. Do not rely on color alone. Use visible focus/pressed states, VoiceOver labels in menus and audio/haptic alternatives for alerts.

## Screen flow
Boot → Home → Solo missions → Gameplay → Result → Retry / Next / Home. Home → Multiplayer → Local or Online → Host/Join → Lobby → Gameplay → Results → Rematch. Settings accessible from home and offline pause. Unimplemented features show explicit Coming later state, not fake matchmaking.

## Screens
- Home: title left, hero fictional relic/map right, prominent Solo, Local, Online options; settings and profile secondary. Offline default.
- Mission selection: cards with name, duration, objective, stars and lock state. Start button and back navigation.
- Multiplayer menu: Local Wi-Fi and Online Private Rooms with concise network requirements; create/join. Join by discovered room (LAN) or short code (online). Manual IP fallback for dev.
- Lobby: room name/code, player slots, roles, ready toggle, host start when valid, leave; clear connecting/disconnected states. Never expose hidden game information.
- Gameplay: upper left objective and loot count; centered timer; upper right alert indicator and pause (offline). Lower left joystick; lower right sneak/action/dash. Keep map uncluttered. Contextual hints above controls. Show capture, danger and extraction with icon/text plus color. Fog and limited visibility for competitive play.
- Results: win/lose, banked score, stars (solo), team role and retry/rematch; no mandatory ad. Multiplayer rematch ready state.
- Settings: music/SFX sliders, haptics, reduced motion, left-handed control, sensitivity, privacy and credits.
- Errors: offline online-request message; local permission denied help; room full/invalid code; reconnect countdown; host left ends match gracefully in MVP.

Mockups in designs/ are layout references, not final sprites. Keep menus adaptive; use native safe area and support larger text in menus.
