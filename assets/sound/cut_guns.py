#!/usr/bin/env python3
"""Cuts shot1-4.wav and far1-4.wav out of recordings of real rifles. Run: python3 assets/sound/cut_guns.py FOLDER. Needs numpy and ffmpeg.

FOLDER is the unpacked "Prepared SFX Library" of The Free Firearm Sound Library, released into the public domain (CC0):
https://opengameart.org/content/the-free-firearm-sound-library
"""
import os
import subprocess
import sys
import wave

import numpy as np

RATE = 32000
HERE = os.path.dirname(os.path.abspath(__file__))
# Name, recording, about when the shot is fired, how many seconds to keep, and where to cut the highs. A far shot has lost its crack.
CUTS = (
    ("shot1", "AR-15/D_32P.wav", 0.70, 1.1, 0),
    ("shot2", "AR-15/D_32P.wav", 5.64, 1.1, 0),
    ("shot3", "AK-47/C_28P.wav", 3.25, 1.1, 0),
    ("shot4", "AK-47/C_28P.wav", 6.02, 1.1, 0),
    ("far1", "AR-15/D_24P.wav", 0.54, 1.7, 3200),
    ("far2", "AR-15/D_24P.wav", 3.91, 1.7, 3200),
    ("far3", "AK-47/C_31P.wav", 0.33, 1.7, 2800),
    ("far4", "AK-47/C_31P.wav", 4.41, 1.7, 2800),
)

for name, source, at, long, highs in CUTS:
    made = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(sys.argv[1], source), "-ac", "1", "-ar", str(RATE)]
                          + (["-af", f"lowpass=f={highs}"] if highs else []) + ["-f", "f32le", "-"], capture_output=True, check=True)
    sound = np.frombuffer(made.stdout, "<f4")
    # From just before the first loud sample near that time.
    near = np.abs(sound[int((at - 0.12) * RATE):int((at + 0.12) * RATE)])
    start = int((at - 0.12) * RATE) + int(np.argmax(near > 0.2 * near.max())) - 60
    sound = sound[start:start + int(long * RATE)].copy()
    sound /= np.abs(sound).max()
    # The crack is one spike, far over all that follows, and alone it sounds like a click. So the spike is held down and the
    # blast under it brought up, or a gun would be quieter than anything else in the war.
    level = np.sqrt(np.convolve(sound**2, np.ones(192) / 192, "same"))
    sound /= np.maximum(level, 0.02 * level.max()) ** 0.55
    if not highs:
        # The weight of it: what is below 220 Hz, twice.
        waves = np.fft.rfft(sound)
        waves *= 1 + 1.0 / (1 + (np.fft.rfftfreq(len(sound), 1 / RATE) / 220) ** 4)
        sound = np.fft.irfft(waves, len(sound))
    # All of one kind are as loud as each other in their first eighth of a second.
    drive = 0.5 / np.sqrt(np.mean(sound[:3840] ** 2))
    while np.sqrt(np.mean(np.tanh(sound[:3840] * drive) ** 2)) < (0.56 if highs else 0.66):
        drive *= 1.05
    sound = np.tanh(sound * drive) * 0.95
    sound[:40] *= np.linspace(0, 1, 40)
    tail = int(0.45 * long * RATE)
    sound[-tail:] *= np.linspace(1, 0, tail) ** 2
    with wave.open(os.path.join(HERE, name + ".wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((sound * 32767).astype("<i2").tobytes())
