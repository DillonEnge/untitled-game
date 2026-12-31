#!/usr/bin/env python3
"""Cuts the launches, the explosions, the hits of a round, the heart, the forge, the dome, the whispers and the wildlife out of recordings. Run: python3 assets/sound/cut_blasts.py FOLDER. Needs numpy and ffmpeg.

FOLDER holds, unpacked and each under this name:
sidewinder.ogv  A missile leaves a launcher truck, U.S. Army, public domain:
                https://commons.wikimedia.org/wiki/File:IFPC_Inc_2-I_launch_of_an_AIM-9X_Sidewinder_Missile.ogv
sea             "Battle at sea", CC0: https://opengameart.org/content/battle-at-sea
mid             "Explosions", CC0: https://opengameart.org/content/explosions-4
far             "Explosion somewhere far", CC0: https://opengameart.org/content/explosion-somewhere-far
falls           "75 CC0 breaking / falling / hit sfx": https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx
metal           "100 CC0 metal and wood SFX": https://opengameart.org/content/100-cc0-metal-and-wood-sfx
more            "100 CC0 SFX #2": https://opengameart.org/content/100-cc0-sfx-2
works           heart.flac, a beating heart: https://bigsoundbank.com/heart-beat-s0218.html
                anvil.flac, a blacksmith at work: https://bigsoundbank.com/anvil-1-s3589.html
                transformer.flac: https://bigsoundbank.com/electric-transformer-4-s2437.html
                fan.flac, the back of a heat pump: https://bigsoundbank.com/air-water-heat-pump-back-s1233.html
                whisper.flac, a man who whispers: https://bigsoundbank.com/whisper-1-s3255.html
                birds.flac, the countryside at dawn: https://bigsoundbank.com/birds-waking-4-s1906.html
                crickets.flac, a meadow at night: https://bigsoundbank.com/campaign-at-night-4-s1880.html
                frogs.flac, by a pond: https://bigsoundbank.com/frogs-2-s0998.html
                All eight by Joseph Sardin, CC0. fireplace.wav, CC0: https://opengameart.org/content/fireplace-sound-loop
orders.mp3      Clausewitz, "On War", read by Timothy Ferguson for LibriVox, public domain:
                https://archive.org/download/on_war_vol2and3_1403_librivox/onwarvolstwoandthree_01_clausewitz_64kb.mp3
The cracks are the rifles of cut_guns.py, which has to run first.
"""
import os
import subprocess
import sys
import wave

import numpy as np

RATE = 32000
HERE = os.path.dirname(os.path.abspath(__file__))


def load(path, slow=1.0, cut="", at=0.0, long=None):
    """slow plays it lower and longer: a bigger thing breaks."""
    tune = f"aresample={RATE},asetrate={int(RATE / slow)},aresample={RATE}" + ("," + cut if cut else "")
    path = path if os.path.isabs(path) else os.path.join(sys.argv[1], path)
    made = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-ss", str(at)] + (["-t", str(long)] if long else [])
                          + ["-i", path, "-vn", "-ac", "1", "-af", tune, "-f", "f32le", "-"], capture_output=True, check=True)
    sound = np.frombuffer(made.stdout, "<f4").copy()
    return sound / np.abs(sound).max()


def ours(name, **how):
    return load(os.path.join(HERE, name + ".wav"), **how)


def start(sound):
    """From just before its first loud sample."""
    return sound[max(0, int(np.argmax(np.abs(sound) > 0.25)) - 40):]


def mix(long, *parts):
    """Each part is a sound, how loud it is, and when it comes."""
    out = np.zeros(int(long * RATE))
    for sound, loud, at in parts:
        i = int(at * RATE)
        sound = sound[:len(out) - i]
        out[i:i + len(sound)] += sound * loud
    return out


