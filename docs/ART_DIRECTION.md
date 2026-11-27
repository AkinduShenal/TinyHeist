# Art direction and asset production
Semi-realistic 2D top-down, clean silhouettes, painted floor tiles, depth from wall caps and soft shadows, muted midnight colors with warm gold objectives. Fictional abstract museum; avoid accurate real facility layouts. Stylized miniature characters, not photorealistic humans. Readability before realism.

## Asset manifest (M1)
Floor tile, wall tile/cap, pillar, relic token, exit rune, thief idle/walk/sneak, sentinel idle/walk, vision cone, alert ring, joystick, interact icon, dash icon, capture effect. Start with SKShapeNode / generated textures and original vector art. Later replace with original sprites using consistent 64 px tiles and 128 px character sources. Use 4-direction animation with 4–6 frames per walk cycle; optional 8-direction later. Texture atlases, pooled effects, no unnecessary per-frame allocations. Optional SKLightNode and normal maps after performance test; low-effects setting.

## Audio
Original or properly licensed short UI tick, relic chime, footsteps, abstract alert tone, capture cue, ambient loop. First prototype can use silent audio fallback. Record asset origin/license in ASSET_CREDITS.md. No copied commercial game assets. No purchases.

## Visual polish acceptance
Player and guards distinguishable at small size; tokens and exit always readable; shadows cannot conceal UI. Test at least two landscape sizes. Avoid rapid full-screen flashes, offer reduced motion and adjustable sound.
