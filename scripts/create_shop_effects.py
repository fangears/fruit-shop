"""Render the cash-register effect and prepare optional source recordings."""
import argparse
from pathlib import Path
import re
import subprocess
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

rate = 24000
random = np.random.default_rng(73)
time = np.arange(int(rate * .62)) / rate
effects = Path("assets/sounds/effects")
effects.mkdir(parents=True, exist_ok=True)


def burst(at, decay, low, high):
    elapsed = time - at
    band = signal.sosfilt(
        signal.butter(2, (low, high), fs=rate, btype="bandpass", output="sos"),
        random.standard_normal(len(time)),
    )
    return band * np.where(elapsed > 0, np.exp(-np.maximum(0, elapsed) / decay), 0)


def strike(at, pitch, decay):
    elapsed = np.maximum(0, time - at)
    return np.sin(2 * np.pi * pitch * elapsed) * (1 - np.exp(-elapsed * 1250)) * np.exp(-elapsed / decay)


cash = .68 * burst(.025, .028, 390, 3900) + .28 * burst(.11, .022, 520, 5200)
cash += .48 * strike(.045, 174, .037) + .6 * strike(.145, 1540, .14)
cash += .19 * strike(.145, 2364, .092) + .10 * strike(.145, 3650, .038)

def prepare_pet(source, name, start, duration, highpass, peak):
    base = f'highpass=f={highpass}'
    command = [
        'ffmpeg', '-hide_banner', '-ss', str(start), '-t', str(duration),
        '-i', str(source), '-ac', '1',
    ]
    measured = subprocess.run(
        [*command, '-af', f'{base},volumedetect', '-f', 'null', '-'],
        capture_output=True, text=True, check=True,
    )
    original_peak = float(re.search(r'max_volume: (-?[0-9.]+) dB', measured.stderr).group(1))
    filters = (
        f'{base},volume={peak - original_peak}dB,'
        f'afade=t=in:d=0.012,afade=t=out:st={duration - .09}:d=0.09'
    )
    subprocess.run(
        [*command, '-y', '-loglevel', 'error', '-af', filters,
         '-ar', str(rate), '-c:a', 'aac', '-b:a', '64k', str(effects / f'{name}.m4a')],
        check=True,
    )


parser = argparse.ArgumentParser()
parser.add_argument('--recordings', type=Path, help='Directory containing the three files in the effects credits')
parser.add_argument('--register-video', type=Path, help='Video with the cash-register sound at the start')
args = parser.parse_args()
output = effects / 'register.m4a'
if args.register_video is not None:
    with tempfile.TemporaryDirectory(dir=effects) as tmp:
        clip = Path(tmp) / 'register.m4a'
        subprocess.run(
            ['ffmpeg', '-v', 'error', '-i', str(args.register_video), '-map', '0:a:0',
             '-map_metadata', '-1', '-t', '1.34', '-af', 'afade=t=out:st=1.25:d=0.08',
             '-ac', '1', '-ar', str(rate), '-c:a', 'aac', '-b:a', '64k', str(clip)],
            check=True,
        )
        clip.replace(output)
elif not output.exists():
    cash *= np.minimum(1, (time[-1] - time) / .025)
    cash *= .75 / np.max(np.abs(cash))
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / 'register.wav'
        sf.write(wav, cash, rate)
        subprocess.run(['afconvert', '-f', 'm4af', '-d', 'aac', '-b', '64000',
                        str(wav), str(output)], check=True)

if args.recordings is not None:
    prepare_pet(args.recordings / 'dog.ogg', 'dog', 0.0, .326, 105, -7.0)
    prepare_pet(args.recordings / 'cat.oga', 'cat', 6.64, 1.02, 140, -5.5)
    prepare_pet(args.recordings / 'rabbit.wav', 'rabbit', 7.06, .81, 125, -5.0)
