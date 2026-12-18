#!/usr/bin/env python3
"""
Procedural MIDI composer for Mochi Frogs BGM ("Lily Pad Hop").
Key: F Major | Tempo: 112 BPM | Form: 32-bar seamless loop (A - A' - B - C)

Renders 2 full passes (64 bars) so FluidSynth reverb/note tails from Pass 1
ring naturally into Pass 2. Slicing Pass 2 yields a 100% seamless loop.
"""

from __future__ import annotations

import math
import random
import struct
from pathlib import Path

TPQ = 480  # ticks per quarter note
BPM = 112
BARS = 32
PASSES = 2


# ---------------------------------------------------------------------------
# Minimal Standard MIDI File (SMF Type 1) writer
# ---------------------------------------------------------------------------
def _vlq(value: int) -> bytes:
    if value < 0:
        value = 0
    out = [value & 0x7F]
    value >>= 7
    while value:
        out.append((value & 0x7F) | 0x80)
        value >>= 7
    return bytes(reversed(out))


class MidiTrack:
    def __init__(self, name: str, channel: int, program: int | None = None):
        self.name = name
        self.channel = channel
        self.events: list[tuple[int, int, bytes]] = []  # (tick, order, raw_bytes)
        self.add_meta(0, 0x03, name.encode("ascii"))
        if program is not None:
            self.add_raw(0, 0, bytes([0xC0 | channel, program]))

    def add_meta(self, tick: int, meta_type: int, data: bytes) -> None:
        self.events.append((tick, 0, bytes([0xFF, meta_type]) + _vlq(len(data)) + data))

    def add_raw(self, tick: int, order: int, data: bytes) -> None:
        self.events.append((max(0, tick), order, data))

    def cc(self, tick: int, controller: int, value: int) -> None:
        v = max(0, min(127, int(value)))
        self.add_raw(tick, 1, bytes([0xB0 | self.channel, controller, v]))

    def note(self, start_tick: int, dur_ticks: int, pitch: int, vel: int) -> None:
        if pitch < 0 or pitch > 127 or dur_ticks <= 0:
            return
        v = max(1, min(127, int(vel)))
        self.add_raw(start_tick, 3, bytes([0x90 | self.channel, pitch, v]))
        self.add_raw(start_tick + dur_ticks, 2, bytes([0x80 | self.channel, pitch, 0]))

    def to_bytes(self) -> bytes:
        self.events.sort(key=lambda e: (e[0], e[1]))
        body = bytearray()
        last_tick = 0
        for tick, _order, data in self.events:
            delta = max(0, tick - last_tick)
            body.extend(_vlq(delta))
            body.extend(data)
            last_tick = tick
        body.extend(b"\x00\xFF\x2F\x00")  # End of track
        return b"MTrk" + struct.pack(">I", len(body)) + bytes(body)


def write_midi(path: Path, tracks: list[MidiTrack], bpm: int) -> None:
    tempo_track = MidiTrack("Tempo", 0)
    us_per_beat = int(round(60_000_000 / bpm))
    tempo_track.add_meta(0, 0x51, us_per_beat.to_bytes(3, "big"))
    tempo_track.add_meta(0, 0x58, bytes([4, 2, 24, 8]))  # 4/4 time

    all_tracks = [tempo_track, *tracks]
    header = b"MThd" + struct.pack(">IHHH", 6, 1, len(all_tracks), TPQ)
    data = bytearray(header)
    for t in all_tracks:
        data.extend(t.to_bytes())
    path.write_bytes(bytes(data))


# ---------------------------------------------------------------------------
# Musical helpers
# ---------------------------------------------------------------------------
NOTE_MAP = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3,
    "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
    "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11,
}


def n(name: str) -> int:
    """Convert note name like 'F4', 'Bb3', 'C#5' to MIDI pitch."""
    if len(name) >= 3 and name[1] in ("#", "b"):
        pc, octave = name[:2], int(name[2:])
    else:
        pc, octave = name[0], int(name[1:])
    return (octave + 1) * 12 + NOTE_MAP[pc]


