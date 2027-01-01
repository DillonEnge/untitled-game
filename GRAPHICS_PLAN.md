# Graphics options

Status: built. This page says what exists, what it costs, and what was left out.

## Options

The menu has four tabs: Game, Graphics, Sound and Controls.

| Group | Option | Choices |
|---|---|---|
| Quality | Quality | Auto, Low, Medium, High, Ultra, Custom |
| Display | Fullscreen, Show frame rate | on, off |
| | Frame limit | 30, 60, 120, none |
| Image | 3D resolution | 50% to 100% |
| | Edge smoothing (MSAA) | off, 2x, 4x |
| | Brightness | small range |
| Light | Shadows | off, hard, soft |
| | Shade in corners, Bloom, Reflections | on, off |
| World | Cloud detail | light, medium, fine |
| | Grass | near, normal, far |
| | All smoke and sparks | on, off |
| Comfort, on the Game tab | Screen shake, Bright lightning, Player colors | slider, on or off, red or orange for the other player |

Picking a preset sets the options under it. Changing one of those turns the preset to Custom. Brightness, Display and Comfort stay outside the presets.

## Presets

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| 3D resolution | 70% | 85% | 100% | 100% |
| MSAA | off | 2x | 2x | 4x |
| Shadows | hard | hard | soft | soft |
| Bloom | off | on | on | on |
| Shade in corners | off | off | on | on |
| Reflections | off | off | on | on |
| Clouds | light | medium | fine | fine |
| Grass | near | normal | normal | far |
| Smoke and sparks | fewer | all | all | all |

**Auto** is what a new player gets. It starts as High and draws at most about 2560 x 1440 3D pixels. Below 45 frames a second for 4 seconds it takes one step down: reflections and cloud detail, then lighter clouds and no corner shade, then resolution, then MSAA, then the rest. It never steps up again until the game restarts. A phone starts three steps down. No step changes the kind of shadow, because that compiles every material again: it froze the match for 0.8 seconds on a fast computer.

## Techniques

- **ACES color curve**, always on, with the lamp, moon and ambient light tuned to it.
- **Soft shadows** that follow the lamp, softer when it is low or clouded over.
- **Shade in corners** (`corners.gdshader`). Godot's own SSAO barely shows at this scale and is applied after the clouds, so it could mark what a cloud hides. This one is drawn before anything see-through, and its reach grows with distance.
- **Light through flesh** (`flesh.gdshaderinc`) for hearts, cables and skin. Real subsurface scattering needs another renderer. This one wraps light around the shape and turns its edge red.
- **Mirror** (`mirror_view.gd`): the table drawn a second time, upside down at half size. Ponds, oil and wet ground use it.
- **Caustics** on pond beds. Up close they are a sharp net. From the table only a shimmer is left.
- **Glass and liquid** (`glass.gdshader`, `fluid.gdshader`): both work out how far each line of sight travels through them, so thick edges are greener and deep liquid hides more. The liquid has a rocking top, bubbles, shafts of light and caustics on the heart. It is always on.
- **Rim light** on units, stronger at a slant.
- **Emission** above full brightness for fire, forge, lamps, flashes, tracers and rocket flame, so that bloom picks up only those.

## Cost

Whole frame in Chromium on an Intel Arc A770, with a crowd of soldiers:

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| 1080p, table | 10.8 ms | 10.9 ms | 13.1 ms | 13.1 ms |
| 1080p, on foot | 10.2 ms | 11.0 ms | 12.5 ms | 12.9 ms |
| 4K, table | 16.3 ms | 22.4 ms | 24.7 ms | 26.6 ms |
| 4K, on foot | 15.9 ms | 24.2 ms | 24.2 ms | 24.8 ms |

Each option alone, at 4K: 3D resolution 70% saves 5.5 to 5.9 ms, and medium clouds save 3.1 to 3.3 ms. MSAA 2x costs 1.5 to 1.6 ms, bloom 1.0 to 1.5, reflections 1.0 to 1.8, corner shade 0.2 to 1.9, and the ACES curve about 1. At 1080p each is about 1 ms or less, near the noise.

At 1080p the processor does much of the work, and no graphics option fixes that. Weak laptops and phones are not measured.

## Fairness

- Clouds, fog and rain cannot be turned off. The rules, not the picture, decide who is seen.
- Brightness has a small range, so it cannot turn night into day.
- Grass is drawn only and never hides a unit in the rules.

## Left out

- FSR, TAA, FXAA, SMAA, screen reflections, bounced light and Godot's volumetric fog need a renderer that does not run on the web.
- Texture quality: the models have no picture files. Their small bumps and grain are made by the game itself (`BoardView.bumps`, `noise.gdshaderinc`), at one size.
- Motion blur and depth of field hurt reading the board.
- Shadow map size: changing it while the game ran had no visible effect. The cause is not known, so there is no option for it.
- VSync: the browser decides on the web. Add it for the Windows build if players see tearing.
