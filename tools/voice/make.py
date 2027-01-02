#!/usr/bin/env python3
"""Makes training data for spoken orders. The rules here write the right answer for a real table situation, so no model decides what
is right. An open model (Qwen3.5-35B, Apache-2.0) only says it the way a player would, and then checks that nothing got lost.

  make.py SITUATIONS.jsonl OUT.jsonl COUNT [PORT] [SEED]
"""
import json, random, re, sys, urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

CROSS = ["near crossing", "middle crossing", "far crossing"]
SAY = {"soldier": ["On our way.", "Moving.", "Copy, moving out.", "Yes, commander."], "worker": ["On it.", "Getting to work."], "humvee": ["Rolling.", "Engine on."], "launcher": ["Launcher copies.", "Launcher on it."], "base": ["Forge is on it.", "Coming up."]}


class Table:
    def __init__(self, row, rng):
        self.row, self.r = row, rng
        kinds = row["who"]
        named = lambda kind: [n for n, k in kinds.items() if k == kind and not n.startswith(("all ", "any ")) and n != "selected"]
        self.squads, self.hands, self.rides = named("soldier"), named("worker"), named("humvee")
        self.launcher = "launcher" in kinds
        self.metal = [p for p in row["places"] if p.endswith("metal")]
        self.ours = [p for p in self.metal if p.startswith("our")]
        self.ponds = [p for p in row["places"] if p.endswith("pond") and p.startswith("our")]
        self.people = [f for f, k in row["foes"].items() if k == "person"]
        self.hard = [f for f, k in row["foes"].items() if k == "thing"]
        self.at = dict(zip(row["foes"], row["near"]))

    def squad(self, other=None):
        """(who, how it is named). Without a name it is what is selected or was ordered last."""
        options = [s for s in self.squads if s != other]
        if not options:
            return None
        if other is None and self.r.random() < 0.15:
            if self.row["selected"]:
                return "selected", "them (the selected units, named with no name: 'them', 'you lot', 'these guys', or not at all)"
            if self.row["last"] in options:
                return self.row["last"], "them (who was ordered last, named with no name: 'them', 'they', or not at all)"
        if other is None and self.r.random() < 0.1:
            return "all soldiers", "everybody, all soldiers"
        one = self.r.choice(options)
        return one, one

    def hand(self):
        if not self.hands:
            return None
        if self.r.random() < 0.5:
            return "any worker", "a worker, no matter which, or nobody named at all"
        one = self.r.choice(self.hands)
        return one, one

    def ride(self):
        if not self.rides:
            return None
        if self.r.random() < 0.4:
            return "any humvee", "a humvee, no matter which"
        one = self.r.choice(self.rides)
        return one, one

    def place(self, among=None):
        if among is None:
            among = self.row["places"]
            if self.r.random() < 0.25:
                among = ["here"]
        one = self.r.choice(among)
        return one, "the spot I point at ('here', 'there', 'right there')" if one == "here" else one


