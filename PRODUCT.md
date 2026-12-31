# Product

<!-- impeccable:product-schema 1 -->

## Platform

windows

## Users

Two people play one live match. One hosts, the other joins with a room code. One player can also play alone against the bot, at three levels. Each player watches the table from their own seat and tries to destroy the opposing heart.

## Product Purpose

Oil and Iron is a temporary title for a castle-raid inspired tabletop war game. Success right now is a readable two-player match: table orders, possession, economy, and a heart kill, with the board still legible.

## Positioning

Each player commands from a seat above a glass-cased table, then can hop into a soldier and fight from that soldier's eyes. The opponent can see the floating head and the glow on the possessed soldier.

## Operating Context

The primary ship target is the Windows build. Players get it through the Engehost Games launcher, or extract the release zip and run `OilAndIron.exe`, keeping `OilAndIron.pck`, `purr_godot.windows.x86_64.dll`, and the `purr` folder beside it. The browser build at https://oil.engehost.net/ is secondary and uses the same match.

A match starts from Host, Join or Play the bot. Auth stays off unless the game starts with `--auth`. Design docs sit at `/docs/` and technical docs at `/docs/technical/`.

From the table, a player plans structures, orders soldiers, queues forge work, makes squads, moves the weather, and can possess a soldier. The table works with mouse and keyboard and on a touch screen. Possession uses a short camera flight. Leaving a possessed soldier requires hopping while facing that player's own head.

## Capabilities and Constraints

- The match must use Godot. All 3D modeling must use Sculta. Networking must use Cheetah from Purrnet.
- The board stays unstyled graphical primitives until gameplay and mechanical or technical polish are shown.
- The economy follows Austrian economics as far as that is possible and relevant: mined metal, carried goods, machines, fuel, and time costs.
- Two players share one table. Units cannot cross the oil river except over a built bridge.
- The win condition is destroying the opposing cyber heart. After 15 minutes the side with more heart and glass left wins.
- Stage 7 lumber-oil and lake plumbing stay unimplemented until explicitly confirmed.
- The title Oil and Iron is temporary.
- Open: the final title, and any later graphical pass after the current match loop is readable.

## Brand Commitments

The current name is Oil and Iron, and it is temporary. The repository description uses that temporary title.

## Evidence on Hand

- Design source of truth: `PLAN.md`.
- Playable Windows releases on the public repository `DillonEnge/untitled-game`, under a license that allows playing and nothing else.
- Secondary web build: https://oil.engehost.net/.
- Design posters: `docs/`. Technical posters: `docs/technical/`.
- No testimonials, customer names, benchmarks, or press. Future work must not invent them.

## Product Principles

- A match is for two players who can read the same table and finish by destroying a heart.
- Table command and soldier possession are both real ways to play, and the board must stay legible while either is in use.
- Scarce materials, carry limits, and machine time are part of the fight, not a side menu.
- Match rules that change play stay explicit in `PLAN.md` until they are confirmed.
- Graphical polish waits until the current match loop is readable.
