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

Whole frame in Chromium on an Intel Arc A770, with 26 soldiers, 4 workers, 8 vehicles, trenches, bridges and pipes. Measured on 2027-01-01, before and after the work on frame times, in the same session. Each number is the mean, with the slowest 5% of frames in brackets, in milliseconds.

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| 1080p, table, before | 18.1 (24.6) | 16.8 (21.6) | 17.9 (21.0) | 20.3 (24.8) |
| 1080p, table, now | 16.8 (23.4) | 14.6 (17.7) | 16.4 (19.8) | 15.6 (18.3) |
| 1080p, solid cloud, before | 15.0 (20.0) | 14.9 (19.7) | 17.6 (22.5) | 19.3 (26.0) |
| 1080p, solid cloud, now | 13.0 (14.5) | 13.5 (14.7) | 17.1 (17.9) | 16.2 (16.8) |
| 1080p, on foot, before | 16.2 (21.3) | 15.2 (19.8) | 20.1 (25.2) | 19.4 (24.9) |
| 1080p, on foot, now | 16.0 (16.9) | 13.5 (15.3) | 16.7 (19.2) | 15.5 (16.9) |
| 4K, table, before | 23.0 (29.8) | 26.0 (35.7) | 29.5 (37.9) | 30.8 (40.9) |
| 4K, table, now | 21.0 (23.8) | 24.3 (25.6) | 24.4 (26.5) | 25.6 (28.4) |
| 4K, solid cloud, before | 23.2 (32.4) | 25.0 (34.9) | 41.1 (60.6) | 42.3 (58.7) |
| 4K, solid cloud, now | 22.0 (22.9) | 22.9 (24.3) | 29.6 (31.6) | 31.0 (33.4) |
| 4K, on foot, before | 27.3 (36.6) | 24.5 (30.8) | 39.4 (62.4) | 44.9 (67.0) |
| 4K, on foot, now | 22.4 (24.6) | 22.5 (23.8) | 31.4 (33.4) | 34.0 (36.4) |

Two runs each, except Ultra at 1080p now, which is one. Runs differ by about 1 ms. An older table in the history of this page is from before the mid-poly look, with a smaller crowd.

**Where the time goes at 1080p.** The processor does nearly all of it, so Low is hardly faster than High. About half is scripts and the match itself. About 3 ms is the browser handing over the picture, which the Windows build does not have. Taking away 700 draw calls of soldiers saved nothing that could be measured, so merging their parts is not worth the work.

**Where it goes at 4K.** Clouds take about 22 of 40 ms under a solid sky on Ultra. Bloom, MSAA, reflections, corner shade, soft shadows and grass are each lost in the noise there. The 3D resolution and the cloud detail are the two options that help a slow graphics card.

**What was done.** The picture of the clouds is no longer read back from the graphics card, which stalled it five times a second. Lines of sight skip what is nowhere near them. Parked vehicles do not feel the ground again every frame. The small map and the panels are written 20 times a second, and at once for what the player does. Fingers move only when they bend. Above 1080 lines the clouds take fewer steps, down to 60%, which leaves a faint grain that only shows when a 4K picture is magnified.

**Not measured.** The Windows build, weaker graphics cards, laptops and phones.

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
