# Weather plan: a water cycle under the glass

Status: phase 1 is built, except for the graphics measurement on real devices, and phases 2 to 5 are built. The playtest between people is deferred. The new weather sets sight, leaving and speed. The numbers below come from throwaway prototypes of the cycle, the cloud shader and the lamp's rail, unless marked "to measure".

## What changes for the player

Today a timer switches the whole table between clear (45 s), rain (30 s) and fog (15 s). The new weather is local, and each step visibly causes the next:

1. The lamp climbs. The table warms, and the ponds shrink as they evaporate.
2. Vapor rises over the ponds and gathers into clouds under the glass.
3. A cloud that gets thick enough turns dark and rains. The rain refills the ponds and wets the ground.
4. The lamp sets. The table cools, and the vapor that is left settles as fog.
5. The lamp rises again and burns the fog off.

Nobody needs a forecast panel. Low ponds and heavy clouds mean rain soon. A setting lamp means fog soon.

One day lasts 6 minutes: 4 of light and 2 of dark. (It was 120 s at first.) A match starts at noon.

| Share of the time | Now | Prototype |
|---|---|---|
| Mostly clear table | 50% | 45% |
| Rain | 33%, everywhere | 28%, on more than 5% of the table |
| Fog | 17%, everywhere | 24%, on more than 30% of the table |

First rain came at 19 s and first wide fog at 71 s. The shares are not exclusive, so they need not add up to 100%. Total water is the main dial: 80 units gave 82% clear and no wide fog, and 140 gave 40% clear.

## Two limits that shape the design

- **Godot's own volumetric fog is not available.** `FogVolume` needs the Forward+ renderer. This game uses Compatibility, and the web build cannot use anything else. The clouds are therefore raymarched in our own shader. A prototype ran correctly in the web build in Chromium, from the table and on foot.
- **Weather decides who can be seen, so it is part of the simulation.** Every machine must compute the same clouds. The simulation runs a coarse grid, and the shader only draws that grid. The shader never decides a rule.

## Simulation

New `battlefield/air.gd`, `class_name Air extends SimulatedIdentity`. It replaces `Cloud` and the weather fields in `Rules`.

**Grid.** Cells are 18 m, 30 x 16 = 480 cells over the whole table. The first version simulated one half and reflected it, so both bases got identical weather, but the mirrored clouds looked wrong. Now each match draws one random number, `luck`. The wind and the wandering patches where cloud and fog form follow from it and the hour. Ponds, heat and odds are the same for both sides, and only chance decides who stands under a cloud.

**State.** Five `PackedFloat32Array`s (`warm`, `wet`, `vapor`, `cloud`, `fog`), one flag per cell for `raining`, and `hour`. That is about 5 KB. Pond water is not stored: it is the fixed total minus all other water, so rounding can never create or lose any.

**Step.** Five times a second, `dt` = 0.2:

| Step | Rule per cell | Prototype value |
|---|---|---|
| Heat | warms by lamp height and distance, less under cloud or fog; cools toward 0.12 | 0.060 up, 0.040 down |
| Evaporate | pond and wet ground become vapor, faster when warm | 0.030, 0.012 |
| Form cloud | vapor becomes cloud when `warm` is above 0.42 | 0.10 |
| Form fog | vapor becomes fog when `warm` is below 0.46 | 0.22 |
| Burn off | fog becomes vapor when `warm` is above 0.34 | 0.55 |
| Rain | starts when `cloud` passes 0.95, stops at 0.4. Its strength `pour` eases toward 0 to 1 by how thick the cloud is, and lands 2 s of wind away | 0.35 of the cloud per second at full strength |
| Lightning | `charge` builds where `cloud` is over 1.0 and `pour` over 0.6, moves with the wind, and leaks elsewhere. At 1 it strikes and drains 3 cells around. Only `pour` over 0.72 can bring it to the ground | about 3 to 8 bolts in 150 s, at least 1.6 s apart |
| Return | 55% of the rain goes to the ponds, the rest wets the ground and drains | 0.02 per second |
| Wind | four overlapping swirls that turn over 5 to 11 minutes and never repeat, so at one place the wind holds its direction for about 94 s, 0 at the glass, plus a pull toward thick cloud. Smoke and embers follow it | 14 m/s at most, usually 5 to 10 at its strongest place; 3 m/s pull |