def save(name, sound, drive=1.6, fade=0.4):
    sound = np.tanh(sound / np.abs(sound).max() * drive)
    sound *= 0.92 / np.abs(sound).max()
    sound[:30] *= np.linspace(0, 1, 30)
    tail = int(len(sound) * fade)
    sound[-tail:] *= np.linspace(1, 0, tail) ** 2
    with wave.open(os.path.join(HERE, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((sound * 32767).astype("<i2").tobytes())


# The motor lights, roars and tears away. Under 70 Hz the recording is wind on the microphone.
for i, at in enumerate((9.55, 19.0, 26.55, 37.35)):
    roar = start(load("sidewinder.ogv", at=at, long=4.2, cut="highpass=f=70:p=2,highpass=f=70:p=2"))
    save(f"launch{i + 1}", mix(3.4, (roar, 1.0, 0.0), (start(load("sea/cannon_fire_1.ogg")), 0.35, 0.0)), 1.8, 0.5)
# One that comes in: the same roar the other way round, so it swells and brightens until it lands.
save("whistle", start(load("sidewinder.ogv", at=26.55, long=1.6, cut="highpass=f=250:p=2"))[:int(1.5 * RATE)][::-1].copy() * np.linspace(0.05, 1, int(1.5 * RATE)) ** 1.5, 1.4, 0.01)

# The crack of the charge, its blow, what it threw up coming down, and the echo.
FALLS = ("rock_falling_01", "breaking_01", "rock_breaking_01")
for i, (body, slow) in enumerate((("sea/cannon_fire_1.ogg", 1.25), ("sea/cannon_hit_1.ogg", 1.1), ("sea/ship_destroyed_short.ogg", 1.0))):
    crack = start(ours(f"shot{i + 1}", slow=2.6))
    dirt = load(f"falls/bfh1_{FALLS[i]}.ogg", slow=1.8, cut="lowpass=f=3500")
    rain = load("falls/bfh1_falling_04.ogg", slow=1.5 + 0.3 * i, cut="lowpass=f=2600")
    roll = start(load("mid/explosion1_0.ogg", slow=1.15 + 0.12 * i))
    echo = load("far/explosion_somewhere_far.mp3")
    save(f"boom{i + 1}", mix(3.8, (crack, 0.9, 0.0), (start(load(body, slow=slow, cut="highpass=f=38")), 0.75, 0.004), (roll, 0.85, 0.004), (dirt, 0.16, 0.35), (rain, 0.12, 0.7), (echo, 0.35, 0.12)), 2.4, 0.55)
    if i < 2:
        save(f"farboom{i + 1}", mix(3.6, (start(load(body, slow=slow * 1.2, cut="lowpass=f=420")), 1.0, 0.0), (echo, 0.9, 0.05)), 1.5, 0.6)

# A round strikes: a small sound of the thing itself. The gun is what is loud.
for name, long, drive, picks in (
    ("dirt", 0.42, 1.6, (("falls/bfh1_hit_06.ogg", 1.3, "lowpass=f=1400", "falls/bfh1_rock_falling_08.ogg"), ("falls/bfh1_hit_08.ogg", 1.5, "lowpass=f=1300", "falls/bfh1_rock_falling_04.ogg"),
                         ("more/sfx100v2_hit_02.ogg", 1.3, "lowpass=f=1500", "falls/bfh1_rock_falling_07.ogg"))),
    ("wood", 0.4, 1.7, (("more/sfx100v2_wood_hit_03.ogg", 0.9, "highpass=f=90", "falls/bfh1_wood_breaking_04.ogg"), ("metal/wood_hit_04.ogg", 1.0, "highpass=f=90", "falls/bfh1_wood_breaking_03.ogg"),
                        ("falls/bfh1_wood_hit_03.ogg", 0.9, "highpass=f=90", "falls/bfh1_wood_falling_02.ogg"))),
    ("stone", 0.45, 1.7, (("falls/bfh1_hit_01.ogg", 1.0, "highpass=f=200", "falls/bfh1_rock_falling_02.ogg"), ("falls/bfh1_hit_03.ogg", 1.0, "highpass=f=200", "falls/bfh1_rock_breaking_03.ogg"),
                          ("falls/bfh1_breaking_02.ogg", 1.0, "highpass=f=200", "falls/bfh1_rock_falling_06.ogg"))),
    ("glass", 0.55, 1.5, (("more/sfx100v2_glass_03.ogg", 1.1, "highpass=f=300", "falls/bfh1_glass_falling_02.ogg"), ("more/sfx100v2_glass_06.ogg", 1.1, "highpass=f=300", "falls/bfh1_glass_falling_03.ogg"))),
):
    for i, (body, slow, cut, after) in enumerate(picks):
        save(f"{name}{i + 1}", mix(long, (start(load(body, slow=slow, cut=cut)), 1.0, 0.001), (load(after), 0.22, 0.04)), drive, 0.5)
# Metal plinks: small pieces that ring high and die away at once.
for i, (body, at, slow) in enumerate((("falls/bfh1_metal_falling_04.ogg", 0.0, 1.0), ("works/anvil.flac", 0.0, 0.68), ("metal/metal_hit_04.ogg", 0.0, 1.35), ("falls/bfh1_metal_falling_03.ogg", 0.0, 1.5))):
    ring = start(load(body, at=at, long=1.5, slow=slow, cut="highpass=f=1600:p=2,highpass=f=1600:p=2"))[:int(0.45 * RATE)].copy()
    save(f"metal{i + 1}", ring * np.exp(-np.arange(len(ring)) / (0.09 * RATE)), 1.2, 0.3)


def loop(name, sound, long, drive=1.2, seam=0.6):
    """Its end runs over into its start, so it can go on for ever."""
    n, over = int(long * RATE), int(seam * RATE)
    sound = sound[:n + over].copy()
    way = np.linspace(0, np.pi / 2, over)
    sound[:over] = sound[:over] * np.sin(way) + sound[n:] * np.cos(way)
    sound = np.tanh(sound[:n] / np.abs(sound).max() * drive)
    with wave.open(os.path.join(HERE, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((sound / np.abs(sound).max() * 0.92 * 32767).astype("<i2").tobytes())


def lowpass(sound, edge, poles):
    bins = np.fft.rfftfreq(2 * len(sound), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(sound, 2 * len(sound)) / np.sqrt(1 + (bins / edge) ** (2 * poles)))[:len(sound)]


# One beat of a heart, both strokes. Small speakers play nothing under 150 Hz, where most of a heart is, so it is driven hard
# for overtones and the lowest part is held back. "beat" is what comes through the glass, and "bare" is the same without it.
for i, at in enumerate((0.94, 3.66, 4.51)):
    raw = load("works/heart.flac", at=at - 0.03, long=0.62, slow=0.92, cut="highpass=f=35")
    low = lowpass(raw, 160, 3)
    full = np.tanh(raw / np.abs(raw).max() * 9 + 0.35) - np.tanh(0.35)
    full = full - 0.6 * lowpass(full, 130, 2) + 0.35 * low / np.abs(low).max()
    save(f"beat{i + 1}", lowpass(full, 420, 4), 2.2, 0.35)
    save(f"bare{i + 1}", lowpass(full, 2600, 2), 2.2, 0.35)

# The hammer of the forge: a real one on its anvil, a size larger, and the weight of the ram under it.
for i, at in enumerate((0.13, 1.35, 3.63)):
    ring = start(load("works/anvil.flac", at=at - 0.02, long=0.95, slow=1.45))
    ram = start(load(f"falls/bfh1_metal_hit_0{i + 2}.ogg", slow=1.9, cut="lowpass=f=900"))
    ring *= np.exp(-np.arange(len(ring)) / RATE * 4.5)
    blow = start(load(("falls/bfh1_hit_06.ogg", "falls/bfh1_hit_08.ogg", "more/sfx100v2_hit_02.ogg")[i], slow=2.4, cut="lowpass=f=260:p=2"))
    save(f"strike{i + 1}", mix(1.3, (ring, 0.42, 0.0), (ram, 0.5, 0.0), (blow, 1.0, 0.0)), 1.8, 0.6)

# Its fire: the crackle of wood, and the same slowed to the breath of a furnace.
loop("fire", mix(6.7, (load("works/fireplace.wav", at=2, long=7, cut="highpass=f=300"), 1.0, 0.0), (load("works/fireplace.wav", at=10, long=3.4, slow=2.4, cut="highpass=f=75:p=2,highpass=f=75:p=2,lowpass=f=700"), 0.5, 0.0)), 6.0, 1.6)

# The dome is always switched on: its transformer hums and a fan cools it.
loop("dome", mix(5.7, (load("works/transformer.flac", at=1, long=6), 0.5, 0.0), (load("works/fan.flac", at=3, long=6, cut="highpass=f=60"), 0.8, 0.0)), 5.0, 1.0)

def murmur(words, long, seed):
    """Speech cut into syllables and put back in any order, so that it is still a whisper but says nothing."""
    luck = np.random.default_rng(seed)
    out = np.zeros(int(long * RATE))
    at = 0.1
    while at < long - 0.5:
        for _ in range(luck.integers(3, 11)):
            size = int(luck.uniform(0.09, 0.21) * RATE)
            # Not a gap between two words.
            for _ in range(20):
                i = luck.integers(0, len(words) - size)
                bit = words[i:i + size]
                if np.sqrt(np.mean(bit**2)) > 0.6 * np.sqrt(np.mean(words**2)):
                    break
            edge = int(0.025 * RATE)
            bit = bit * np.minimum(1, np.minimum(np.arange(size), np.arange(size)[::-1]) / edge) * luck.uniform(0.5, 1.0)
            j = int(at * RATE)
            out[j:j + size] += bit[:len(out) - j]
            at += size / RATE * luck.uniform(0.75, 1.0)
            if at > long - 0.5:
                break
        at += luck.uniform(0.12, 0.6)
    return out


# Two people in the seats whisper, too low and too far off to follow. ambience.gd plays any few seconds of it.
CLEAN = "highpass=f=250:p=2,afftdn=nr=18:nf=-50,acompressor=threshold=0.02:ratio=4:attack=4:release=90:makeup=6"
low, high = (np.concatenate([load("works/whisper.flac", slow=slow, at=at, long=long, cut=CLEAN) for at, long in ((0.2, 3.45), (7.65, 3.43), (21.08, 4.4))]) for slow in (1.1, 0.88))
words = mix(40.0, (murmur(low, 40.0, 1), 1.0, 0.0), (murmur(high, 40.0, 2), 0.55, 0.0))
words = lowpass(words, 3800, 1)
dull = lowpass(words, 2200, 1)
save("murmur", mix(40.0, (words, 1.0, 0.0), *[(dull, 0.4 * 0.78 ** n, at) for n, at in enumerate((0.031, 0.053, 0.087, 0.131, 0.187, 0.26, 0.35))]), 3.0, 0.01)


# A player speaks an order into the microphone: a few syllables in any order, so nobody hears which. It is heard from a small speaker,
# which clicks as it opens.
speech = load("orders.mp3", at=32, long=70, slow=1.1, cut="highpass=f=280:p=2,lowpass=f=3000:p=2,acompressor=threshold=0.05:ratio=5:attack=4:release=80:makeup=4")
for i in range(6):
    click = lowpass(np.random.default_rng(i).normal(0, 1, int(0.012 * RATE)), 2500, 2)
    save(f"order{i + 1}", mix(0.95, (murmur(speech, 1.4, 20 + i), 1.0, 0.0), (click / np.abs(click).max(), 0.25, 0.0)), 2.0, 0.12)


def pack(name):
    """A long loop is kept as ogg."""
    path = os.path.join(HERE, name)
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", path + ".wav", "-c:a", "libvorbis", "-q:a", "3", path + ".ogg"], check=True)
    os.remove(path + ".wav")


pack("murmur")

# The table's wildlife, by day and by night. The birds come and go, so their loop is longer.
loop("birds", load("works/birds.flac", at=20, long=52, cut="highpass=f=300,acompressor=threshold=0.05:ratio=2.5:attack=20:release=400"), 48.0, 1.2, 3.0)
pack("birds")
loop("crickets", mix(35.5, (load("works/crickets.flac", at=30, long=35.5, cut="highpass=f=300"), 0.6, 0.0), (load("works/frogs.flac", at=60, long=35.5, cut="highpass=f=300:p=2"), 0.4, 0.0)), 32.0, 1.2, 3.0)
pack("crickets")