# Each aim gives the order lines, what the commander means in plain words, and whether they say the steps or only the idea.
def aims(t):
    r = t.r
    out = []
    add = lambda kind, lines, gist, mode="steps": out.append((kind, lines, gist, mode))
    squad, hand, ride = t.squad(), t.hand(), t.ride()
    place, where = t.place()
    cross = r.choice(CROSS)
    if squad:
        s, name = squad
        add("soldier", [f"- {s}: move to {place}"], f"{name} should go to {where}" + (", and not over the river" if place in CROSS else ""))
        add("soldier", [f"- {s}: move to {place}", f"then {s}: hold"], f"{name} should go to {where} and then stay there")
        add("soldier", [f"- {s}: hold"], f"{name} should stop and hold where they are")
        add("soldier", [f"- {s}: cancel"], f"{name} should forget the last order, it is cancelled", "steps")
        add("soldier", [f"- {s}: move to our base"], f"{name} should fall back, come home", "idea")
        add("soldier", [f"- {s}: cross at {cross}"], f"{name} should go over the river to the other bank, by the {cross}")
        add("soldier", [f"- {s}: cross at {cross}"], f"the commander wants {name} on the other side of the river, by the {cross}, soon. They do not say how", "idea")
        add("soldier", [f"- {s}: move to {cross}", f"then {s}: hold"], f"nobody of the enemy may get over the {cross}, and {name} has to see to that", "idea")
        dig, digname = t.place([p for p in t.row["places"] if not p.startswith("their")])
        add("soldier", [f"- any worker: build trench at {dig}", f"- {s}: move to {dig}", f"then {s}: hold"], f"{name} should dig in at {digname}, in a trench", "idea")
        if s == "all soldiers" or s == "selected":
            add("soldier", [f"- {s}: form squad"], f"{name} should form one squad")
        for foe in r.sample(t.people, min(2, len(t.people))):
            spot = t.at[foe]
            # Of several they have to say which.
            them = foe if sum(n.startswith(" ".join(foe.split()[:2])) for n in t.at) < 2 else f"{foe}, the one at {spot}. The commander tells it by its place"
            add("soldier", [f"- {s}: attack {foe}"], f"{name} should attack {them}")
            other = t.squad(s)
            if other and s not in ("all soldiers", "selected"):
                add("soldier", [f"- {s}: attack {foe}", f"- {other[0]}: attack {foe}"], f"{name} and {other[1]} should both go for {them}, from two sides", "idea")
                add("soldier", [f"- {s}: attack {foe}", f"then {other[0]}: move to {place}"], f"{name} attacks {them}, and only when that is done {other[1]} goes to {where}")
            if t.ponds:
                # Without a name it is the one nearest to the commander.
                pond = "our near pond"
                add("soldier", [f"- any worker: boil {pond}", f"then {s}: attack {foe}"], f"the commander wants clouds or smoke first, to hide them, and then {name} goes for {them}", "idea")
            if r.random() < 0.5 and spot not in ("the open",):
                add("soldier", [f"- {s}: get in any humvee", f"then {s}: move to {spot}", f"then {s}: get out", f"then {s}: attack {foe}"], f"{name} should drive to {spot} on wheels and clear out {them} there", "idea")
            add("soldier", [f"- {s}: attack {foe}"], f"{them} is a danger or an easy kill, and {name} should deal with it", "idea")
            add("soldier", [f"- all soldiers: attack {foe}"], f"alarm, {them} is close, and everybody has to go at it", "idea")
        hard = r.choice(t.hard)
        add("soldier", [f"- {s}: blow up {hard}"], f"{name} should blow up {hard} with a charge")
        add("soldier", [f"- {s}: cross at {cross}", f"then {s}: blow up {hard}"], f"{name} goes over the {cross} and then plants a charge on {hard}")
        if t.launcher:
            aim = r.choice(t.hard)
            add("launcher", [f"- launcher: aim at {aim}", "then launcher: fire all", f"then {s}: blow up {aim}"], f"rockets on {aim} first to soften it up, and when they have landed {name} finishes it with a charge", "idea")
            add("launcher", [f"- launcher: clear sky over {place}", f"then {s}: move to {place}"], f"open the clouds over {where} with the launcher, and then {name} goes there")
        if ride:
            h, hname = ride
            add("soldier", [f"- {s}: get in {h}"], f"{name} should get into {hname}")
            add("soldier", [f"- {s}: get in {h}", f"then {s}: move to {place}", f"then {s}: get out"], f"{name} gets into {hname}, drives to {where} and gets out there")
            add("soldier", [f"- {s}: get in {h}", f"then {s}: move to {place}", f"then {s}: get out", f"then {s}: hold"], f"{name} takes {hname} to {where}, gets out and holds there")
        other = t.squad(s)
        if other and s not in ("all soldiers", "selected"):
            p2, w2 = t.place([p for p in t.row["places"] if p not in ("here", place)])
            add("soldier", [f"- {s}: move to {place}", f"- {other[0]}: move to {p2}"], f"{name} goes to {where} and {other[1]} to {w2}, at the same time")
            add("soldier", [f"- {s}: move to {place}", f"then {other[0]}: move to {p2}"], f"{name} goes to {where}, and {other[1]} waits for that and then goes to {w2}")
    if hand:
        w, wname = hand
        metal = r.choice(t.ours or t.metal or ["our near metal"])
        kind = r.choice(["bridge", "trench", "launcher", "pipe"])
        spot, spot_name = t.place(CROSS) if kind in ("bridge", "pipe") else t.place([p for p in t.row["places"] if not p.startswith("their")])
        if t.metal:
            add("worker", [f"- {w}: mine {metal}"], f"{wname} should mine {metal}")
            add("worker", ["- all workers: mine " + metal], f"every worker should go and dig {metal}")
            add("worker", [f"- {w}: build {kind} at {spot}", f"then {w}: mine {metal}"] if w != "any worker" else [f"- any worker: build {kind} at {spot}"], f"{wname} builds a {kind} at {spot_name}" + (f" and then mines {metal}" if w != "any worker" else ""))
            mine = t.ours[0] if t.ours else t.metal[0]
            lines = [f"- any worker: mine {mine}"] + ([f"- any humvee: haul from {mine}"] if t.rides else [])
            add("worker", lines, "we are short on metal, somebody has to sort that out. The commander names nobody and no place", "idea")
        add("worker", [f"- {w}: build {kind} at {spot}"], f"{wname} should build a {kind} at {spot_name}")
        add("worker", [f"- any worker: build {kind} at {spot}"], f"the commander wants a {kind} at {spot_name} and names nobody", "idea")
        add("worker", [f"- {w}: run forge"], f"{wname} should work at the forge")
        add("worker", ["- any worker: run forge"], "the forge stands still and nobody works it, fix that", "idea")
        if t.ponds:
            pond = r.choice(t.ponds)
            add("worker", [f"- {w}: boil {pond}"], f"{wname} should boil {pond}")
            add("worker", [f"- any worker: boil {pond}"], f"the commander wants clouds, smoke or cover over the table and says it in such words, near {pond} or with no place" if pond == "our near pond" else f"the commander wants clouds or cover from {pond}", "idea")
    if ride:
        h, hname = ride
        if t.metal:
            metal = r.choice(t.metal)
            add("humvee", [f"- {h}: haul from {metal}"], f"{hname} should fetch metal from {metal}")
        add("humvee", [f"- {h}: move to {place}"], f"{hname} should drive to {where}")
        add("humvee", [f"- {h}: get out"], f"everybody should get out of {hname}")
        if t.launcher:
            add("humvee", [f"- {h}: supply launcher"], f"{hname} should bring arms to the launcher")
            add("humvee", ["- any humvee: supply launcher"], "the launcher runs out of rockets and has to be kept fed. The commander names no vehicle", "idea")
    if t.launcher:
        aim = r.choice(list(t.row["foes"]))
        sky = r.choice([place] + CROSS)
        skyname = where if sky == place else sky
        add("launcher", [f"- launcher: aim at {aim}"], f"the launcher should aim at {aim}, and not fire yet")
        add("launcher", [f"- launcher: aim at {aim}", "then launcher: fire one"], f"one rocket on {aim}")
        add("launcher", [f"- launcher: aim at {aim}", "then launcher: fire all"], f"the launcher should aim at {aim} and fire everything")
        add("launcher", [f"- launcher: aim at {aim}", "then launcher: fire all"], f"{aim} should be flattened, wiped out from far away, with rockets. The commander may not name the launcher", "idea")
        add("launcher", ["- launcher: fire one"], "fire one rocket, the target is set already")
        add("launcher", ["- launcher: fire all"], "fire all rockets, the target is set already")
        add("launcher", [f"- launcher: clear sky over {sky}"], f"the launcher should open the clouds over {skyname}")
        add("launcher", [f"- launcher: clear sky over {sky}"], f"the commander cannot see what happens at {skyname}, because clouds or fog are in the way", "idea")
        add("launcher", [f"- launcher: move to {place}"], f"the launcher should drive to {where}")
    n, kind = r.randint(1, 5), r.choice(["soldier", "worker", "humvee", "arms"])
    n2, kind2 = r.randint(1, 3), r.choice([k for k in ["soldier", "worker", "humvee"] if k != kind])
    count = lambda n, kind: f"{n} {'box of arms' if kind == 'arms' and n == 1 else 'boxes of arms' if kind == 'arms' else kind + ('s' if n > 1 else '')}"
    add("base", [f"- base: train {n} {kind}"], f"the forge should make {count(n, kind)}")
    add("base", [f"- base: train {n} {kind}", f"- base: train {n2} {kind2}"], f"the forge should make {count(n, kind)}, and {count(n2, kind2)} after that")
    add("base", [f"- base: rally at {place}"], f"new soldiers should gather at {where} from now on")
    add("none", [], r.choice(["the commander only thinks aloud, and orders nothing", "the commander praises the troops, and orders nothing", "the commander curses about how it goes, and orders nothing", "the commander talks to somebody in the room about something else, and orders nothing", "the commander asks for a moment to think, and orders nothing", "the commander talks about an everyday thing at home, and orders nothing", "the commander answers the phone or a friend, and orders nothing", "the commander says what they think of the enemy, and orders nothing"]))
    return out


