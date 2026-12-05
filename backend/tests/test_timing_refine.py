"""The onset refinement must not take the previous note's release for an attack.

QA 2026-12-05 (Windows r8): a synthetic melody of eight notes, one every half
second at 120 BPM (steps 0, 4, ... 28). The pitches came back right, but the
fifth note landed on step 15: the refinement's window opened while the onset
score was still falling from the fourth note's note-off, and "the first clear
attack" was that falling run, in the rest before the note.
"""
from pathlib import Path

import pytest

from app.analyze import analyze_audio
from app.schemas import AnalyzeOptions

DATA = Path(__file__).parent / "data"
SAMPLES = Path(__file__).resolve().parents[1] / "samples"

# what the app sends for a hum on a two-bar section at 120 BPM
APP_OPTIONS = dict(
    auto_key=False, pitch_assistant=True, key_tonic="C", scale="major", assist_aggressive=True,
    timing_refine=True, tempo_bpm=120, quantize_grid=16, timing_grid_quantize=False,
    quantize_strength=0.45, loop_quantize=True, loop_bars=2, steps_per_bar=16,
)


def test_eight_notes_land_on_their_steps():
    raw = (DATA / "qa_synthetic_8_notes_16k.wav").read_bytes()
    notes = analyze_audio(raw, AnalyzeOptions(**APP_OPTIONS)).notes
    assert [n.pitch for n in notes] == [60, 64, 67, 72, 67, 64, 62, 60]
    assert [n.step for n in notes] == [0, 4, 8, 12, 16, 20, 24, 28]


def test_a_start_is_not_pulled_into_what_comes_before_the_attack():
    sample = SAMPLES / "3. take 5.wav"
    if not sample.exists():
        pytest.skip("the hum samples are not in this checkout")
    options = dict(APP_OPTIONS, loop_quantize=False, auto_key=True)
    notes = analyze_audio(sample.read_bytes(), AnalyzeOptions(**options)).notes
    # the first two attacks of the recording are at about 0.47 s and 0.70 s
    # (the loudness jumps there); they were placed 0.13 s and 0.11 s early
    assert 0.43 <= notes[0].start <= 0.50
    assert 0.67 <= notes[1].start <= 0.74
