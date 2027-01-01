# Voice plan: speak your orders

Status: researched and measured on 2027-01-01. Nothing of it is in the game yet. Windows build only.

## What the player gets

- You are the commander. Hold the talk key and speak: "Alpha, over the middle bridge, hit that squad, then put a charge on their forge." The units carry it out.
- Your giant does what you do. While you hold the key, its finger holds down the key of the microphone on the table, the ring lights, and it leans in. Its mouth moves with how loud you speak. Let go, and the finger comes up, the ring goes dark and the order goes out. The other player sees all of it too, but hears only that you speak.
- You may name each step, or only say the idea: "I want Alpha across the south crossing." The game plans the bridge, sends a worker and then sends Alpha.
- You can point. "Dig in **here**" means the spot under your pointer when you said the word.
- The units answer on the radio in a few words. What they understood shows on the table as the usual order lines, so a mistake is seen at once. "Belay that" takes the last order back.
- Mouse and keys work all the time, beside the voice. Voice is an option, off at first. Nothing you say leaves your computer.

## The stack

| Part | Choice | License | Size |
|---|---|---|---|
| Microphone | Godot's own capture | | |
| Speech to text | [Moonshine v2 base](https://github.com/moonshine-ai/moonshine), English, on the processor | MIT | 106 MB |
| Runs it | [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 2.0.4, its ready-made server program | Apache-2.0 | 26 MB |
| Text to orders | [Qwen3.5-4B](https://huggingface.co/Qwen/Qwen3.5-4B), 4-bit, on the graphics card, later trained on this game | Apache-2.0 | 2.6 GB |
| Runs it | [llama.cpp](https://github.com/ggml-org/llama.cpp) server, Vulkan build | MIT | 29 MB |
| Checks and carries out | Our own GDScript | | |

The two servers are separate programs that listen on this computer only. The game starts them, talks to them with `WebSocketPeer` and `HTTPRequest`, and stops them. So there is no native code to write, and a crash in one of them cannot take the game down.

**The download is 2.7 GB and for desktops only.** It is never part of the game's own download. The option shows, and the download can start, only where all of this is true:

- It is the exported Windows program: `OS.has_feature("windows")`, and neither `web` nor `mobile`. The check sits in the one function that fetches, and not only in the menu, so no other path can start it.
- The player turned voice on and agreed to the size, which the menu shows first. Nothing is fetched by itself.
- The disk has room for it, with some to spare.

It can be stopped and goes on later. Each file is checked by its SHA-256 before use, as the launcher does, and the menu can delete it all again. The web build leaves the voice scripts out of the export. A test asks for the download as web and as mobile, and it must be refused.

**Looked at and not chosen**

- [NobodyWho](https://github.com/nobodywho-ooo/nobodywho) 14, one Godot add-on with speech, voice detection, tools and grammars. It is the closest rival and would save the two programs. But it hears only with Whisper, its license is EUPL-1.2, and its ready-made files hold a GPL-3.0 speaking part, which does not go with our license. We would have to build it ourselves without that.
- Nemotron streaming 0.6B, the speech model of NVIDIA. It gets fewer words wrong, but it is four times the size, ran at only twice real time, and has a license of its own with duties. It is the spare if Moonshine hears real players badly.
- Models of 2B, and one of 9B. See the numbers.

## The tools the model gets

It is one short table of what a commander can do, in the form MCP uses for tools: a name, what it is for, and which values are allowed. The game calls it directly. A real MCP server would only put a second program between two parts of the same one. Because the form is the same, a thin server can offer the table to other programs later.

| Group | Orders |
|---|---|
| Units | move to, attack, hold, plant charge at, get in, get out, cancel |
| Workers | mine, build at, run forge, boil water at |
| Humvees | haul from, supply |
| Launcher | aim at, fire one, fire all, open clouds over |
| Base | train, plan bridge, launcher, pipe or trench at, rally |

Each ends in a command that `Commander` has today, such as `send_move` or `order_burst`. So voice obeys the same rules and the same delay as a click, and cannot cheat.

**Only what is possible can be said back.** Before each request the game writes a grammar from what is on the table: these units, each with the orders it can take, and these places. The model cannot name a unit that is dead or have a humvee plant a charge. This comes from the state of the match, and needs no list of exceptions.

**What the model sees** is about fifteen lines: own units and what they do, the stores, the plans and bridges, what was ordered last, what is under the pointer, and the enemies this player can see now. The last comes through the same knowledge the bot uses, so voice gives away nothing that is hidden.

**How it answers.** One short line for each order, and not JSON:

```
- base: plan bridge at south crossing
- worker one: build at south crossing
then Alpha: move to south crossing
say: Bridge first, then Alpha crosses.
```

## Chains across units

The game can already line up orders for one unit. It cannot have one unit wait for another, which most ideas need: Alpha waits for the bridge, Bravo waits for the rockets. So "then" waits for what was asked for to be true in the world: the bridge stands, the rockets have landed, the cloud is there, the riders are in. A small list on the player's side holds the rest and sends each order when its time comes. If what it waits for can no longer happen, it stops and the unit says so. Clicking a unit in a chain takes it out of that chain.

## What was measured

36 orders: 24 that name their steps, and 12 that only give an idea. Intel Arc A770, game not running.

| | Steps right | Ideas right | Middle time |
|---|---|---|---|
| Qwen3.5-4B, long JSON, no examples | 12 of 24 | 3 of 12 | 2.2 s |
| Same, short lines and examples | 18 of 24 | 6 of 12 | 0.57 s |
| Same, and only possible orders | 17 of 24 | 7 of 12 | 0.48 s |
| Qwen3.5-9B, last setup | 18 of 24 | 5 of 12 | 0.78 s |
| MiniCPM5-2B, last setup | 12 of 24 | 5 of 12 | 0.46 s |
| Gemma 4 E2B, second setup | 16 of 24 | 2 of 12 | 0.57 s |

Times are for the orders with named steps. Ideas take about 0.2 s longer.

Speech: each order spoken by two of four synthetic voices, American and British, at up to 1.3 times speed, clean and with battle noise.

| | Words wrong, clean | Words wrong, noisy | Text ready after the last word |
|---|---|---|---|
| Moonshine v2 base | 8.0% | 10.6% | 0.07 s |
| Nemotron streaming, 160 ms | 6.3% | 7.4% | 0.15 s |

Voice to orders with the 4B model: Moonshine got 55 of 96 named orders and 23 of 48 ideas right, Nemotron 62 and 23.

**What that means**

- It is fast enough: about 0.6 s from the last word to the first order, counted from when the key is let go.
- It is not good enough yet. A little over half is right. A player needs at least nine in ten.
- A bigger model does not help. What helped was the format, the examples and the grammar. What is left are misunderstandings of this game's own words, such as "two workers and a humvee", and words heard wrong, such as "Brigade Trench" for "Dig a trench".
- So the model has to be trained on this game. That is the heart of this plan.

These numbers are kind to us. The prompt was improved while looking at the same 36 orders, and synthetic voices do not stumble or shout. Not measured: graphics memory in use, the cost to the frame time while the game runs, other graphics cards, and real players.

## Where the training data comes from

The question was whether a large model online may write it. The answer, from the terms as they stood on 2027-01-01: possible, but not worth the doubt, and not needed.

| Source | What its terms say | Use it? |
|---|---|---|
| [Claude](https://support.claude.com/en/articles/12326764-can-i-use-my-outputs-to-train-an-ai-model) | Allowed for special tools that do not compete, such as pulling facts out of text. The same page forbids outputs as training targets, and models for open text | Only with written permission |
| [OpenAI](https://openai.com/policies/services-agreement/) | Not for models that compete. The clear exception is for models that sort data and are not given to others, and ours would be | No |
| [Gemini](https://ai.google.dev/gemini-api/terms) | Not for models that compete with the service | Unclear |
| [Qwen3.5 27B and 35B](https://huggingface.co/Qwen/Qwen3.5-27B), open | Apache-2.0, with no such limit | **Yes** |

This is a reading of the terms and no legal advice.

**How it works without them:**

1. **The game writes the answer.** The bot's matches give thousands of real situations. For each, our own code picks an aim and works out the chain that reaches it, and plays it in the simulation. Chains that fail are thrown out. So no model decides what is right.
2. **An open model only says it in other words.** It gets the finished chain and writes how a player might say it: every step, only the idea, short and rough, changing their mind.
3. **Lines that lost something are thrown out.** The same model turns each line back into orders without seeing the chain, and only those that agree stay.
4. **Mishearings are added** by speaking a part of the lines and writing down what Moonshine hears.

The 4B model wrote ten lines for each of three chains as a trial, in 4 to 8 seconds each. Most were usable, such as "Bridge it at the south crossing first, Alpha moves up after". But many sounded alike, and some lost an order. So the wording needs the larger model and step 3. The 27B one does not fit whole into 16 GB of graphics memory, so it would run slowly here overnight, or for some hours on a rented card. A rented card sees only made-up orders. Nothing a player says is ever collected.

Claude wrote the 36 orders and the examples of the first trial. They stay out of the training data.

## Steps

Each ends with something that can be tried, and the first two decide whether the rest is worth it.

1. **Test set.** Move the test scripts to `tools/voice/`. Have people write 300 orders in many wordings, a third of them ideas, with the chains that count as right. Put 100 aside that nobody looks at while tuning. Speak them with good synthetic voices, and have a few people read 50 aloud into ordinary headsets as the final check.
2. **Training.** See "Where the training data comes from". Train a small add-on (LoRA) for the 4B model, and for a 2B one, which would halve the memory. Add the mishearings of Moonshine to the training text. **Go on only at 90% of named orders and 80% of ideas on the orders put aside.** Otherwise voice stays at named orders, or waits for better models.
3. **Orders from text.** A line to type into, in the game: text, grammar, model, orders, chains across units, answer on the radio. Tests use a made-up model, so CI needs no download.
4. **Voice.** Hold to talk. The talk key is the one left of 1 (`KEY_QUOTELEFT`), since every letter is taken, and a thumb button of the mouse does the same. Today an order lights the microphone for 0.9 seconds (`head.speak_left`). Holding the key keeps it lit, through one new command that says when a player starts and stops talking. `BodyView` has the finger, the key and the ring already, and `HeadView` the mouth. Words for "here" and "that" get the pointer of their moment. Radio answers come as text, with a short crackle.
5. **Shipping.** Download and check the models from the menu, start and stop the servers, fall back to the processor, check every guard of the download, show when voice is not ready. Measure the frame time and memory beside a running match on at least two graphics cards. Notices for all licenses.
6. **Later.** Let the same model choose the bot's plan, see [BOT_PLAN.md](BOT_PLAN.md), and give the units spoken voices.

## Risks

- **Graphics memory.** A 2.6 GB model on a card with 6 GB or less competes with the game. Then it runs on the processor, which is slower and not measured.
- **Frame time.** The model works in bursts of about half a second. If the picture stutters, it gets fewer layers on the card.
- **Wrong orders in a fight.** The lines on the table and "belay that" make them cheap. Orders that cannot be taken back, such as firing all rockets, wait for a moment longer when the words were unclear.
- **Loudspeakers.** The game's own sound gets into the microphone while the key is held. The game turns itself down for that time.
- **English only.** Moonshine's other languages come under another license.

## Decided on 2027-01-01

1. Hold a key to talk, and the giant on screen does the same with its microphone. No open microphone for now.
2. Training data: the game writes the chains and an open model words them, as above.
3. A download of 2.7 GB is fine, on desktops only and guarded as above.
