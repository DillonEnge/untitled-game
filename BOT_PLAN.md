# Bot plan: a match against the computer

Status: phases 1 to 4 are built, in `bot/`. Only the model as strategist is left. Where the build is simpler than this plan, "What was left out" says so. One prototype was run to choose where the bot lives. Its result is under "Where the bot runs". Numbers marked "to tune" are first guesses.

## What the player gets

- A **Play the bot** button beside Host and Join, with three levels: Easy, Normal, Hard. It starts a new match. It works offline, in the browser and on the desktop.
- The bot sits in the other seat with the same giant head, body and microphone. It plays by the same rules: it mines metal, plans buildings, orders units and steps into one soldier at a time.
- It never cheats. It gets no free metal, sees no more than a player in that seat, and gives orders no faster than its level allows. Levels change how well it plays, not the rules.

## Where the bot runs

The bot is an ordinary script on the player's machine. It reads the match and sends the same commands that `player/orders.gd` sends, but through its own `Commander`.

The prototype gave slot 1 a `Commander` with no owner and one new field, the player who runs it:

| Checked | Result |
|---|---|
| Orders for units, a bridge plan, moves and mining, sent as commands to the bot's commander | All carried out, and its microphone lit |
| The bot orders one of the player's soldiers | Refused by the checks that are there now |
| The player's view, seat and HUD | Unchanged |
| The bot wins | Was not recorded, because `winner` is the owner's number and the bot has none. Fixed in phase 1 |
| The bot as match code that calls the orders directly | Refused by the compiler (PGD0072). It would need every order split in two |

This also keeps match code small, lets the bot use dictionaries and plain GDScript, and leaves its commands in recordings. The price is that only a local match can have a bot, which is what is asked for.

**Changes to match code:**

- `Commander.bot_of`: the player who runs this commander, or 0. `at_table()` accepts that player too, and nothing else about orders changes.
- `MatchDirector.add_bot`: a command. It works only for the host, and only while the other seat is free. It shares its setup with `_join`.
- A bot that wins is recorded as player 99. The network add-on turns a negative number into 0.
- `Commander.player()`: 99 for the bot, for `possessed_by`, because 0 means "nobody" there.
- A bot body needs to walk and shoot without a keyboard. See "Stepping into a soldier".

While a match against the bot runs, Host and Join are hidden, and the menu has a button to leave it. A guest therefore never finds the seat taken.

## How it thinks

Four layers, each simpler than the one above. This is the usual split for strategy games: decide what to do, choose where, then hand out orders.

| Layer | How often | Method | Job |
|---|---|---|---|
| Strategist | every 5 s, or at an alarm | utility scores | picks one plan |
| Managers | every 1 s | rules | economy, defense, army and launcher turn the plan into jobs |
| Squads | every 0.5 s | state machine | gather, march, fight, retreat |
| Hands | by level | queue | sends the most urgent orders, at a limited rate |

### What it knows

`Knowledge` is the only part that reads enemy pieces. An enemy unit counts as seen when `Rules.clear_line()` from the bot's seat reaches it. The player's view uses that same rule, so clouds and buildings blind both alike. It remembers where a unit was last seen, and trusts that less as it ages. Everything above reads only `Knowledge`.

It also keeps a grid of strength, on the weather's 18 m cells: own and enemy health in reach of each cell. The grid answers where the front is, which crossing is weak, and where to put a launcher.

### The plan

The strategist's whole output is one small record. Managers read nothing else from it.

| Field | Values |
|---|---|
| `posture` | GROW, PRESS, SIEGE, RAID, DEFEND |
| `target` | heart, forge, still, bridge, launcher, workers |
| `crossing` | one of a few places along the river, scored by the grid |
| `workers`, `soldiers`, `humvees` | how many it wants |
| `pipe` | yes or no |
| `courage` | the odds below which squads retreat |

Each posture gets a score from 0 to 1 out of simple curves: metal in the bank, share of deposits held, strength against what was seen, dome shots left, fog, and time. The highest wins. The one in use gets a small bonus, so the bot does not waver.

### How it can win

The rules set these, and they drive the scores:

- **Raid.** The glass takes 100 hits. After it breaks, the heart loses 1 of its 25 hp a second, so it falls within 25 s whatever happens next. Only a possessed soldier shoots at a heart, and one carries 16 rounds. A squad of six has 96 rounds. Breaking the glass therefore takes several raids, or a humvee that brings more.
- **Siege.** A rocket does 8 damage, so 13 hits break the glass. The dome starts with 12 shots and gets one back every 10 s. A launcher loads 6 rockets in 16 s for 24 arms, and the bot fires them all at once. The first two salvos mostly empty the dome, so a siege needs about five salvos, 120 arms and a humvee that brings them.
- **Glass gone on either side** changes everything. If its own glass is gone, the bot goes all in. If the enemy's is gone, it defends and waits.

