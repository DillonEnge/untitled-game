#!/usr/bin/env python3
"""Makes every sound in this folder from noise and sine waves. Needs numpy. Run: python3 assets/sound/build_sounds.py"""
import os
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


t = span(0.28)
save("shot", noise(t) * fade(t, 28) + 0.9 * tone(t, 190, 50) * fade(t, 22))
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
print("SOUNDS OK")