Total water is 360 units. The gap between the rain start and stop values makes separate showers instead of constant drizzle.

**Rules that read it.** These replace every use of `Rules.weather`:

- `Air.depth(from, to)`: how much cloud and fog lies on a line. It clips the line to the glass and samples about every 3 m.
- `Rules.blocker()` returns `"cloud"` when that depth passes one limit. Fog at density 1 gives 10 m of sight, 0.6 gives about 17 m, and thinner fog gives more. Today it is always 16 m. This removes the separate `FOG_SIGHT` checks in `soldier.gd`, `board_view.gd` and `bounds_draw.gd`.
- `Commander.way_out()` uses the same line to the head. Thin fog lets you leave, and thick fog does not. Today all fog blocks it.
- `Rules.pace(speed, at)` slows a unit only where it rains, or in a pond. Five call sites pass a position.

## Ponds

Drawn by `battlefield/sky_view.gd` with a Sculta model. Six ponds: (±76.5, ±30) with radius 10, and (±215, 0) with radius 12. They mirror across the river and between the two seats. They sit clear of buildings, trees, trenches and bases, and of the ranges where deposits spawn.

Ponds are shallow. From phase 4 units wade through at reduced speed, so orders and pathing stay unchanged. The water surface shrinks and grows with the pond level.

## Lamp and rail

- A circle of radius 360 m, centered on the table and standing across the river. The lamp rises behind one base, passes overhead, and sets behind the other. The heat uses the mean of the lamp and its mirror image, so neither base is warmed first.
- At the resting table view, the lamp is out of frame whenever it is above the table at 16:9. On a 21:9 screen it shows at the side edge for about 10 degrees after it rises and before it sets.
- Only the upper half of the rail is drawn, and the lamp goes dark as it sets, so the part that would be in frame is never shown. It never comes between a player's seat and the table.
- You see the lamp when you look up on purpose: tilting up at the table, or from a soldier on the ground.
- From the table, the light is a `SpotLight3D` at the lamp itself, so light and shadows spread out from it. On foot, the `DirectionalLight3D` stands in for finer shadows, turned the way the lamp lies from the camera. It is also the moon. Clouds shade the ground under them. The hall lights are down, so night is truly dark: the same light turns into faint moonlight, and the fires glow. Units and ground stay readable. Shadows have their own setting, and nothing else turns them off. Labels and marks are screen drawings and are not affected.

## Drawing the air

`battlefield/weather_view.gd` is rewritten, with a new `battlefield/air.gdshader`:

- One box fills the glass. Each pixel marches through it in 24 steps and stops at solid objects by reading the depth texture.
- The grid is uploaded as a 30 x 16 texture five times a second, blended between updates. A small repeating 3D noise texture breaks up the edges.
- One extra sample toward the lamp shades each step. Thick cloud goes dark before it rains, which is the player's warning.
- Rain is a leaning curtain under each cloud, which dims but never hides, 7,000 thin drops over the table, and denser drops and splashes round a camera on foot. The shaders share the wind through `wind.gdshaderinc`.
- **The glass must rise from 14 m to 40 m.** Clouds need the depth to look like volumes. Rockets already arc to 30 m, through the present lid. The taller casing still fits the table view. It rose again to 60 m on 2026-12-29. The clouds went up 20 m with it, to between 38 and 58 m, and are as thick as before.
- A Settings choice for cloud detail (24, 12 or 8 steps) covers slow machines and phones.

**What you see must match the rule.** Noise may only thin a cloud that does not block sight. Where the grid blocks a line, the drawing must be opaque. F3 puts a red cross on ground that they hide from the camera.

The lumps and stripes of the prototype are gone. Grain is still visible in soft edges, more so at 12 steps.

## Order of work

Each phase ends with the game playable and the live site updated.

1. **Prove the cost.** Add `Air` with no effect on play. Measure simulation time per tick, rollback cost and a late join, natively and on the web. Run the cloud shader in the real scene on your graphics card and a phone. Stop and rethink if the step takes more than 1 ms or the table view falls below 60 frames per second.
   Measured so far, with `Air` in the real match:

   | What | Result | Limit |
   |---|---|---|
   | One weather step, native | about 0.17 ms, five times a second | 1 ms |
   | One weather step, web, repeated back to back | under 0.01 ms | 1 ms |
   | Guest's rollback time on one computer | 35 to 40 ms a second with weather, 33 to 34 without | none set |
   | Late join | grid equal on host and guest at every shared sample, no resyncs | equal |
   | Share of one day and a quarter | clear 53%, rain 25%, fog 21% | none set |
   | Frame rate on a graphics card and a phone | not measured | 60 a second |

   The menu can show the frame rate.
