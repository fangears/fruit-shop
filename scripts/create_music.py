"""Write an original, seamless 16-bar marimba-and-plucked-strings loop."""

from pathlib import Path
import subprocess
import tempfile

import numpy as np
import soundfile as sf

RATE = 44100
BEAT = 60 / 82
SAMPLES = round(64 * BEAT * RATE)
SONG = np.zeros((SAMPLES, 2))
CHORDS = (
    (48, 60, 64, 67, 71), (45, 60, 64, 67, 72),
    (41, 60, 64, 65, 69), (43, 59, 62, 65, 69),
    (48, 60, 64, 67, 74), (40, 59, 62, 64, 67),
    (41, 57, 60, 64, 65), (43, 59, 62, 65, 67),
    (45, 60, 64, 67, 69), (40, 59, 62, 64, 67),
    (41, 57, 60, 64, 69), (48, 55, 59, 64, 67),
    (50, 57, 60, 65, 69), (43, 59, 62, 65, 69),
    (48, 60, 64, 67, 72), (43, 59, 62, 65, 67),
)
MELODY = (
    (76, 79, 81, 79), (76, 74, 72), (72, 77, 81, 79), (74, 76, 74),
    (76, 79, 84, 83), (79, 76, 74), (72, 77, 76, 72), (74, 71),
    (72, 76, 81, 79), (76, 74, 71), (72, 77, 81, 84), (83, 79, 76),
    (77, 81, 84, 81), (79, 77, 74), (76, 79, 72), (74, 71),
)

def note(midi, at, level, pan, instrument):
    t = np.arange(round(1.6 * RATE)) / RATE
    omega = 2 * np.pi * 440 * 2 ** ((midi - 69) / 12)
    onset = 1 - np.exp(-t * 165)
    if instrument == "marimba":
        wave = np.sin(omega*t)*np.exp(-t*3.7) + .13*np.sin(omega*3.997*t)*np.exp(-t*18)
    else:
        wave = sum(
            weight * np.sin(omega*k*t + .18*k) * np.exp(-t*(2.8 + k*.75))
            for k, weight in enumerate((.85,.27,.14,.085,.055), 1)
        )
    wave *= onset * level * np.clip((1.6-t)/.07, 0, 1)
    start = round(at * BEAT * RATE)
    for bounce, volume in ((0,1),(.11,.12),(.23,.075),(.37,.045)):
        indices = (start + round(bounce * RATE) + np.arange(len(t))) % SAMPLES
        SONG[indices,0] += wave * volume * np.sqrt((1-pan)/2)
        SONG[indices,1] += wave * volume * np.sqrt((1+pan)/2)

for i, (chord, melody) in enumerate(zip(CHORDS, MELODY)):
    at = 4*i
    note(chord[0],at,.13,-.08,"strings")
    note(chord[0]+12,at+2,.069,.12,"strings")
    for offset,index in ((.5,1),(1.05,3),(1.55,2),(2.52,1),(3.10,4),(3.53,2)):
        note(chord[index], at+offset, .064, (-1)**index * .22, "strings")
    offsets = ((0,.97,2.04,3.06) if len(melody)==4 else
               (.10,1.38,2.98) if len(melody)==3 else (.42,2.45))
    for offset,midi in zip(offsets,melody):
        note(midi,at+offset,.19,-.17,"marimba")

with tempfile.TemporaryDirectory() as tmp:
    wav = Path(tmp)/"counter-music.wav"
    sf.write(wav, SONG * (.72 / np.max(np.abs(SONG))), RATE)
    subprocess.run(["afconvert","-f","m4af","-d","aac","-b","128000",str(wav),
                    "assets/sounds/music/shop.m4a"], check=True)