### Managers

- **Economy.** Opening from a list: metal first, a second worker, a bridge, then what the plan asks for. After that it fills the largest gap between what it has and wants. Workers go to the nearest safe deposit. It repairs a torn pipe, orders boxes of arms before a siege, and answers an empty tank.
- **Defense.** An alarm goes up when a seen enemy comes near the base, a bridge, a pipe or a launcher. It sends just enough strength, nearest first. Idle soldiers hold spots by the crossing.
- **Army.** Groups soldiers and gives each squad a target.
- **Launcher.** Chooses a spot within reach of the target that the grid calls safe, calls a driver, aims, and leaves when enemies come close.

### Squads

A squad waits until it is together, marches, and fights. Before and during a fight it compares both sides with the square law: strength is numbers squared times health and fire. Below `courage` it falls back to its rally spot. It fires on the enemy closest to dying, and uses trenches and buildings near the line.

### Stepping into a soldier

Ordered soldiers never shoot at hearts, so the bot must possess one, as a player does. It goes through the same modes: the flight in, the signal that fog drains, the hop out and the lockout after a death. One body at a time. The enemy sees its eyes roll back and the glow on the soldier.

For its body the bot sends a command with a goal and a target, a few times a second. The soldier walks there with the normal path finding and shoots with a player's reload and range. Its aim has an error and a delay that depend on the level.

## Levels

| | Easy | Normal | Hard |
|---|---|---|---|
| Orders a minute, at most (to tune) | 20 | 50 | 120 |
| Delay before it reacts (to tune) | 2.5 s | 1.2 s | 0.5 s |
| Aim error of its own body (to tune) | 5° | 2.5° | 1° |
| Postures | GROW, PRESS, DEFEND | all | all |
| Several squads, flanking, retreat | no | retreat | yes |
| Picks the best plan | often the second best | mostly | always |

Each match also draws a temper (bold, careful or greedy) that shifts the scores, so matches differ.

## Files

| File | What |
|---|---|
| `bot/bot.gd` | The node. The levels, the pace of orders, and the managers: defense, economy, building, siege, hunting |
| `bot/strategist.gd` | Scores the postures and holds the plan |
| `bot/knowledge.gd` | What is seen and remembered |
| `bot/army.gd` | The raid, from the table and from inside a soldier |
| `tests/bot_duel.gd` | Bot against bot, for tuning. `tools/sims.sh` runs many, and `/sims/` on the live site shows them |

## How it holds its base

Normal and Hard dig three trenches along their line, once they have 8 metal to spare, or 4 when they are on the defense. Their soldiers stand in them and do not go out to meet a raid. When an enemy soldier comes within 65 m of the base, the bot steps into its fittest guard. That one shoots as far and as fast as a player's soldier, and those beside it shoot what it hits. The line is close enough to the base that rounds refill in place. After 4 quiet seconds the bot goes back to the table. An easy bot does none of this.

With metal to spare, the bot always keeps the next unit waiting in the forge. Normal and Hard also go past their usual army size when they know of a larger enemy army.

The bot keeps one worker at the terminal of its forge, and sends the nearest one when that worker dies. With no worker left, it sends a soldier. Its last worker leaves the forge to mine when the bank is empty, and goes back for the next unit.

## How it uses the weather

Only Normal and Hard do this, with the same commands a player has. It costs them the same oil, arms and time.

- **Clearing the sky.** When clouds hide its raid from its seat, it sets its launcher to Airburst and fires one rocket over the raid. A hole lasts about 8 s, so it waits between shots. With a launcher, fog lowers the score of a raid less: 0.05 instead of 0.2.
- **Making a screen.** With its launcher deployed, 20 L of oil to spare and at least two miners, it looks for a pond more than half full whose steam the wind will carry between the launcher and the other player. A worker boils one can there and goes back to mining.

In 44 matches, bots that do this won 18 against bots that do not, lost 16 and drew 10. It makes them no stronger, only more varied.

## How the levels compare

Bot against bot, 20 matches for each pair, half of them with the seats swapped. A match that ran out of time is decided on points. These matches were played before the bot learned to guard its base from trenches and to use the weather.

| | Wins | Losses |
|---|---|---|
| Hard against Normal | 14 | 6 |
| Normal against Easy | 20 | 0 |