2. **Lamp, rail, ponds and taller glass.** Visible day and night. The old weather still sets the rules. Built: the darkest moment measured 75% as bright as the table was before.
3. **Volumetric drawing.** Clouds, fog and local rain drawn from the grid, beside the old rules on a menu switch. Built, with `Air.depth` ready for phase 4. In screenshots of rain and dawn from the table, every crossed spot lay under solid cloud or fog. Over a day and a quarter: clear 50%, rain 32%, fog 17%.
4. **Switch the rules.** Sight, leaving and speed read `Air`, and ponds slow units. Delete `cloud.gd`, `cloud.tscn`, the cloud model, `Rules.Weather`, its timers, and `spawn_clouds`. Built. Cloud detail is a setting, and drops by itself below 45 frames a second. With 22 soldiers in fog a whole tick took 0.38 ms.
5. **Tune and document.** Bot matches, HUD text, minimap cloud cover, player and technical docs, `PLAN.md`. Built, except for tuning from a playtest, which is deferred. The small map showed cloud gathering in a checkerboard of single cells, so cloud now evens out slightly each step (`CLOUD_BLUR`). In the 150 second check that gives 66% clear, 18% rain and 15% fog, against 50%, 32% and 17% before. Then change `WATER` in `air.gd` first: less water gives a clearer table.

## Players move the weather

Added after the phases above. Both ways use things that were already there, and only move water, so the total stays the same.

- **Boiling a pond.** A worker carries 20 L of oil to a pond and burns it in 10 s. That turns 5 of up to 40 parts of its water into cloud, which the wind takes along. In tests it drifted 0 to 105 m in 30 s.
- **Airburst.** An MLRS rocket goes off in the clouds, on the line from its target to the seat of the player who fired it. 60% of the cloud there turns to vapor and the rest rains. The hole is about 80 m wide and lasts 7 to 9 s under a closed sky. Six rockets make it last 9 to 11 s.
- **Reading the wind.** Lines at the ponds show where their steam will go while a worker is selected. Arrows on the small map show the wind over the whole table.

A fan that blows clouds was considered and left out until these two have been played with.

## Tests

- `test_air.gd` runs a day and a quarter: water adds up, a day has rain, fog and clear spells, ponds change level, and reflected places share a cell. Phase 4 adds: the depth of a line is the same from either end.
- `test_weather.gd` boils a pond and bursts a cloud with real orders, and `test_bot_weather.gd` checks that the bot does both.
- Two machines agree through a full day, and a late join lands on the same air.
- `test_sight`, `test_stage6`, `test_drive`, `host_leave` and `client_leave` set the weather directly today. They move to two debug commands: set the hour, and fill a cell with cloud or fog.
- Screenshots of noon, rain and dawn from both seats and on foot, to confirm the lamp stays out of the resting view.

## Risks

| Risk | Answer |
|---|---|
| Graphics cost is unknown. The prototype ran only on a software renderer. | Phase 1 measures it. Then fewer steps, or drawing at half size. |
| Rollback copies 5 KB of air and may repeat steps. | Phase 1 measures it. Then 24 m cells, or a step twice a second. |
| Sight lines cost more than the present box tests. | Clip to the glass first, and skip empty air. |
| Transparent rings, rocket smoke and glass sort badly against the volume. | Fixed draw order, checked in phase 3. |
| Weather decides fights by luck. | Reflection is exact, the cycle is readable, and one dial makes it milder. |

## Decisions for you

The plan above uses the recommended choice in each case.

1. **Is the weather the same for both sides?** Recommended: yes, reflected across the river. The alternative is free weather, which looks more natural but can favor one base.
2. **Does the lamp pass over the river line or over the bases?** Changed to over the bases, with equal heat on both banks. First recommended: the river line, for fairness. Over the bases gives a sunrise from left or right, but warms one base first.
3. **Can units enter ponds?** Recommended: wade, slower. The alternative is to block them like the river, which needs pathing around them.
4. **How long is a day?** Recommended: 120 s. Shorter makes the weather matter more often. Longer makes it easier to plan around.