PROMPT = """In a war game played on a big table, a commander talks to their troops over a microphone. They are a normal person who plays a game, not an actor. Write what they say.

What they mean: {gist}.
{mode}

Write {n} versions, one on each line, with no numbers and no quotes. Each has to sound like somebody else: one short and rough, one in a full sentence, one relaxed, one hectic, one that is a bit unsure or changes their mind half way and ends at the meaning above. Name units and places so that one can tell which is meant, by the name above or in other words for it. If no place is mentioned above, name none. Say nothing that is not meant, no other units, no other places, and leave nothing out.{words}"""
# What a player might call these instead.
WORDS = {"far crossing": "the crossing at the far end, across from me", "near crossing": "the crossing at my end, close to me", "middle crossing": "the center crossing", "near metal": "the metal close to me", "far metal": "the metal at the far end", "river metal": "the metal by the river", "our base": "home, back here", "their base": "their place", "pond": "the water", "enemy heart": "their heart", "enemy forge": "their factory", "enemy still": "their refinery", "launcher": "the rockets, the MLRS, the artillery", "humvee": "the truck, the jeep, the car", "enemy squad": "those guys", "trench": "a ditch, some cover"}
MODES = {"steps": "They say each step.", "idea": "They say only what they want to come true, not how. They do not list the steps."}
CHECK = """A commander in a war game said: "{said}"
What do they mean?
{choices}
Answer with one letter."""