The goal was 15 of 20, so Hard is one short of it.

## What was left out

- **A grid of strength.** Counting the enemies it knows of near a spot answers the same questions so far.
- **A queue of orders.** The bot gives one order at a time, the most urgent first, so nothing ever waits in a queue.
- **Crossings by score and flanking.** The bridge goes to a random free place. A hard bot hunts while it raids, which is as near as it comes to two squads.
- **Easy raids too,** though the table above says it does not. Without a raid it could never win. It waits 5 minutes first.
- **Targets other than the heart.** A raid goes for a launcher it knows of first, then for the heart. A siege aims only at the heart.

`tests/sim_bot.gd` stays as it is. It plays with real keys and clicks to test the game's controls, not to play well. The behavior trees in the network add-on are only for match code, so this bot does not use them.

## Phases

Each phase ends playable, tested and live.

1. **A seat for the bot.** The match changes above, the button, and a bot that mines, builds up and holds its base. Test: it earns metal and trains units with no input, the player can win and lose, and leaving removes it.
2. **It attacks.** Knowledge, squads, the bridge, retreat, and stepping into a soldier to break the glass. Test: it beats an opponent that does nothing within 8 minutes, in 10 of 10 matches.
3. **It thinks.** The strategist with all postures, launcher sieges, humvees, pipes, and defense against each.
4. **Levels.** The three levels, tempers and tuning. Test: over 20 matches of bot against bot, Hard beats Normal and Normal beats Easy at least 15 times.
5. **Later: a model as strategist.** See below. Not part of this work.

**Bot against bot** without a screen is the main tool for tuning. The host may run both seats in tests only. It prints the winner, the length, and why each plan was chosen. A debug overlay shows the current plan, scores and squads.

**Budget.** At most 1 ms a frame on average, with line-of-sight checks spread over ticks. Measured in the browser, which is the slowest place it runs.

## Later: a local model that decides the plans

Local models were measured on 2027-01-01 for spoken orders, see [VOICE_PLAN.md](VOICE_PLAN.md). If that is built, its model server can do this job too.

Desktop players should be able to turn on a language model, or a small decision model, that runs on their own computer and makes the key decisions. It is a switch, off by default. Nothing leaves the computer.

**What phases 1 to 4 must keep true, so this stays a small addition:**

- The strategist is one function: from a summary of `Knowledge` to a plan. A model replaces that function and nothing else.
- The summary is a small dictionary of plain words and numbers, with only what the bot may see. Phase 3 already writes it to the log, so matches played now can test models later.
- Every plan is checked against its allowed values before use, wherever it came from.
- Managers, squads and hands never wait for a plan. The last one stays in force.

**How it would work.** Every 20 to 30 s, and at big events, the model gets the summary and answers a few fixed questions: which posture, which target, which crossing, how bold. Units stay with the normal layers, because a model is too slow for them. If it is off, slow, missing or answers nonsense, the utility strategist decides, so the game always plays.

**Candidates, looked at on 2026-12-30:**

| | For | Against |
|---|---|---|
| [NobodyWho](https://github.com/nobodywho-ooo/nobodywho), a Godot add-on | Windows, Linux and macOS. Runs chat models and also [decision models](https://github.com/nobodywho-ooo/nobodywho/blob/main/docs/docs-godot/decision-models.md), which score a fixed list of answers and cannot answer anything else. That fits the plan record exactly | License is EUPL-1.2. Its authors say closed and commercial games may use it. Needs Godot 4.5 or newer, untested here with 4.8. No web version. Supports one family of decision models so far, [Laya](https://huggingface.co/ggml-org/Laya-GGUF): Apache-2.0, a 449 MB download |
| [llama.cpp](https://github.com/ggml-org/llama.cpp) server as a separate program | MIT. Any chat model, with [answers held to a JSON schema](https://github.com/ggml-org/llama.cpp/tree/master/tools/server) | A second program to ship, start, watch and stop |

First choice to try: NobodyWho with a decision model. It scores choices instead of writing text, so it should be fast and cannot return a broken plan. Whether such a model understands this game is unknown, and is the first thing to measure.

**Limits.** Desktop only: the browser build has no add-on for it. Models are large, so the game would download one on request, never ship it. It shares the graphics card with the game, so frame time has to be measured. Any other model needs its own license checked.

## Decided

1. The game opens as before, alone at the table. The bot starts from its button.
2. The bot may step into soldiers, one at a time, like a player.
3. Fair sight and limited speed at every level, Hard included.
4. Three levels: Easy, Normal and Hard, with Normal chosen first.
