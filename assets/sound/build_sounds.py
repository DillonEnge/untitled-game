#!/usr/bin/env python3
"""Makes the sounds in this folder from noise and sine waves, all but the gunshots, which cut_guns.py takes from recordings. Needs numpy, and ffmpeg for the music. Run: python3 assets/sound/build_sounds.py"""
import os
import subprocess
import wave

import numpy as np

RATE = 22050
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(7)


def span(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(t, smooth=1):
    raw = rng.uniform(-1, 1, len(t) + smooth)
    return np.convolve(raw, np.ones(smooth) / smooth, "same")[: len(t)] * smooth**0.5


def tone(t, start, end):
    """A sine that slides from one pitch to another."""
    pitch = start * (end / start) ** (t / t[-1])
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE)


def fade(t, speed):
    return np.exp(-t * speed)


def notes(pitches, each, speed):
    t = span(each)
    return np.concatenate([(tone(t, a, b) + 0.4 * tone(t, a * 2, b * 2)) * fade(t, speed) for a, b in pitches])


def save(name, sound, peak=0.85):
    sound = sound / np.max(np.abs(sound)) * peak
    # A short ramp at each end, so nothing clicks. The engine and the rain loop, so they keep their ends.
    if name not in ("engine", "rain"):
        ramp = np.linspace(0, 1, 40)
        sound[:40] *= ramp
        sound[-40:] *= ramp[::-1]
    with wave.open(os.path.join(HERE, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((sound * 32767).astype("<i2").tobytes())


# Moves the dice on past a sound that is gone, so the others stay as they are.
noise(span(0.28))
t = span(0.09)
save("hit", tone(t, 1500, 900) * fade(t, 45) + 0.3 * noise(t) * fade(t, 80))
t = span(0.6)
save("clank", sum(np.sin(2 * np.pi * f * t) * fade(t, d) for f, d in ((1130, 7), (1870, 9), (2790, 12), (4210, 16))) + noise(t) * fade(t, 90))
t = span(0.16)
save("dirt", noise(t, 6) * fade(t, 30), 0.5)
t = span(0.5)
save("launch", noise(t, 5) * np.minimum(1, t * 25) * fade(t, 3.5) + 0.4 * tone(t, 160, 520) * fade(t, 5))
t = span(1.5)
save("whistle", tone(t, 1900, 620) * np.linspace(0.15, 1, len(t)), 0.6)
t = span(1.6)
save("boom", noise(t, 24) * fade(t, 3.4) + 0.9 * tone(t, 95, 26) * fade(t, 3.5) + 0.5 * noise(t) * fade(t, 22), 0.95)
t = span(0.45)
save("death", (tone(t, 330, 95) + 0.4 * noise(t, 4)) * fade(t, 6))
t = span(0.3)
save("hurt", (tone(t, 150, 70) + 0.6 * noise(t, 8)) * fade(t, 11))
save("ping", notes([(880, 880), (1320, 1320)], 0.16, 12), 0.6)
save("nod", notes([(300, 380), (300, 380)], 0.2, 9), 0.7)
save("shake", notes([(260, 190), (240, 160)], 0.26, 7), 0.7)
save("laugh", notes([(250, 200), (270, 210), (250, 195), (235, 180), (215, 150)], 0.19, 11), 0.8)
# Whole numbers of each wave fit in one second, so the loop has no seam.
t = span(1.0)
save("engine", sum(np.sin(2 * np.pi * 42 * n * t + n) / n for n in range(1, 9)) * (1 + 0.35 * np.sin(2 * np.pi * 14 * t)), 0.6)
# A crack that tears, then a long roll. Squashed, so all of it is loud.
t = span(5.0)
roll = 0.55 + 0.45 * np.interp(t, np.linspace(0, 5, 16), rng.uniform(-1, 1, 16))
crack = noise(t) * fade(t, 9) * (0.4 + 0.6 * (np.interp(t, np.linspace(0, 5, 400), rng.uniform(0, 1, 400)) > 0.45))
thunder = 1.6 * crack + (noise(t, 30) + 0.7 * noise(t, 90)) * roll * fade(t, 0.75) * np.minimum(1, t * 30) + 0.8 * tone(t, 70, 24) * fade(t, 1.6)
save("thunder", np.tanh(2.2 * thunder) * np.minimum(1, (5.0 - t) * 1.5), 0.98)
# A steady hiss with patter in it. Its last half second fades into its first, so the loop has no seam.
t = span(4.5)
patter = np.convolve((rng.uniform(0, 1, len(t)) > 0.985) * rng.uniform(0.3, 1, len(t)), np.exp(-np.arange(60) / 9) * np.sin(np.arange(60) * 1.1), "same")
rain = 0.5 * noise(t, 2) + 0.35 * noise(t, 12) + 1.3 * patter
seam = int(RATE * 0.5)
mix = np.linspace(0, 1, seam)
rain[:seam] = rain[:seam] * np.sqrt(mix) + rain[-seam:] * np.sqrt(1 - mix)
save("rain", rain[:-seam], 0.6)
t = span(0.12)
save("dry", noise(t) * fade(t, 90) + 0.8 * np.roll(noise(t) * fade(t, 110), int(RATE * 0.045)) + 0.3 * tone(t, 2600, 2100) * fade(t, 60), 0.5)
# Many panes at once: a crash, then pieces that ring as they land.
t = span(2.2)
glass = 1.2 * noise(t) * fade(t, 16)
for start, pitch in zip(rng.uniform(0, 1.3, 70) ** 1.5, rng.uniform(1800, 7500, 70)):
    at = int(start * RATE)
    ring = span(0.25)
    glass[at : at + len(ring)] += 0.35 * np.sin(2 * np.pi * pitch * ring) * fade(ring, rng.uniform(18, 45)) * (1.4 - start)
save("shatter", np.tanh(glass * 1.3), 0.9)
# A tank's worth of water falls and runs out.
t = span(5.0)
wash = noise(t, 10) * np.minimum(1, t * 5) * fade(t, 0.75) + 0.5 * noise(t, 3) * np.minimum(1, t * 3) * fade(t, 1.4)
save("splash", wash * (0.75 + 0.25 * np.interp(t, np.linspace(0, 5, 60), rng.uniform(-1, 1, 60))) + 0.7 * noise(t, 60) * fade(t, 2.2), 0.9)


def shaped(length, envelope):
    """Noise whose color changes: envelope(seconds, pitches) gives how loud each pitch is at that moment."""
    size, hop = 1024, 256
    out = np.zeros(length + size)
    window = np.hanning(size)
    pitches = np.fft.rfftfreq(size, 1 / RATE)
    for at in range(0, length, hop):
        grain = np.fft.rfft(rng.normal(0, 1, size) * window) * envelope(at / RATE, pitches)
        out[at : at + size] += np.fft.irfft(grain, size) * window
    return out[:length]


# Whispers with no words in them: breath through the shapes a mouth takes for each vowel, with an s or a sh between.
VOWELS = ((730, 1090, 2440), (270, 2290, 3010), (530, 1840, 2480), (570, 840, 2410), (300, 870, 2240))
for number in range(1, 5):
    plan = []
    end = 0.15
    for i in range(int(rng.integers(5, 9))):
        long = rng.uniform(0.11, 0.24)
        plan.append((end, long, VOWELS[rng.integers(5)], rng.uniform(0.5, 1.0), rng.choice([0.0, 4200.0, 6500.0])))
        end += long + rng.uniform(0.03, 0.12) + (0.25 if rng.random() < 0.2 else 0.0)

    def mouth(now, pitches):
        out = np.zeros(len(pitches))
        for start, long, vowel, force, hiss in plan:
            along = (now - start) / long
            if -0.35 < along < 0.0 and hiss:
                out += 0.5 * force * np.exp(-(((pitches - hiss) / 1300) ** 2))
            if 0.0 <= along <= 1.0:
                out += force * np.sin(np.pi * along) ** 0.7 * sum(a * np.exp(-(((pitches - f) / w) ** 2)) for f, w, a in zip(vowel, (110, 160, 240), (0.7, 1.0, 0.8)))
        return out

    save("whisper%d" % number, shaped(int(RATE * (end + 0.3)), mouth), 0.6)


# The music of the hall: slow dark chords over a low drone, and a few far notes. Everything wraps round, so the loop has no seam.
LONG = 80
size = LONG * RATE


def wrap(sound, start):
    out = np.zeros(size)
    np.add.at(out, (np.arange(len(sound)) + int(start * RATE)) % size, sound)
    return out


def note(key):
    """The pitch of a piano key, moved a hair so that it fits the loop a whole number of times."""
    return round(440 * 2 ** ((key - 69) / 12) * LONG) / LONG


def pad(key, start, long, ear):
    t = span(long)
    swell = np.sin(np.pi * t / long) ** 1.2
    drift = 1 + 0.0016 * ear * np.sin(2 * np.pi * t / 11)
    turn = 2 * np.pi * np.cumsum(note(key) * drift) / RATE
    return wrap(swell * sum(np.sin(turn * n + n * ear) / n**2.1 for n in range(1, 7)), start)


def far_note(key, start):
    t = span(6.0)
    return wrap(np.minimum(1, t * 60) * sum(np.sin(2 * np.pi * note(key) * n * t) * fade(t, 0.8 + 0.9 * n) / n**1.3 for n in range(1, 6)), start)


CHORDS = ((38, 57, 62, 65, 76), (46, 58, 62, 65, 74), (43, 58, 62, 69, 74), (45, 57, 64, 69, 73))
NOTES = [(float(rng.uniform(i * 5.0, i * 5.0 + 3.5)), int(rng.choice(CHORDS[int(i * 5.0 // 20)][1:])) + 12 * int(rng.integers(0, 2))) for i in range(16) if rng.random() < 0.75]
t = span(LONG)
sides = []
for ear in (-1.0, 1.0):
    dry = 0.13 * np.sin(2 * np.pi * note(26) * t) * (1 + 0.3 * np.sin(2 * np.pi * 4 * t / LONG + ear)) + 0.08 * np.sin(2 * np.pi * note(33) * t + ear)
    for i, chord in enumerate(CHORDS):
        for key in chord:
            dry = dry + 0.24 * pad(key, i * 20 - 4, 28, ear)
    for start, key in NOTES:
        dry = dry + (0.3 + 0.08 * ear * np.sin(start)) * far_note(key, start)
    # A large empty room, different for each ear.
    room = rng.normal(0, 1, int(RATE * 5.5)) * fade(span(5.5), 1.15)
    room = np.convolve(room, np.ones(9) / 9, "same")
    room /= np.sqrt(np.sum(room**2))
    wet = np.fft.irfft(np.fft.rfft(dry) * np.fft.rfft(room, size), size)
    sides.append(dry + 0.8 * wet)
both = np.stack(sides, 1)
both = both / np.max(np.abs(both)) * 0.8
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", os.path.join(HERE, "hall.ogg")], input=(both * 32767).astype("<i2").tobytes(), check=True)
print("SOUNDS OK")

# A heart that falls out of its case.
t = span(1.0)
save("thud", noise(t, 40) * fade(t, 9) + 1.2 * tone(t, 72, 30) * fade(t, 6) + 0.25 * noise(t, 5) * fade(t, 26), 0.95)
