# Asset provenance

All runtime art is original and generated locally for Tiny Heist. No purchased, scraped or commercial game assets, runtime AI, external asset packages or paid services are used.

- Museum floor textures, glows, wall caps, floor inlays, exhibition pedestals, exit rune and miniature characters: `GameRender/ProceduralArt.swift` and `GameRender/MuseumScene.swift`, programmatic UIKit / SpriteKit drawing.
- Opaque 1024 px app icon: original geometric hood/relic design generated with `Scripts/generate_icon.py` (Python standard library).
- Menu symbols and interface glyphs: Apple SF Symbols and system fonts, used within the native Apple app.
- The initial M1 build used a silent fallback. Current original sound assets are credited below; no commercial music is included.
- The supplied seven SVG mockups and design specifications remain preserved as references. They are not production sprites.

## Expanded-environment revision

- Marble veins, wood grain, stone courses, brass skirting, original abstract framed paintings, glass exhibition cases, benches, potted plants and archive bookcases: `GameRender/EnvironmentArt.swift`, locally generated 128 px UIKit textures.
- Room carpets/inlays, contact shadows, exhibition labels, warm museum and cool archive light pools: `GameRender/MuseumEnvironment.swift`. Decorative furniture occupies solid authored map cells, so its collision agrees with the rendered environment.
- New museum and archive layouts are original fictional game arenas in `GameData/maps/museum_gallery.json` and `GameData/maps/neon_archive.json`.

## Original stealth audio

`Scripts/generate_audio.py` generates all 13 mono 22.05 kHz, 16-bit PCM files in `GameData/audio/` using Python's standard library with a fixed random seed. Original sounds: normal/quiet/guard footsteps, dash whoosh, loot chime, alert, investigate cue, capture, escape, failure and a looping ambient tone. No samples, commercial music, audio packs, external APIs or microphone recordings are used. AVFoundation plays prepared local voices.

## Operatives and takedowns

Original Shade/Echo/Runner portraits in `App/CharacterSelectionView.swift` and matching teal/violet/amber costumes in `GameRender/ProceduralArt.swift` use native shapes. Echo has an antenna, Runner a harness; a translucent Echo represents the replay. No Among Us artwork, characters, animations or sounds were copied. Two additional locally synthesized PCM cues, `takedown.wav` and `hologram.wav`, use the same standard-library generator; the takedown is a soft abstract impact without gore.

## Mission systems and additional maps

Clockwork Gallery, Verdant Conservatory and Lunar Depot are original fictional authored grids, reproducible with `Scripts/generate_missions.py`. Existing locally generated textures receive warm brass, garden-green and lunar-blue tints; original furniture arrangements, room names and route geometry distinguish each environment. `MuseumScene.swift` draws cyan console, violet passage and blue repair markers using native shapes/fonts; `PuzzleView.swift` uses system symbols and code-drawn switch/dial interfaces. No copied game artwork or external service is used. Task/passage/sabotage feedback reuses the existing original local PCM cues; no new licensed audio is introduced.

## Home character key art

`App/Assets.xcassets/HomeHeroShade.imageset/shade-hero.png` is original artwork generated with the built-in image_gen tool for this project: a teal hooded Shade carrying a glowing gold relic, on transparent alpha. The exact prompt is retained in `designs/home-hero-prompt.txt` (with the local generation copy also in `artifacts/home-hero-prompt.txt`). The selected generation is copied into the workspace from Codex's generated-images directory; no runtime image API or external asset dependency is used. This is promotional character key art; the in-game miniature remains code-drawn.

## Private-room server dependency

The gateway uses `ws` 8.23.0 under the MIT License (copyright Einar Otto Stangvik and contributors). The exact package and integrity hash are pinned in `Server/package-lock.json`; its license is reproduced in `Server/THIRD_PARTY_NOTICES.md`. Node and Swift official runtime images retain their bundled notices. No third-party game assets were added.
