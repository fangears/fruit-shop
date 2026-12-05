"""Render the fruit shop's original English voices with locally downloaded Qwen models."""

import argparse
from pathlib import Path
import re
import subprocess
import tempfile

import mlx.core as mx
from mlx_audio.tts.utils import load_model
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
VOICES = (
    "An original friendly elementary school-age girl character with a light, lively voice.",
    "An original cheerful elementary school-age boy character with a bright, playful voice.",
    "An original soft-spoken elementary school-age girl character with a gentle, warm voice.",
    "An original thoughtful elementary school-age boy character with a calm, slightly lower voice.",
)
READING = "Native American English, clear vowels, unhurried, natural conversational intonation."
REFERENCE = "Hello! What a lovely fruit shop. Can I have a peach, please? I love fresh fruit."

def catalog():
    source = (ROOT / "lib/game.dart").read_text()
    return re.findall(r"^  (\w+)\('([^']+)', '[^']+', '([^']+)'\)[,;]", source, re.M)

def dialogue_lines(enum):
    source = (ROOT / "lib/game.dart").read_text().split(f"enum {enum} {{", 1)[1]
    entries = source.split("  const ", 1)[0]
    return re.findall(r'''^  (\w+)\((?:(?:true|false), )?(['"])(.*?)\2\)[,;]''', entries, re.M)


def encode(result, target, work, pace=1.0):
    audio = np.asarray(result.audio, dtype=np.float32)
    peak = float(np.max(np.abs(audio)))
    if peak < 0.015 or not result.sample_rate * 0.18 < len(audio) < result.sample_rate * 7:
        raise ValueError(f"Unexpected audio for {target}: {len(audio)} samples, peak {peak}")
    stem = work / (target.stem + ".wav")
    active = np.flatnonzero(np.abs(audio) > max(0.004, peak * 0.022))
    start = max(0, int(active[0]) - int(result.sample_rate * 0.06))
    stop = min(len(audio), int(active[-1]) + int(result.sample_rate * 0.13))
    audio = audio[start:stop] * (0.83 / peak)
    sf.write(stem, audio, result.sample_rate)
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as staging:
        encoded = Path(staging) / 'voice.m4a'
        if pace == 1.0:
            command = ["afconvert", "-f", "m4af", "-d", "aac", "-b", "56000", str(stem), str(encoded)]
        else:
            command = ["ffmpeg", "-v", "error", "-i", str(stem), "-af", f"atempo={pace}",
                       "-c:a", "aac", "-b:a", "56k", str(encoded)]
        subprocess.run(command, check=True)
        encoded.replace(target)

def batch(model, entries, reference, work, pace=1.0):
    remaining = [(text, path) for text, path in entries if not path.exists()]
    for start in range(0, len(remaining), 5):
        chunk = remaining[start:start + 5]
        texts = [text for text, _ in chunk]
        for result in model.batch_generate(
            texts, ref_audio=str(reference), ref_text=REFERENCE,
            lang_code="english", temperature=0.55, max_tokens=100,
        ):
            target = chunk[result.sequence_idx][1]
            encode(result, target, work, pace)
            print(target.relative_to(ROOT), flush=True)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("models", type=Path)
    args = parser.parse_args()
    references = args.models / "references"
    references.mkdir(exist_ok=True)
    paths = [references / f"speaker-{i}.wav" for i in range(len(VOICES))]
    mx.random.seed(174)
    if not all(path.exists() for path in paths):
        design = load_model(args.models / "VoiceDesign")
        for personality, path in zip(VOICES, paths):
            if path.exists():
                continue
            voice = next(design.generate_voice_design(
                REFERENCE, instruct=f"{personality} {READING}",
                language="english", temperature=0.68, max_tokens=175,
            ))
            sf.write(path, np.asarray(voice.audio), voice.sample_rate)
            print("Designed", path.name, flush=True)
        del design
        mx.clear_cache()
    model = load_model(args.models / "Base")
    fruits = catalog()
    if len(fruits) != 20:
        raise ValueError("Expected exactly 20 fruits")
    output = ROOT / "assets/sounds"
    phrases = dialogue_lines("OrderPhrase")
    replies = dialogue_lines("CustomerReaction")
    if len(phrases) != 3 or len(replies) != 8:
        raise ValueError("Expected three order phrases and eight replies")
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        for i, reference in enumerate(paths):
            batch(model, [
                (f"Can I have {serving}, please?", output / f"voice{i}" / f"{key}.m4a")
                for key, _, serving in fruits
            ], reference, work)
            batch(model, [
                (line, output / "reactions" / f"{i}-{label}.m4a")
                for label, _, line in replies
            ], reference, work, pace=.90)
            batch(model, [
                (template.replace("{fruit}", serving), output / f"voice{i}" / f"{key}-{phrase}.m4a")
                for phrase, _, template in phrases if phrase != "ask"
                for key, _, serving in fruits
            ], reference, work, pace=.86)
        batch(model, [(f"{word.capitalize()}.", output / "words" / f"{key}.m4a")
                      for key, word, _ in fruits], paths[1], work)

if __name__ == "__main__":
    main()
