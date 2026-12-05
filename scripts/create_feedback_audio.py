"""Render the four character reactions using the existing original speaker references."""
from pathlib import Path
import sys
import tempfile

from create_voices import REFERENCE, dialogue_lines, encode, load_model


lines = {label: line for label, _, line in dialogue_lines("CustomerReaction")}
models = Path(sys.argv[1]).expanduser()
model = load_model(models / "Base")
with tempfile.TemporaryDirectory() as temp:
    for voice in range(4):
        reference = str(models / "references" / f"speaker-{voice}.wav")
        for label, sentence in lines.items():
            dest = Path(f"assets/sounds/reactions/{voice}-{label}.m4a")
            if dest.exists():
                continue
            clip = next(model.generate(
                sentence, ref_audio=reference, ref_text=REFERENCE,
                lang_code="english", temperature=.66, max_tokens=76,
            ))
            encode(clip, dest, Path(temp), pace=.90)
            print(dest, flush=True)
