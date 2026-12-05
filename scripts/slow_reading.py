"""Rebuild the slow speech clips from the signed v0.2.0 APK."""
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

import numpy as np
from scipy.signal import resample_poly
from mlx_audio.stt.utils import load_model

from create_voices import catalog


RATE = 24000
WORD_SPEED = 0.8
ORDER_SPEED = 0.86
root = Path("assets")
model = load_model(Path(sys.argv[2]).expanduser())


def raw_audio(source):
    return np.frombuffer(subprocess.check_output(
        ["ffmpeg", "-v", "error", "-i", str(source), "-ac", "1",
         "-ar", str(RATE), "-f", "f32le", "pipe:1"],
    ), dtype="<f4")


def leave_pauses(samples, boundaries):
    # Check pauses against the original waveform, on the same time axis as
    # the aligner. Only lengthen gaps with enough quiet for the two fades.
    window = round(.012 * RATE)
    energy = np.convolve(samples ** 2, np.ones(window) / window, mode="same")
    quiet = energy < (np.max(np.abs(samples)) * .042) ** 2
    edges = np.flatnonzero(np.diff(np.r_[False, quiet, False]))
    gaps = list(zip(edges[::2], edges[1::2]))
    pieces, inserted = [], []
    cursor = 0
    for earlier, later, target in boundaries:
        center = round((earlier + later) * .5 * RATE)
        left = max(cursor, round((min(earlier, later) - .048) * RATE))
        right = min(len(samples), round((max(earlier, later) + .048) * RATE))
        fade = round(.006 * RATE)
        candidates = [
            (start, stop) for start, stop in gaps
            if max(left, start + fade) <= min(right, stop - fade)
        ]
        if not candidates:
            continue
        start, stop = min(candidates, key=lambda gap: abs(np.clip(center, *gap) - center))
        pad = round(target * RATE * ORDER_SPEED) - (stop - start)
        if pad <= 0:
            continue
        pivot = int(np.clip(center, max(left, start + fade), min(right, stop - fade)))
        pieces.extend((samples[cursor:pivot], np.zeros(pad, dtype=np.float32)))
        samples[pivot - fade:pivot] *= np.linspace(1, 0, fade)
        samples[pivot:pivot + fade] *= np.linspace(0, 1, fade)
        inserted.append(round(pad / RATE / ORDER_SPEED * 1000))
        cursor = pivot
    return np.concatenate([*pieces, samples[cursor:]]), inserted


def rebuild(archive, path, text, working):
    relative = path.relative_to(root)
    original = working / 'original.m4a'
    original.write_bytes(archive.read('assets/flutter_assets/assets/' + relative.as_posix()))
    source = raw_audio(original)
    speed = WORD_SPEED
    pauses = []
    if text:
        words = model.generate(resample_poly(source, 2, 3), text, language="English")
        if len(words) < 5 or min(words[3].start_time, words[-1].start_time) <= 0:
            raise ValueError(f"Unreliable alignment for {path}: {list(words)}")
        before = (words[2].end_time, words[3].start_time, .19)
        after = (words[-2].end_time, words[-1].start_time, .155)
        source, pauses = leave_pauses(source.copy(), (before, after))
        speed = ORDER_SPEED
    output = working / 'result.m4a'
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE),
         "-ac", "1", "-i", "pipe:0", "-af", f"atempo={speed}",
         "-c:a", "aac", "-b:a", "56k", str(output)],
        input=source.astype("<f4").tobytes(),check=True,
    )
    output.replace(path)
    print(relative, round(len(source)/RATE/speed, 2), pauses, flush=True)


with zipfile.ZipFile(sys.argv[1]) as apk, tempfile.TemporaryDirectory(dir=root) as folder:
    working = Path(folder)
    for name, word, serving in catalog():
        rebuild(apk, root / 'sounds' / 'words' / f'{name}.m4a', None, working)
        for voice in range(4):
            rebuild(apk, root / 'sounds' / f'voice{voice}' / f'{name}.m4a',
                    f'Can I have {serving}, please?', working)