def ask(port, prompt, many, temperature, grammar=None):
    body = {"messages": [{"role": "user", "content": prompt}], "max_tokens": many, "temperature": temperature, "top_p": 0.95, "chat_template_kwargs": {"enable_thinking": False}}
    if grammar:
        body["grammar"] = grammar
    request = urllib.request.Request(f"http://127.0.0.1:{port}/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(request, timeout=300))["choices"][0]["message"]["content"]


def heard(text, r):
    """As the recognizer writes it: now and then without commas, or in small letters."""
    if r.random() < 0.3:
        text = re.sub(r"[^\w' ]", "", text).lower()
    return text


NUMBERS = "one two three four five six seven eight nine ten eleven twelve".split()
# What has to be heard for a part of an order. The model that words the orders lets go of too much, and its check of the meaning too.
NEEDS = [
    # Or any talk of a crossing sounds as if the sky over it should be cleared.
    (r"clear sky", r"cloud|fog|sky|mist|haze|overcast|smoke|murk|\bsee\b|\bsight|view|visib|blind|look"),
    # Or it sounds as if the one that stands there should drive.
    (r"build launcher", r"build|construct|set (it |one |a \w+ )?up|put (it |one |a \w+ )?up|need|want|make|raise|assembl|erect|new|another"),
    (r"^- base: rally|^then base: rally", r"rally|new|fresh|recruit|gather|meet|assembl|muster|form up|reinforce"),
    (r"all soldiers", r"all|every|whole|men|soldiers|troops|boys|both|entire|lads|guys"),
    (r"all workers", r"all|every|whole|workers|crew|both|entire"),
    (r"\bat here|to here|at selected", r"here|there|this|that|spot|point|where"),
    (r"their (near|far|base|back)", r"\btheir|enem|them|hostile|opposi|other side|across"),
    (r"our (near|far|back) (river )?metal|our (near|far|back) pond", r"\bour|\bmy|\bus\b|\bme\b|home|this side|here|near|close|back|far|rear"),
    (r"(their|our) (near |far )river metal", r"river|water"),
    (r"far (river )?metal|far pond", r"far|end|across|other|distan|deep|away|back"),
    (r"(near|close) (river )?metal|near pond", r"near|close|here|by (me|us)|next to|my|front|nearby"),
    (r"back pond", r"back|behind|rear|home"),
    (r"(at|to|over) near crossing", r"near|close|my|our|this"),
    (r"(at|to|over) far crossing", r"far|other|across|distan|away"),
    (r"(at|to|over) middle crossing", r"middle|cent|mid"),
    (r"blow up", r"blow|charge|explo|destroy|boom|bomb|blast|demol|plant|level|flatten|wreck|finish|take out|wipe|rubble|down|burn|pieces"),
    (r"get in", r"in|aboard|on|mount|load|ride|wheels|truck|jeep|car|humvee|drive"),
    (r": hold", r"hold|stay|stop|halt|put|wait|stand|guard|keep|still|stick|freeze|defend|lock|remain|dig|watch|stand|don't|nobody|no one|secure"),
]


def sort(aim):
    """What kind of order it is: what is done, in which order, and to what kind of thing."""
    out = [aim[3]]
    for line in aim[1]:
        what = re.sub(r"\d+ ", "", line.split(": ")[1])
        words = what.split()
        out.append(line[0] + (" ".join(words[:words.index("enemy") + 2]) if "enemy" in words else "move to crossing" if re.match("move to .*crossing", what) else what if words[0] in ("train", "fire", "aim") else " ".join(words[:2])))
    return " ".join(out)


def told(low, foe, seen):
    """Whether the words tell which enemy is meant: there is only one, or its name or place is in them."""
    kind = re.match(r"enemy (squad|worker|humvee)", foe)
    if not kind:
        return True
    same = {n: at for n, at in seen.items() if n.startswith(kind[0])}
    if len(same) < 2:
        return True
    number = foe.split()[-1]
    if number in NUMBERS and re.search(rf"{kind[1]} ({number}|{NUMBERS.index(number) + 1})\b", low):
        return True
    at = same.get(foe, "")
    words = [w for w in ("pond", "river", "metal", "base", "near", "middle", "far", "open") if w in at]
    other = {"pond": "pond|water", "base": "base|home", "middle": "middle|cent", "near": "near|close|my|our", "far": "far|their|other", "open": "open|field"}
    return bool(words) and list(same.values()).count(at) == 1 and any(re.search(other.get(w, w), low) for w in words if w not in ("near", "far") or len(words) == 1 or "crossing" in at)


def keeps(said, lines, mode, scene=""):
    """Whether the units and places of an order are in the words."""
    low = said.lower()
    seen = dict(re.findall(r"(enemy [a-z ]+?)(?: of \d+)? at ([a-z ]+)", (re.search(r"^Seen: (.*)", scene, re.M) or ["", ""])[1]))
    over = re.search(r"\bcross(es|ed|ing the river|ing over)?\b(?! ?ing)|\bover (the|to|at|by|there|that)\b|across the|other (side|bank)|far bank|get over|go over", re.sub(r"cross(ing)? (at|on) the (far|other) (end|side)|the (near|middle|center|far) cross\b", "", low))
    for line in lines:
        who = re.sub(r"^(- |then )", "", line).split(":")[0]
        if who[0].isupper() and who.lower() not in low:
            return False
        named = re.match(r"(soldier|worker) (\w+)$", who)
        if named and named[2] in NUMBERS and not re.search(rf"\b({named[2]}|{NUMBERS.index(named[2]) + 1})\b", low):
            return False
        if "cross at" in line and not over or re.search(r"move to \w+ crossing", line) and mode == "steps" and over:
            return False
        foe = re.search(r"enemy (squad|worker|humvee)( \w+)?$", line)
        if foe and not told(low, foe[0], seen):
            return False
        if any(re.search(part, line) and not re.search(heard, low) for part, heard in (NEEDS if mode == "steps" else NEEDS[:3])):
            return False
    # A name that is in none of the orders.
    return all(name.lower() not in low or any(name in line for line in lines) for name in ("Alpha", "Bravo", "Charlie", "Delta", "Echo"))


assert keeps("Alpha to the far crossing", ["- Alpha: move to far crossing"], "steps")
assert not keeps("everyone to the base", ["- base: rally at their base"], "steps")


def main():
    rows = [json.loads(line) for line in open(sys.argv[1])]
    count, port, r = int(sys.argv[3]), int(sys.argv[4]) if len(sys.argv) > 4 else 8180, random.Random(int(sys.argv[5]) if len(sys.argv) > 5 else 1)
    jobs = []
    used = Counter()
    while len(jobs) < count:
        # Every kind of order as often as every other, however rare it is in the situations: of those a few of them offer, the least used.
        pool = [(row, aim) for row in r.sample(rows, 12) for aim in aims(Table(row, random.Random(r.random())))]
        r.shuffle(pool)
        row, aim = min(pool, key=lambda one: used[sort(one[1])])
        used[sort(aim)] += 1
        jobs.append((row, aim, r.random()))
    out = open(sys.argv[2], "a")

    def work(job):
        row, (kind, lines, gist, mode), seed = job
        mine = random.Random(seed)
        near = [o for i in range(3) for o in aims(Table(row, random.Random(seed + i))) if o[0] == kind or kind == "none"]
        words = [f"{k}: {v}" for k, v in WORDS.items() if k in gist]
        words = "\nOther words for these, to use in some versions:\n" + "\n".join(words) if words else ""
        answer = "\n".join(lines + ["say: " + (mine.choice(SAY[kind]) if kind != "none" else "Standing by, commander.")])
        kept = 0
        said = [re.sub(r"^[-\d.)\s\"*]+|[\"*]+$", "", line).strip() for line in ask(port, PROMPT.format(gist=gist, mode=MODES[mode] if lines else "", n=6, words=words), 300, 1.0).split("\n")]
        for one in dict.fromkeys(s for s in said if 2 < len(s) < 260):
            # It has to find the meaning again among others that come close, such as the same unit at another place.
            others = [g for k, l, g, _ in near if l != lines]
            choices = mine.sample(others, min(4, len(others))) + [gist]
            mine.shuffle(choices)
            listed = "\n".join(f"{'ABCDE'[i]}: {c}" for i, c in enumerate(choices))
            if (not lines or keeps(one, lines, mode, row["text"])) and ask(port, CHECK.format(said=one, choices=listed), 2, 0.0, "root ::= [A-E]") == "ABCDE"[choices.index(gist)]:
                out.write(json.dumps({"scene": row["text"], "said": heard(one, mine), "answer": answer, "mode": mode if lines else "none", "gist": gist}) + "\n")
                kept += 1
        out.flush()
        return kept, len(said)

    with ThreadPoolExecutor(8) as pool:
        done = list(pool.map(work, jobs))
    print("kept", sum(a for a, _ in done), "of", sum(b for _, b in done))


if __name__ == "__main__":
    main()