def beat_tick(bar: int, beat: float, swing: float = 0.0) -> int:
    """Convert 0-indexed bar + 0-indexed beat (0.0..4.0) to ticks with optional 8th/16th swing."""
    raw = (bar * 4.0 + beat) * TPQ
    if swing > 0:
        frac = beat % 1.0
        # Subtle swing on offbeat eighths (0.5)
        if abs(frac - 0.5) < 0.01:
            raw += swing * TPQ
    return int(round(raw))


# 32-bar chord progression in F Major:
# Each entry: (root_midi, chord_tones_midi_list)
CHORDS: list[tuple[int, list[int]]] = [
    # --- Section A (Bars 0-7): Bright sunny lily-pad groove ---
    (n("F2"),  [n("F3"), n("A3"), n("C4"), n("E4")]),   # 0: Fmaj7
    (n("D2"),  [n("F3"), n("A3"), n("C4"), n("D4")]),   # 1: Dm7
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 2: Gm7
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("D4")]),  # 3: C9
    (n("F2"),  [n("F3"), n("A3"), n("C4"), n("E4")]),   # 4: Fmaj7
    (n("A2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),   # 5: Am7
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 6: Gm7
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("C4")]),  # 7: C7

    # --- Section A' (Bars 8-15): Sparkly variation with secondary dominant ---
    (n("F2"),  [n("F3"), n("A3"), n("C4"), n("E4")]),   # 8: Fmaj7
    (n("D2"),  [n("F3"), n("A3"), n("C4"), n("D4")]),   # 9: Dm7
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 10: Gm7
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("D4")]),  # 11: C9
    (n("A2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),   # 12: Am7
    (n("D2"),  [n("F#3"), n("A3"), n("C4"), n("D4")]),  # 13: D7 (warm lift!)
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 14: Gm7
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("D4")]),  # 15: C9

    # --- Section B (Bars 16-23): Breezy, dreamy pond bridge ---
    (n("Bb2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),  # 16: Bbmaj7
    (n("A2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),   # 17: Am7
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 18: Gm7
    (n("F2"),  [n("F3"), n("A3"), n("C4"), n("E4")]),   # 19: Fmaj7
    (n("Bb2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),  # 20: Bbmaj7
    (n("A2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),   # 21: Am7
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 22: Gm7
    (n("C2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 23: C9sus4

    # --- Section C (Bars 24-31): Joyful ensemble chorus & turnaround ---
    (n("F2"),  [n("F3"), n("A3"), n("C4"), n("E4")]),   # 24: Fmaj7
    (n("D2"),  [n("F3"), n("A3"), n("C4"), n("D4")]),   # 25: Dm7
    (n("Bb2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),  # 26: Bbmaj7
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("D4")]),  # 27: C9
    (n("A2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),   # 28: Am7
    (n("D2"),  [n("F3"), n("A3"), n("C4"), n("D4")]),   # 29: Dm7
    (n("G2"),  [n("F3"), n("G3"), n("Bb3"), n("D4")]),  # 30: Gm7
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("D4")]),  # 31: C9 -> back to Fmaj7!
]


# Melody notes: (bar_in_32, beat, dur_beats, note_name, vel)
MARIMBA_MELODY: list[tuple[int, float, float, str, int]] = [
    # --- Section A (Bars 0-7): Playful, catchy lily-pad hook ---
    (0, 0.0, 0.45, "A4", 88),
    (0, 0.5, 0.45, "C5", 92),
    (0, 1.0, 0.75, "F5", 98),
    (0, 2.0, 0.45, "E5", 86),
    (0, 2.5, 0.45, "D5", 84),
    (0, 3.0, 0.80, "C5", 90),

    (1, 0.0, 0.45, "A4", 86),
    (1, 0.5, 0.45, "C5", 90),
    (1, 1.0, 0.85, "D5", 94),
    (1, 2.5, 0.45, "C5", 82),
    (1, 3.0, 0.75, "A4", 86),

    (2, 0.0, 0.45, "Bb4", 88),
    (2, 0.5, 0.45, "A4", 82),
    (2, 1.0, 0.45, "G4", 86),
    (2, 1.5, 0.45, "Bb4", 90),
    (2, 2.0, 0.90, "D5", 94),
    (2, 3.0, 0.75, "C5", 84),

    (3, 0.0, 0.85, "Bb4", 88),
    (3, 1.0, 0.45, "A4", 84),
    (3, 1.5, 0.90, "G4", 86),
    (3, 3.0, 0.45, "G4", 78),
    (3, 3.5, 0.45, "A4", 84),

    (4, 0.0, 0.45, "A4", 88),
    (4, 0.5, 0.45, "C5", 92),
    (4, 1.0, 0.75, "F5", 100),
    (4, 2.0, 0.45, "G5", 96),
    (4, 2.5, 0.45, "F5", 90),
    (4, 3.0, 0.80, "E5", 92),

    (5, 0.0, 0.90, "C5", 90),
    (5, 1.0, 0.45, "A4", 82),
    (5, 1.5, 0.45, "C5", 86),
    (5, 2.0, 1.20, "E5", 92),

    (6, 0.0, 0.45, "D5", 90),
    (6, 0.5, 0.45, "C5", 84),
    (6, 1.0, 0.45, "Bb4", 88),
    (6, 1.5, 0.45, "A4", 84),
    (6, 2.0, 0.80, "G4", 88),
    (6, 3.0, 0.75, "Bb4", 86),

    (7, 0.0, 1.40, "A4", 88),
    (7, 1.5, 0.80, "G4", 82),
    (7, 3.0, 0.45, "G4", 78),
    (7, 3.5, 0.45, "A4", 84),

    # --- Section A' (Bars 8-15): Bouncier ornament + higher lift ---
    (8, 0.0, 0.45, "A4", 90),
    (8, 0.5, 0.45, "C5", 94),
    (8, 1.0, 0.75, "F5", 100),
    (8, 2.0, 0.45, "E5", 88),
    (8, 2.5, 0.45, "F5", 92),
    (8, 3.0, 0.80, "G5", 96),

    (9, 0.0, 0.85, "F5", 94),
    (9, 1.0, 0.45, "D5", 86),
    (9, 1.5, 0.45, "C5", 84),
    (9, 2.0, 1.20, "A4", 88),

    (10, 0.0, 0.45, "Bb4", 88),
    (10, 0.5, 0.45, "D5", 92),
    (10, 1.0, 0.75, "F5", 96),
    (10, 2.0, 0.45, "E5", 88),
    (10, 2.5, 0.45, "D5", 86),
    (10, 3.0, 0.80, "C5", 90),

    (11, 0.0, 0.90, "D5", 92),
    (11, 1.0, 0.45, "C5", 86),
    (11, 1.5, 0.90, "Bb4", 88),
    (11, 3.0, 0.75, "G4", 82),

    (12, 0.0, 0.45, "A4", 88),
    (12, 0.5, 0.45, "C5", 92),
    (12, 1.0, 0.75, "E5", 96),
    (12, 2.0, 0.45, "G5", 98),
    (12, 2.5, 0.45, "E5", 90),
    (12, 3.0, 0.80, "C5", 88),

    (13, 0.0, 0.85, "D5", 94),
    (13, 1.0, 0.45, "C5", 88),
    (13, 1.5, 0.45, "A4", 86),
    (13, 2.0, 1.20, "F#4", 86),

    (14, 0.0, 0.45, "G4", 86),
    (14, 0.5, 0.45, "A4", 88),
    (14, 1.0, 0.45, "Bb4", 90),
    (14, 1.5, 0.45, "D5", 94),
    (14, 2.0, 0.80, "F5", 96),
    (14, 3.0, 0.75, "E5", 90),

    (15, 0.0, 1.50, "D5", 92),
    (15, 2.0, 1.40, "C5", 88),

    # --- Section B (Bars 16-23): Marimba rests softly / sparse accents while Flute leads ---
    (16, 2.5, 0.45, "F4", 66),
    (16, 3.0, 0.45, "A4", 70),
    (17, 2.5, 0.45, "E4", 64),
    (17, 3.0, 0.45, "G4", 68),
    (18, 2.5, 0.45, "G4", 66),
    (18, 3.0, 0.45, "Bb4", 70),
    (19, 2.5, 0.45, "A4", 68),
    (19, 3.0, 0.75, "C5", 72),
    (20, 2.5, 0.45, "F4", 66),
    (20, 3.0, 0.45, "A4", 70),
    (21, 2.5, 0.45, "E4", 64),
    (21, 3.0, 0.45, "G4", 68),
    (22, 2.5, 0.45, "Bb4", 70),
    (22, 3.0, 0.45, "D5", 74),
    (23, 2.0, 0.45, "C5", 74),
    (23, 2.5, 0.45, "Bb4", 76),
    (23, 3.0, 0.45, "A4", 80),
    (23, 3.5, 0.45, "G4", 84),

    # --- Section C (Bars 24-31): Joyful ensemble return ---
    (24, 0.0, 0.45, "A4", 92),
    (24, 0.5, 0.45, "C5", 96),
    (24, 1.0, 0.75, "F5", 102),
    (24, 2.0, 0.45, "G5", 98),
    (24, 2.5, 0.45, "F5", 92),
    (24, 3.0, 0.80, "E5", 94),

    (25, 0.0, 0.85, "D5", 94),
    (25, 1.0, 0.45, "C5", 88),
    (25, 1.5, 0.45, "A4", 86),
    (25, 2.0, 1.20, "F4", 88),

    (26, 0.0, 0.45, "Bb4", 92),
    (26, 0.5, 0.45, "A4", 88),
    (26, 1.0, 0.45, "Bb4", 92),
    (26, 1.5, 0.45, "D5", 96),
    (26, 2.0, 0.85, "F5", 100),
    (26, 3.0, 0.75, "D5", 92),

    (27, 0.0, 0.85, "E5", 96),
    (27, 1.0, 0.45, "D5", 90),
    (27, 1.5, 0.90, "C5", 92),
    (27, 3.0, 0.75, "G4", 84),

    (28, 0.0, 0.45, "A4", 90),
    (28, 0.5, 0.45, "C5", 94),
    (28, 1.0, 0.75, "E5", 98),
    (28, 2.0, 0.45, "G5", 100),
    (28, 2.5, 0.45, "F5", 94),
    (28, 3.0, 0.80, "E5", 94),

    (29, 0.0, 0.85, "F5", 98),
    (29, 1.0, 0.45, "D5", 90),
    (29, 1.5, 0.45, "C5", 88),
    (29, 2.0, 1.20, "A4", 90),

    (30, 0.0, 0.45, "Bb4", 90),
    (30, 0.5, 0.45, "A4", 86),
    (30, 1.0, 0.45, "G4", 88),
    (30, 1.5, 0.45, "Bb4", 92),
    (30, 2.0, 0.80, "D5", 96),
    (30, 3.0, 0.75, "C5", 90),

    (31, 0.0, 1.20, "G4", 88),
    (31, 1.5, 0.80, "A4", 88),
    (31, 2.5, 0.45, "Bb4", 86),
    (31, 3.0, 0.45, "G4", 82),
    (31, 3.5, 0.45, "G4", 80),
]


# Breezy Flute melody in Section B (Bars 16-23) + sweet harmony in Section C (Bars 24-31)
FLUTE_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section B: soaring, relaxed pond breeze
    (16, 0.0, 1.40, "D5", 80),
    (16, 1.5, 0.45, "F5", 84),
    (16, 2.0, 1.60, "A5", 88),

    (17, 0.0, 0.90, "G5", 84),
    (17, 1.0, 0.45, "E5", 78),
    (17, 1.5, 1.80, "C5", 80),

    (18, 0.0, 0.90, "D5", 80),
    (18, 1.0, 0.45, "F5", 84),
    (18, 1.5, 0.45, "G5", 86),
    (18, 2.0, 1.50, "F5", 84),

    (19, 0.0, 0.90, "E5", 82),
    (19, 1.0, 0.45, "D5", 78),
    (19, 1.5, 1.80, "C5", 80),

    (20, 0.0, 1.40, "D5", 82),
    (20, 1.5, 0.45, "F5", 86),
    (20, 2.0, 1.60, "A5", 90),

    (21, 0.0, 0.90, "G5", 86),
    (21, 1.0, 0.45, "A5", 88),
    (21, 1.5, 1.80, "C6", 88),

    (22, 0.0, 0.90, "Bb5", 86),
    (22, 1.0, 0.45, "A5", 84),
    (22, 1.5, 0.45, "G5", 82),
    (22, 2.0, 1.50, "F5", 84),

    (23, 0.0, 1.80, "G5", 84),
    (23, 2.0, 1.40, "E5", 78),

    # Section C: gentle 3rd/6th counter-melody cushions
    (24, 1.0, 1.50, "A5", 66),
    (24, 3.0, 0.90, "G5", 64),
    (25, 0.0, 1.80, "F5", 64),
    (26, 1.0, 1.50, "D5", 64),
    (26, 2.5, 1.20, "F5", 66),
    (27, 0.0, 1.80, "G5", 68),
    (28, 1.0, 1.50, "G5", 66),
    (28, 3.0, 0.90, "A5", 68),
    (29, 0.0, 1.80, "A5", 68),
    (30, 1.0, 1.50, "F5", 66),
    (30, 2.5, 1.20, "E5", 64),
    (31, 0.0, 2.20, "E5", 64),
]


def compose(output_midi: Path) -> None:
    rng = random.Random(42)  # Deterministic humanization

    # Channels (avoiding Ch 9 which is GM drums)
    marimba = MidiTrack("Marimba", 0, program=12)          # Marimba
    guitar = MidiTrack("Nylon Guitar", 1, program=24)      # Acoustic Guitar (nylon)
    bass = MidiTrack("Acoustic Bass", 2, program=32)       # Acoustic Bass
    rhodes = MidiTrack("Electric Piano", 3, program=4)     # Rhodes EP
    celesta = MidiTrack("Celesta", 4, program=8)           # Celesta (sparkle)
    flute = MidiTrack("Flute", 5, program=73)              # Flute
    pizz = MidiTrack("Pizzicato", 6, program=45)           # Pizzicato Strings (frog hops!)
    kalimba = MidiTrack("Kalimba", 7, program=108)         # Kalimba (watery plucks)
    drums = MidiTrack("Percussion", 9, program=None)       # GM Standard Drums

    # Mix setup: Volume (CC7), Pan (CC10: 0=L, 64=C, 127=R), Reverb (CC91), Chorus (CC93)
    mix = [
        (marimba, 108, 60, 42, 10),
        (guitar,   76, 42, 48, 12),
        (bass,     98, 64, 18,  0),
        (rhodes,   64, 82, 56, 24),
        (celesta,  68, 92, 68, 20),
        (flute,    88, 68, 62, 15),
        (pizz,     72, 36, 45,  8),
        (kalimba,  62, 98, 64, 18),
        (drums,    72, 64, 28,  0),
    ]
    for trk, vol, pan, rev, cho in mix:
        trk.cc(0, 7, vol)
        trk.cc(0, 10, pan)
        trk.cc(0, 91, rev)
        trk.cc(0, 93, cho)

    swing = 0.045  # Subtle bouncy swing (~54.5%)

    def human_tick(t: int, spread: int = 8) -> int:
        return max(0, t + rng.randint(-spread, spread))

    def human_vel(v: int, spread: int = 5) -> int:
        return max(1, min(127, v + rng.randint(-spread, spread)))

    for p in range(PASSES):
        bar_off = p * BARS

        # 1. Marimba lead melody
        for bar, beat, dur, note_name, vel in MARIMBA_MELODY:
            t = human_tick(beat_tick(bar_off + bar, beat, swing), 7)
            marimba.note(t, int(dur * TPQ), n(note_name), human_vel(vel, 5))

        # 2. Flute lead / harmony
        for bar, beat, dur, note_name, vel in FLUTE_MELODY:
            t = human_tick(beat_tick(bar_off + bar, beat, swing), 10)
            flute.note(t, int(dur * TPQ), n(note_name), human_vel(vel, 4))

        # 3. Per-bar accompaniment
        for bar in range(BARS):
            abs_bar = bar_off + bar
            root, chord = CHORDS[bar]
            section = bar // 8  # 0=A, 1=A', 2=B, 3=C

            # --- Nylon Guitar: cozy bossa/island plucking ---
            # Bass thumb on beat 0 and 2.5, warm chord pluck on 0.5, 1.5, 3.0
            g_root = root + 12
            guitar.note(human_tick(beat_tick(abs_bar, 0.0), 6), int(0.9 * TPQ), g_root, human_vel(68, 4))
            guitar.note(human_tick(beat_tick(abs_bar, 2.0), 6), int(0.9 * TPQ), g_root + 7, human_vel(62, 4))
            for pluck_beat, pluck_vel in [(0.5, 62), (1.5, 66), (2.5, 58), (3.5, 64)]:
                base_t = beat_tick(abs_bar, pluck_beat, swing)
                for idx, pitch in enumerate(chord[:3]):
                    # Slight upward strum (10 ticks per string)
                    guitar.note(
                        human_tick(base_t + idx * 10, 4),
                        int(0.45 * TPQ),
                        pitch,
                        human_vel(pluck_vel, 5),
                    )

            # --- Acoustic Bass: bouncy root-fifth lily-pad walk ---
            fifth = root + 7 if (root + 7) <= n("D3") else root - 5
            next_root = CHORDS[(bar + 1) % BARS][0]
            approach = next_root - 1 if next_root > root else next_root + 2
            bass.note(human_tick(beat_tick(abs_bar, 0.0), 5), int(1.3 * TPQ), root, human_vel(88, 4))
            bass.note(human_tick(beat_tick(abs_bar, 1.5, swing), 6), int(0.45 * TPQ), fifth, human_vel(72, 4))
            bass.note(human_tick(beat_tick(abs_bar, 2.0), 5), int(1.1 * TPQ), fifth, human_vel(80, 4))
            if bar % 2 == 1:
                bass.note(human_tick(beat_tick(abs_bar, 3.5, swing), 6), int(0.45 * TPQ), approach, human_vel(74, 4))
            else:
                bass.note(human_tick(beat_tick(abs_bar, 3.0), 5), int(0.8 * TPQ), root + 12, human_vel(70, 4))

            # --- Rhodes Electric Piano: warm sustained pads in B and C (subtle in A') ---
            if section in (1, 2, 3):
                ep_vel = 52 if section == 1 else (66 if section == 2 else 60)
                t0 = human_tick(beat_tick(abs_bar, 0.0), 8)
                for idx, pitch in enumerate(chord):
                    rhodes.note(t0 + idx * 14, int(3.75 * TPQ), pitch, human_vel(ep_vel, 4))

            # --- Celesta sparkles in A' and C ---
            if section in (1, 3):
                top = chord[-1] + 12
                mid = chord[1] + 12
                celesta.note(human_tick(beat_tick(abs_bar, 0.5, swing), 6), int(0.45 * TPQ), mid, human_vel(64, 5))
                celesta.note(human_tick(beat_tick(abs_bar, 2.5, swing), 6), int(0.65 * TPQ), top, human_vel(70, 5))
                if bar % 2 == 1:
                    celesta.note(human_tick(beat_tick(abs_bar, 3.5, swing), 6), int(0.45 * TPQ), chord[2] + 12, human_vel(62, 5))

            # --- Kalimba watery arpeggio ripples in A' and B ---
            if section in (1, 2):
                arp = [chord[0] + 12, chord[1] + 12, chord[2] + 12, chord[3] + 12]
                for step_i, b_pos in enumerate([0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]):
                    if step_i % 2 == 1 or section == 2:
                        pitch = arp[step_i % len(arp)]
                        kalimba.note(
                            human_tick(beat_tick(abs_bar, b_pos, swing), 7),
                            int(0.4 * TPQ),
                            pitch,
                            human_vel(54 + (6 if step_i % 4 == 0 else 0), 5),
                        )

            # --- Pizzicato frog-hops in B and C ---
            if section in (2, 3):
                # Cute staccato two-note frog hop on offbeats!
                hop1 = chord[1] + 12
                hop2 = chord[2] + 12
                pizz.note(human_tick(beat_tick(abs_bar, 1.0), 6), int(0.22 * TPQ), hop1, human_vel(76, 5))
                pizz.note(human_tick(beat_tick(abs_bar, 1.5, swing), 6), int(0.22 * TPQ), hop2, human_vel(82, 5))
                pizz.note(human_tick(beat_tick(abs_bar, 3.0), 6), int(0.22 * TPQ), hop1, human_vel(74, 5))

            # --- Light Cozy Percussion (GM Ch 10) ---
            # 36=Kick, 37=SideStick/Rim, 42=Closed HH, 69=Cabasa, 70=Maracas, 76=Hi Woodblock, 77=Lo Woodblock
            # Soft kick on 0 and 2.5
            drums.note(human_tick(beat_tick(abs_bar, 0.0), 4), 120, 36, human_vel(68, 4))
            if section != 2:
                drums.note(human_tick(beat_tick(abs_bar, 2.5, swing), 5), 120, 36, human_vel(56, 4))

            # Cozy rimshot / side-stick on 1 and 3
            drums.note(human_tick(beat_tick(abs_bar, 1.0), 5), 100, 37, human_vel(58, 5))
            drums.note(human_tick(beat_tick(abs_bar, 3.0), 5), 100, 37, human_vel(60, 5))

            # Soft shaker (maracas/cabasa) on eighths
            for eighth in range(8):
                b = eighth * 0.5
                v = 48 if eighth % 2 == 0 else 34
                drums.note(human_tick(beat_tick(abs_bar, b, swing), 6), 80, 70, human_vel(v, 4))

            # Playful frog-like woodblock pops every other bar!
            if bar % 2 == 1:
                drums.note(human_tick(beat_tick(abs_bar, 1.5, swing), 5), 90, 77, human_vel(62, 5))
                drums.note(human_tick(beat_tick(abs_bar, 3.5, swing), 5), 90, 76, human_vel(66, 5))

    # Add a tiny silent marker at the exact end of Pass 2 + 2 bars tail so FluidSynth renders full tail
    end_tick = beat_tick(PASSES * BARS + 2, 0.0)
    marimba.add_meta(end_tick, 0x01, b"END")

    tracks = [marimba, guitar, bass, rhodes, celesta, flute, pizz, kalimba, drums]
    write_midi(output_midi, tracks, BPM)
    loop_sec = BARS * 4 * 60.0 / BPM
    print(f"Wrote {output_midi} ({BARS} bars x {PASSES} passes @ {BPM} BPM, loop = {loop_sec:.6f}s)")


if __name__ == "__main__":
    out = Path(__file__).parent / "bgm_mochi_v2.mid"
    compose(out)
