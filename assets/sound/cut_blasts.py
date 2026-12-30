#!/usr/bin/env python3
"""Cuts the launches, the explosions and the hits of a round out of recordings. Run: python3 assets/sound/cut_blasts.py FOLDER. Needs numpy and ffmpeg.

FOLDER holds, unpacked and each under this name:
sidewinder.ogv  A missile leaves a launcher truck, U.S. Army, public domain:
                https://commons.wikimedia.org/wiki/File:IFPC_Inc_2-I_launch_of_an_AIM-9X_Sidewinder_Missile.ogv
sea             "Battle at sea", CC0: https://opengameart.org/content/battle-at-sea
mid             "Explosions", CC0: https://opengameart.org/content/explosions-4
far             "Explosion somewhere far", CC0: https://opengameart.org/content/explosion-somewhere-far
falls           "75 CC0 breaking / falling / hit sfx": https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx
metal           "100 CC0 metal and wood SFX": https://opengameart.org/content/100-cc0-metal-and-wood-sfx
more            "100 CC0 SFX #2": https://opengameart.org/content/100-cc0-sfx-2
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

# A round strikes: always a hard slap, and then what the thing itself does.
SLAP = "highpass=f=700"
for name, long, drive, picks in (
    ("dirt", 0.42, 1.6, (("falls/bfh1_hit_06.ogg", 1.3, "lowpass=f=1400", "falls/bfh1_rock_falling_08.ogg"), ("falls/bfh1_hit_08.ogg", 1.5, "lowpass=f=1300", "falls/bfh1_rock_falling_04.ogg"),
                         ("more/sfx100v2_hit_02.ogg", 1.3, "lowpass=f=1500", "falls/bfh1_rock_falling_07.ogg"))),
    ("metal", 0.5, 1.8, (("falls/bfh1_metal_hit_02.ogg", 1.0, "highpass=f=150", "metal/metal_sheet_02.ogg"), ("falls/bfh1_metal_hit_04.ogg", 0.9, "highpass=f=150", "metal/metal_sheet_01.ogg"),
                         ("more/sfx100v2_metal_hit_01.ogg", 0.85, "highpass=f=150", "metal/metal_hit_01.ogg"), ("falls/bfh1_metal_hit_03.ogg", 1.0, "highpass=f=150", "metal/metal_sheet_06.ogg"))),
    ("clank", 0.5, 1.6, (("metal/metal_sheet_04.ogg", 1.15, "highpass=f=300", "metal/metal_hit_04.ogg"), ("metal/metal_hit_01.ogg", 1.1, "highpass=f=300", "metal/metal_hit_05.ogg"))),
    ("wood", 0.4, 1.7, (("more/sfx100v2_wood_hit_03.ogg", 0.9, "highpass=f=90", "falls/bfh1_wood_breaking_04.ogg"), ("metal/wood_hit_04.ogg", 1.0, "highpass=f=90", "falls/bfh1_wood_breaking_03.ogg"),
                        ("falls/bfh1_wood_hit_03.ogg", 0.9, "highpass=f=90", "falls/bfh1_wood_falling_02.ogg"))),
    ("stone", 0.45, 1.7, (("falls/bfh1_hit_01.ogg", 1.0, "highpass=f=200", "falls/bfh1_rock_falling_02.ogg"), ("falls/bfh1_hit_03.ogg", 1.0, "highpass=f=200", "falls/bfh1_rock_breaking_03.ogg"),
                          ("falls/bfh1_breaking_02.ogg", 1.0, "highpass=f=200", "falls/bfh1_rock_falling_06.ogg"))),
    ("glass", 0.55, 1.5, (("more/sfx100v2_glass_03.ogg", 1.1, "highpass=f=300", "falls/bfh1_glass_falling_02.ogg"), ("more/sfx100v2_glass_06.ogg", 1.1, "highpass=f=300", "falls/bfh1_glass_falling_03.ogg"))),
):
    for i, (body, slow, cut, after) in enumerate(picks):
        slap = start(ours(f"shot{i % 4 + 1}", cut=SLAP))[:int(0.03 * RATE)].copy()
        slap *= np.linspace(1, 0, len(slap)) ** 2
        save(f"{name}{i + 1}", mix(long, (start(load(body, slow=slow, cut=cut)), 1.0, 0.001), (slap, 0.45, 0.0), (load(after), 0.22, 0.04)), drive, 0.5)
