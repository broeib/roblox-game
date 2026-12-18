#!/usr/bin/env python3
"""
Mochi Frogs Soundtrack Vol. 2 — 6 brand-new seamless 32-bar BGM tracks (2 more per area):
  Pond C   ("Mochi Picnic")    — C Major, 124 BPM (Piano, Accordion, Pizzicato, Glockenspiel)
  Pond D   ("Clover Breeze")   — D Major, 106 BPM (Steel Guitar, Recorder, Marimba, Harmonica)
  Marsh C  ("Lantern Swamp")   — E Dorian, 104 BPM (Muted Trumpet, EP, Fretless Bass, Vibraphone, Congas)
  Marsh D  ("Dewdrop Hollow")  — G Dorian, 86 BPM (Shakuhachi, Koto, Harp, Celesta, Warm Pad)
  Lagoon C ("Aurora Tide")     — Db Major, 92 BPM (DX7 EP, Crystal Bells, Harp, Flute, Warm Strings)
  Lagoon D ("Midnight Lotus")  — Bb Major / Gm9, 78 BPM (Music Box, Piano, Cello, Oboe, Harp, Choir)

Each track renders 2 full passes (64 bars) so FluidSynth reverb/note tails
from Pass 1 wrap seamlessly into Pass 2.
"""

from __future__ import annotations

import random
from pathlib import Path

from compose_bgm import TPQ, MidiTrack, beat_tick, n, write_midi

BARS = 32
PASSES = 2


# ===========================================================================
# 1. POND C ("Mochi Picnic") — C Major, 124 BPM, bouncy Nintendo ragtime-pop
# ===========================================================================
POND_C_BPM = 124
POND_C_CHORDS: list[tuple[int, list[int]]] = [
    (n("C2"), [n("C4"), n("E4"), n("G4"), n("B4")]),   # Cmaj7
    (n("A2"), [n("C4"), n("E4"), n("G4"), n("A4")]),   # Am7
    (n("D2"), [n("C4"), n("D4"), n("F4"), n("A4")]),   # Dm7
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("A4")]),   # G9
    (n("E2"), [n("B3"), n("D4"), n("E4"), n("G4")]),   # Em7
    (n("A2"), [n("C#4"), n("E4"), n("G4"), n("A4")]),  # A7 (bouncy ragtime lift!)
    (n("D2"), [n("C4"), n("D4"), n("F4"), n("A4")]),   # Dm7
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("G4")]),   # G7

    (n("C2"), [n("C4"), n("E4"), n("G4"), n("B4")]),   # Cmaj7
    (n("A2"), [n("C4"), n("E4"), n("G4"), n("A4")]),   # Am7
    (n("F2"), [n("C4"), n("E4"), n("F4"), n("A4")]),   # Fmaj7
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("A4")]),   # G9
    (n("E2"), [n("B3"), n("D4"), n("E4"), n("G4")]),   # Em7
    (n("A2"), [n("C#4"), n("E4"), n("G4"), n("A4")]),  # A7
    (n("D2"), [n("C4"), n("D4"), n("F4"), n("A4")]),   # Dm7
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("A4")]),   # G9

    # Section B (16-23): Breezy accordion picnic bridge
    (n("F2"), [n("C4"), n("E4"), n("F4"), n("A4")]),   # Fmaj7
    (n("E2"), [n("B3"), n("D4"), n("E4"), n("G4")]),   # Em7
    (n("D2"), [n("C4"), n("D4"), n("F4"), n("A4")]),   # Dm7
    (n("C2"), [n("C4"), n("E4"), n("G4"), n("B4")]),   # Cmaj7
    (n("F2"), [n("C4"), n("E4"), n("F4"), n("A4")]),   # Fmaj7
    (n("D2"), [n("C4"), n("D4"), n("F#4"), n("A4")]),  # D7 (bright lift!)
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("A4")]),   # G9
    (n("G2"), [n("C4"), n("D4"), n("F4"), n("A4")]),   # G9sus4

    # Section C (24-31): Joyful picnic chorus
    (n("C2"), [n("C4"), n("E4"), n("G4"), n("B4")]),
    (n("A2"), [n("C4"), n("E4"), n("G4"), n("A4")]),
    (n("F2"), [n("C4"), n("E4"), n("F4"), n("A4")]),
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("A4")]),
    (n("E2"), [n("B3"), n("D4"), n("E4"), n("G4")]),
    (n("A2"), [n("C4"), n("E4"), n("G4"), n("A4")]),
    (n("D2"), [n("C4"), n("D4"), n("F4"), n("A4")]),
    (n("G2"), [n("B3"), n("D4"), n("F4"), n("A4")]),
]

POND_C_PIANO_MELODY: list[tuple[int, float, float, str, int]] = [
    (0, 0.0, 0.45, "E5", 88), (0, 0.5, 0.45, "G5", 92), (0, 1.0, 0.75, "C6", 96), (0, 2.0, 0.45, "B5", 86), (0, 2.5, 0.45, "A5", 84), (0, 3.0, 0.75, "G5", 88),
    (1, 0.0, 0.45, "E5", 86), (1, 0.5, 0.45, "G5", 88), (1, 1.0, 0.85, "A5", 92), (1, 2.5, 0.45, "G5", 82), (1, 3.0, 0.75, "E5", 84),
    (2, 0.0, 0.45, "F5", 88), (2, 0.5, 0.45, "E5", 82), (2, 1.0, 0.45, "D5", 84), (2, 1.5, 0.45, "F5", 88), (2, 2.0, 0.85, "A5", 92), (2, 3.0, 0.75, "G5", 84),
    (3, 0.0, 0.85, "F5", 86), (3, 1.0, 0.45, "E5", 82), (3, 1.5, 0.85, "D5", 84), (3, 3.0, 0.45, "D5", 78), (3, 3.5, 0.45, "E5", 84),
    (4, 0.0, 0.45, "E5", 86), (4, 0.5, 0.45, "G5", 90), (4, 1.0, 0.75, "B5", 94), (4, 2.0, 0.45, "A5", 88), (4, 2.5, 0.45, "G5", 86), (4, 3.0, 0.75, "E5", 86),
    (5, 0.0, 0.85, "G5", 90), (5, 1.0, 0.45, "F5", 84), (5, 1.5, 0.45, "E5", 86), (5, 2.0, 1.10, "C#5", 86),
    (6, 0.0, 0.45, "D5", 86), (6, 0.5, 0.45, "E5", 88), (6, 1.0, 0.45, "F5", 90), (6, 1.5, 0.45, "A5", 94), (6, 2.0, 0.85, "G5", 90), (6, 3.0, 0.75, "F5", 86),
    (7, 0.0, 1.30, "E5", 88), (7, 1.5, 0.85, "D5", 82), (7, 3.0, 0.45, "D5", 78), (7, 3.5, 0.45, "E5", 84),

    (8, 0.0, 0.45, "E5", 90), (8, 0.5, 0.45, "G5", 94), (8, 1.0, 0.75, "C6", 98), (8, 2.0, 0.45, "D6", 96), (8, 2.5, 0.45, "C6", 92), (8, 3.0, 0.75, "B5", 92),
    (9, 0.0, 0.85, "A5", 92), (9, 1.0, 0.45, "G5", 86), (9, 1.5, 0.45, "E5", 84), (9, 2.0, 1.20, "C5", 86),
    (10, 0.0, 0.45, "F5", 90), (10, 0.5, 0.45, "A5", 94), (10, 1.0, 0.75, "C6", 96), (10, 2.0, 0.45, "B5", 88), (10, 2.5, 0.45, "A5", 86), (10, 3.0, 0.75, "G5", 88),
    (11, 0.0, 0.90, "A5", 92), (11, 1.0, 0.45, "G5", 86), (11, 1.5, 0.90, "F5", 88), (11, 3.0, 0.75, "D5", 82),
    (12, 0.0, 0.45, "E5", 88), (12, 0.5, 0.45, "G5", 92), (12, 1.0, 0.75, "B5", 94), (12, 2.0, 0.45, "C6", 96), (12, 2.5, 0.45, "B5", 90), (12, 3.0, 0.75, "G5", 88),
    (13, 0.0, 0.85, "A5", 92), (13, 1.0, 0.45, "G5", 86), (13, 1.5, 0.45, "E5", 84), (13, 2.0, 1.20, "C#5", 84),
    (14, 0.0, 0.45, "D5", 86), (14, 0.5, 0.45, "F5", 90), (14, 1.0, 0.75, "A5", 94), (14, 2.0, 0.85, "C6", 96), (14, 3.0, 0.75, "B5", 90),
    (15, 0.0, 1.40, "A5", 90), (15, 2.0, 1.40, "G5", 86),

    # Section B (16-23): Light piano offbeats while Accordion leads
    (16, 2.5, 0.45, "A4", 66), (16, 3.0, 0.45, "C5", 70),
    (17, 2.5, 0.45, "G4", 64), (17, 3.0, 0.45, "B4", 68),
    (18, 2.5, 0.45, "F4", 66), (18, 3.0, 0.45, "A4", 70),
    (19, 2.5, 0.45, "G4", 68), (19, 3.0, 0.75, "C5", 72),
    (20, 2.5, 0.45, "A4", 66), (20, 3.0, 0.45, "C5", 70),
    (21, 2.5, 0.45, "F#4", 66), (21, 3.0, 0.45, "A4", 70),
    (22, 2.5, 0.45, "B4", 70), (22, 3.0, 0.45, "D5", 74),
    (23, 2.0, 0.45, "G5", 74), (23, 2.5, 0.45, "F5", 76), (23, 3.0, 0.45, "E5", 80), (23, 3.5, 0.45, "D5", 84),

    # Section C (24-31)
    (24, 0.0, 0.45, "E5", 92), (24, 0.5, 0.45, "G5", 96), (24, 1.0, 0.75, "C6", 100), (24, 2.0, 0.45, "D6", 98), (24, 2.5, 0.45, "C6", 92), (24, 3.0, 0.75, "B5", 94),
    (25, 0.0, 0.85, "A5", 94), (25, 1.0, 0.45, "G5", 88), (25, 1.5, 0.45, "E5", 86), (25, 2.0, 1.20, "C5", 88),
    (26, 0.0, 0.45, "F5", 92), (26, 0.5, 0.45, "E5", 88), (26, 1.0, 0.45, "F5", 92), (26, 1.5, 0.45, "A5", 96), (26, 2.0, 0.85, "C6", 98), (26, 3.0, 0.75, "A5", 92),
    (27, 0.0, 0.85, "B5", 94), (27, 1.0, 0.45, "A5", 88), (27, 1.5, 0.90, "G5", 90), (27, 3.0, 0.75, "D5", 84),
    (28, 0.0, 0.45, "E5", 90), (28, 0.5, 0.45, "G5", 94), (28, 1.0, 0.75, "B5", 96), (28, 2.0, 0.45, "D6", 98), (28, 2.5, 0.45, "C6", 92), (28, 3.0, 0.75, "B5", 92),
    (29, 0.0, 0.85, "C6", 96), (29, 1.0, 0.45, "A5", 88), (29, 1.5, 0.45, "G5", 86), (29, 2.0, 1.20, "E5", 88),
    (30, 0.0, 0.45, "F5", 90), (30, 0.5, 0.45, "E5", 86), (30, 1.0, 0.45, "D5", 88), (30, 1.5, 0.45, "F5", 92), (30, 2.0, 0.85, "A5", 96), (30, 3.0, 0.75, "G5", 90),
    (31, 0.0, 1.20, "D5", 88), (31, 1.5, 0.80, "E5", 88), (31, 2.5, 0.45, "F5", 86), (31, 3.0, 0.45, "D5", 82), (31, 3.5, 0.45, "D5", 80),
]

POND_C_ACCORDION_MELODY: list[tuple[int, float, float, str, int]] = [
    (16, 0.0, 1.30, "A5", 74), (16, 1.5, 0.45, "C6", 78), (16, 2.0, 1.50, "E6", 80),
    (17, 0.0, 0.90, "D6", 76), (17, 1.0, 0.45, "B5", 72), (17, 1.5, 1.70, "G5", 74),
    (18, 0.0, 0.90, "A5", 74), (18, 1.0, 0.45, "C6", 78), (18, 1.5, 0.45, "D6", 80), (18, 2.0, 1.40, "C6", 78),
    (19, 0.0, 0.90, "B5", 76), (19, 1.0, 0.45, "A5", 72), (19, 1.5, 1.70, "G5", 74),
    (20, 0.0, 1.30, "A5", 76), (20, 1.5, 0.45, "C6", 80), (20, 2.0, 1.50, "E6", 82),
    (21, 0.0, 0.90, "D6", 78), (21, 1.0, 0.45, "C6", 76), (21, 1.5, 1.70, "A5", 78),
    (22, 0.0, 0.90, "B5", 78), (22, 1.0, 0.45, "A5", 76), (22, 1.5, 0.45, "G5", 74), (22, 2.0, 1.40, "F5", 76),
    (23, 0.0, 1.80, "G5", 76), (23, 2.0, 1.40, "E5", 72),
]


def compose_pond_c(path: Path) -> None:
    rng = random.Random(601)
    piano = MidiTrack("Grand Piano", 0, program=0)
    accordion = MidiTrack("Accordion", 1, program=21)
    pizz = MidiTrack("Pizzicato", 2, program=45)
    bass = MidiTrack("Acoustic Bass", 3, program=32)
    glock = MidiTrack("Glockenspiel", 4, program=9)
    drums = MidiTrack("Percussion", 9, program=None)

    for t, v, pan, r, c in [
        (piano, 96, 58, 42, 10), (accordion, 74, 74, 48, 14),
        (pizz, 78, 38, 40, 8), (bass, 98, 64, 18, 0),
        (glock, 64, 92, 62, 16), (drums, 74, 64, 28, 0),
    ]:
        t.cc(0, 7, v); t.cc(0, 10, pan); t.cc(0, 91, r); t.cc(0, 93, c)

    sw = 0.05
    ht = lambda t, s=7: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=5: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, nm, vel in POND_C_PIANO_MELODY:
            piano.note(ht(beat_tick(off + bar, beat, sw)), int(dur * TPQ), n(nm), hv(vel))
        for bar, beat, dur, nm, vel in POND_C_ACCORDION_MELODY:
            accordion.note(ht(beat_tick(off + bar, beat, sw), 9), int(dur * TPQ), n(nm), hv(vel, 4))

        for bar in range(BARS):
            ab = off + bar
            root, chord = POND_C_CHORDS[bar]
            sec = bar // 8
            # Stride/ragtime piano left-hand offbeat chords
            for b_pos in (1.0, 3.0):
                for pitch in chord[:3]:
                    piano.note(ht(beat_tick(ab, b_pos), 6), int(0.45 * TPQ), pitch - 12, hv(66, 4))
            # Bouncy bass
            fifth = root + 7 if (root + 7) <= n("D3") else root - 5
            bass.note(ht(beat_tick(ab, 0.0), 5), int(0.9 * TPQ), root, hv(88, 4))
            bass.note(ht(beat_tick(ab, 2.0), 5), int(0.9 * TPQ), fifth, hv(82, 4))
            if bar % 2 == 1:
                bass.note(ht(beat_tick(ab, 3.5, sw), 6), int(0.4 * TPQ), root + 12, hv(74, 4))
            # Pizzicato hops
            if sec in (0, 1, 3):
                pizz.note(ht(beat_tick(ab, 0.5, sw)), int(0.25 * TPQ), chord[1], hv(74, 5))
                pizz.note(ht(beat_tick(ab, 2.5, sw)), int(0.25 * TPQ), chord[2], hv(78, 5))
            # Glockenspiel sparkles in A' and C
            if sec in (1, 3):
                glock.note(ht(beat_tick(ab, 1.0)), int(0.5 * TPQ), chord[3] + 12, hv(66, 5))
            # Crisp picnic percussion
            drums.note(ht(beat_tick(ab, 0.0), 4), 120, 36, hv(68, 4))
            drums.note(ht(beat_tick(ab, 1.0), 5), 100, 37, hv(60, 4))
            drums.note(ht(beat_tick(ab, 2.0), 4), 120, 36, hv(60, 4))
            drums.note(ht(beat_tick(ab, 3.0), 5), 100, 37, hv(62, 4))
            for e in range(8):
                drums.note(ht(beat_tick(ab, e * 0.5, sw), 6), 80, 70, hv(46 if e % 2 == 0 else 32, 4))
            if bar % 2 == 1:
                drums.note(ht(beat_tick(ab, 1.5, sw), 5), 90, 77, hv(60, 5))
                drums.note(ht(beat_tick(ab, 3.5, sw), 5), 90, 76, hv(64, 5))

    piano.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(path, [piano, accordion, pizz, bass, glock, drums], POND_C_BPM)
    print(f"Wrote {path} (loop = {BARS * 4 * 60.0 / POND_C_BPM:.6f}s)")


# ===========================================================================
# 2. POND D ("Clover Breeze") — D Major, 106 BPM, sunny afternoon Stardew folk
# ===========================================================================
POND_D_BPM = 106
POND_D_CHORDS: list[tuple[int, list[int]]] = [
    (n("D2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),  # Dmaj7
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("B3")]),   # Bm7
    (n("G2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),   # Gmaj7
    (n("A2"), [n("E3"), n("G3"), n("B3"), n("C#4")]),   # A9
    (n("D2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),
    (n("F#2"), [n("E3"), n("F#3"), n("A3"), n("C#4")]), # F#m7
    (n("G2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("A2"), [n("E3"), n("G3"), n("A3"), n("C#4")]),

    (n("D2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("B3")]),
    (n("E2"), [n("D3"), n("E3"), n("G3"), n("B3")]),    # Em7
    (n("A2"), [n("E3"), n("G3"), n("B3"), n("C#4")]),
    (n("F#2"), [n("E3"), n("F#3"), n("A3"), n("C#4")]),
    (n("B2"), [n("D#3"), n("F#3"), n("A3"), n("B3")]),  # B7 (warm folk lift)
    (n("E2"), [n("D3"), n("E3"), n("G3"), n("B3")]),
    (n("A2"), [n("E3"), n("G3"), n("B3"), n("C#4")]),

    # Section B (16-23)
    (n("G2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("F#2"), [n("E3"), n("F#3"), n("A3"), n("C#4")]),
    (n("E2"), [n("D3"), n("E3"), n("G3"), n("B3")]),
    (n("D2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),
    (n("G2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("F#2"), [n("E3"), n("F#3"), n("A3"), n("C#4")]),
    (n("E2"), [n("D3"), n("E3"), n("G3"), n("B3")]),
    (n("A2"), [n("D3"), n("G3"), n("A3"), n("B3")]),    # A9sus4

    # Section C (24-31)
    (n("D2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("B3")]),
    (n("G2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("A2"), [n("E3"), n("G3"), n("B3"), n("C#4")]),
    (n("F#2"), [n("E3"), n("F#3"), n("A3"), n("C#4")]),
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("B3")]),
    (n("E2"), [n("D3"), n("E3"), n("G3"), n("B3")]),
    (n("A2"), [n("E3"), n("G3"), n("B3"), n("C#4")]),
]

POND_D_MELODY: list[tuple[int, float, float, str, int]] = [
    (0, 0.0, 0.75, "F#5", 82), (0, 1.0, 0.45, "A5", 86), (0, 1.5, 0.90, "D6", 90), (0, 3.0, 0.75, "C#6", 84),
    (1, 0.0, 0.90, "B5", 86), (1, 1.5, 0.45, "A5", 80), (1, 2.0, 1.40, "F#5", 82),
    (2, 0.0, 0.75, "G5", 84), (2, 1.0, 0.45, "F#5", 80), (2, 1.5, 0.90, "E5", 84), (2, 3.0, 0.75, "D5", 80),
    (3, 0.0, 1.40, "E5", 84), (3, 2.0, 1.20, "A5", 84),
    (4, 0.0, 0.75, "F#5", 84), (4, 1.0, 0.45, "A5", 88), (4, 1.5, 0.90, "D6", 92), (4, 3.0, 0.75, "E6", 90),
    (5, 0.0, 0.90, "C#6", 88), (5, 1.5, 0.45, "B5", 84), (5, 2.0, 1.40, "A5", 86),
    (6, 0.0, 0.75, "B5", 88), (6, 1.0, 0.45, "A5", 84), (6, 1.5, 0.90, "G5", 86), (6, 3.0, 0.75, "F#5", 82),
    (7, 0.0, 1.80, "E5", 84), (7, 2.5, 0.90, "A4", 78),

    (8, 0.0, 0.75, "F#5", 84), (8, 1.0, 0.45, "A5", 88), (8, 1.5, 0.90, "D6", 92), (8, 3.0, 0.75, "C#6", 86),
    (9, 0.0, 0.90, "B5", 88), (9, 1.5, 0.45, "A5", 82), (9, 2.0, 1.40, "F#5", 84),
    (10, 0.0, 0.75, "G5", 86), (10, 1.0, 0.45, "B5", 90), (10, 1.5, 0.90, "D6", 92), (10, 3.0, 0.75, "B5", 86),
    (11, 0.0, 1.40, "C#6", 88), (11, 2.0, 1.30, "A5", 84),
    (12, 0.0, 0.75, "A5", 86), (12, 1.0, 0.45, "B5", 88), (12, 1.5, 0.90, "C#6", 92), (12, 3.0, 0.75, "A5", 86),
    (13, 0.0, 0.90, "B5", 90), (13, 1.5, 0.45, "A5", 84), (13, 2.0, 1.40, "F#5", 84),
    (14, 0.0, 0.75, "G5", 86), (14, 1.0, 0.45, "A5", 88), (14, 1.5, 0.90, "B5", 90), (14, 3.0, 0.75, "G5", 84),
    (15, 0.0, 2.40, "A5", 86),

    # Section B (16-23): Gentle marimba rests while Harmonica leads
    (16, 2.5, 0.75, "B4", 62), (17, 2.5, 0.75, "A4", 60), (18, 2.5, 0.75, "G4", 62), (19, 2.5, 0.75, "F#4", 60),
    (20, 2.5, 0.75, "B4", 64), (21, 2.5, 0.75, "A4", 62), (22, 2.5, 0.75, "G4", 64), (23, 2.0, 0.75, "A4", 66), (23, 3.0, 0.75, "E4", 66),

    # Section C (24-31)
    (24, 0.0, 0.75, "F#5", 86), (24, 1.0, 0.45, "A5", 90), (24, 1.5, 0.90, "D6", 94), (24, 3.0, 0.75, "E6", 92),
    (25, 0.0, 0.90, "D6", 90), (25, 1.5, 0.45, "B5", 84), (25, 2.0, 1.40, "A5", 86),
    (26, 0.0, 0.75, "B5", 88), (26, 1.0, 0.45, "A5", 86), (26, 1.5, 0.90, "G5", 88), (26, 3.0, 0.75, "F#5", 84),
    (27, 0.0, 1.40, "E5", 86), (27, 2.0, 1.30, "A5", 86),
    (28, 0.0, 0.75, "A5", 88), (28, 1.0, 0.45, "C#6", 92), (28, 1.5, 0.90, "E6", 94), (28, 3.0, 0.75, "C#6", 88),
    (29, 0.0, 0.90, "D6", 92), (29, 1.5, 0.45, "B5", 86), (29, 2.0, 1.40, "F#5", 86),
    (30, 0.0, 0.75, "G5", 88), (30, 1.0, 0.45, "A5", 88), (30, 1.5, 0.90, "B5", 92), (30, 3.0, 0.75, "G5", 86),
    (31, 0.0, 1.80, "A5", 88), (31, 2.5, 0.90, "E5", 80),
]

POND_D_HARMONICA: list[tuple[int, float, float, str, int]] = [
    (16, 0.0, 1.40, "B4", 72), (16, 1.5, 0.45, "D5", 76), (16, 2.0, 1.50, "G5", 78),
    (17, 0.0, 0.90, "F#5", 74), (17, 1.0, 0.45, "D5", 70), (17, 1.5, 1.70, "C#5", 72),
    (18, 0.0, 0.90, "B4", 72), (18, 1.0, 0.45, "D5", 74), (18, 1.5, 1.60, "E5", 76),
    (19, 0.0, 2.60, "D5", 74),
    (20, 0.0, 1.40, "B4", 74), (20, 1.5, 0.45, "D5", 78), (20, 2.0, 1.50, "G5", 80),
    (21, 0.0, 0.90, "F#5", 76), (21, 1.0, 0.45, "G5", 78), (21, 1.5, 1.70, "A5", 80),
    (22, 0.0, 0.90, "G5", 76), (22, 1.0, 0.45, "F#5", 74), (22, 1.5, 1.60, "E5", 74),
    (23, 0.0, 2.40, "E5", 74),
]


def compose_pond_d(path: Path) -> None:
    rng = random.Random(602)
    recorder = MidiTrack("Recorder", 0, program=74)
    steel_gtr = MidiTrack("Steel Guitar", 1, program=25)
    marimba = MidiTrack("Marimba", 2, program=12)
    harmonica = MidiTrack("Harmonica", 3, program=22)
    bass = MidiTrack("Acoustic Bass", 4, program=32)
    drums = MidiTrack("Percussion", 9, program=None)

    for t, v, pan, r, c in [
        (recorder, 76, 62, 56, 12), (steel_gtr, 80, 38, 46, 14),
        (marimba, 84, 82, 48, 10), (harmonica, 72, 68, 60, 16),
        (bass, 94, 64, 18, 0), (drums, 68, 64, 30, 0),
    ]:
        t.cc(0, 7, v); t.cc(0, 10, pan); t.cc(0, 91, r); t.cc(0, 93, c)

    sw = 0.035
    ht = lambda t, s=8: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=4: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, nm, vel in POND_D_MELODY:
            # Recorder plays A' and C, Marimba plays A and doubles softly in C
            sec = bar // 8
            if sec in (0, 2, 3):
                marimba.note(ht(beat_tick(off + bar, beat, sw)), int(dur * TPQ), n(nm) - 12, hv(vel))
            if sec in (1, 3):
                recorder.note(ht(beat_tick(off + bar, beat, sw), 9), int(dur * TPQ), n(nm), hv(vel - 8))
        for bar, beat, dur, nm, vel in POND_D_HARMONICA:
            harmonica.note(ht(beat_tick(off + bar, beat, sw), 10), int(dur * TPQ), n(nm), hv(vel))

        for bar in range(BARS):
            ab = off + bar
            root, chord = POND_D_CHORDS[bar]
            # Warm fingerpicked steel guitar arpeggio
            arp = [root + 12, chord[1], chord[2], chord[3], chord[2], chord[1], chord[2], chord[3]]
            for i, pitch in enumerate(arp):
                steel_gtr.note(ht(beat_tick(ab, i * 0.5, sw), 6), int(0.65 * TPQ), pitch, hv(64 if i % 4 == 0 else 54))
            fifth = root + 7 if (root + 7) <= n("D3") else root - 5
            bass.note(ht(beat_tick(ab, 0.0), 5), int(1.6 * TPQ), root, hv(84))
            bass.note(ht(beat_tick(ab, 2.0), 5), int(1.5 * TPQ), fifth, hv(76))
            # Soft folk brush groove
            drums.note(ht(beat_tick(ab, 0.0), 4), 120, 36, hv(62))
            drums.note(ht(beat_tick(ab, 1.0), 5), 100, 37, hv(52))
            drums.note(ht(beat_tick(ab, 3.0), 5), 100, 37, hv(54))
            for e in range(8):
                drums.note(ht(beat_tick(ab, e * 0.5, sw), 6), 80, 70, hv(42 if e % 2 == 0 else 28))

    recorder.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(path, [recorder, steel_gtr, marimba, harmonica, bass, drums], POND_D_BPM)
    print(f"Wrote {path} (loop = {BARS * 4 * 60.0 / POND_D_BPM:.6f}s)")


# ===========================================================================
# 3. MARSH C ("Lantern Swamp") — E Dorian, 104 BPM, groovy muted-trumpet jazz
# ===========================================================================
MARSH_C_BPM = 104
MARSH_C_CHORDS: list[tuple[int, list[int]]] = [
    (n("E2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),   # Em9
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),   # A9
    (n("E2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("D4")]),   # A11
    (n("D2"), [n("C#3"), n("F#3"), n("A3"), n("E4")]),  # Dmaj9
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),  # Bm9
    (n("C2"), [n("E3"), n("G3"), n("B3"), n("D4")]),    # Cmaj9
    (n("B2"), [n("D#3"), n("F#3"), n("A3"), n("C#4")]), # B9

    (n("E2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),
    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),   # Gmaj9
    (n("F#2"), [n("E3"), n("A3"), n("C#4"), n("E4")]),  # F#m7
    (n("E2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),
    (n("D2"), [n("C#3"), n("F#3"), n("A3"), n("E4")]),
    (n("B2"), [n("D#3"), n("F#3"), n("A3"), n("C#4")]),

    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),
    (n("F#2"), [n("E3"), n("A3"), n("C#4"), n("E4")]),
    (n("E2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("D2"), [n("C#3"), n("F#3"), n("A3"), n("E4")]),
    (n("C2"), [n("E3"), n("G3"), n("B3"), n("D4")]),
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),
    (n("B2"), [n("E3"), n("F#3"), n("A3"), n("C#4")]),  # B9sus4

    (n("E2"), [n("D3"), n("F#3"), n("G3"), n("B3")]),
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),
    (n("D2"), [n("C#3"), n("F#3"), n("A3"), n("E4")]),
    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),
    (n("F#2"), [n("E3"), n("A3"), n("C#4"), n("E4")]),
    (n("B2"), [n("D3"), n("F#3"), n("A3"), n("C#4")]),
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),
    (n("B2"), [n("D#3"), n("F#3"), n("A3"), n("C#4")]),
]

MARSH_C_TRUMPET: list[tuple[int, float, float, str, int]] = [
    # Cool muted trumpet noir-cozy marsh groove
    (0, 0.5, 0.45, "B4", 78), (0, 1.0, 0.75, "D5", 82), (0, 2.0, 0.90, "F#5", 86), (0, 3.0, 0.75, "E5", 80),
    (1, 0.0, 0.90, "C#5", 82), (1, 1.5, 0.45, "B4", 76), (1, 2.0, 1.40, "A4", 78),
    (2, 0.0, 0.45, "G4", 76), (2, 0.5, 0.45, "B4", 80), (2, 1.0, 0.75, "D5", 84), (2, 2.5, 0.45, "E5", 82), (2, 3.0, 0.75, "D5", 80),
    (3, 0.0, 1.40, "C#5", 82), (3, 2.0, 1.20, "B4", 78),
    (4, 0.0, 0.75, "A4", 80), (4, 1.0, 0.45, "C#5", 84), (4, 1.5, 0.90, "E5", 86), (4, 3.0, 0.75, "D5", 80),
    (5, 0.0, 1.30, "C#5", 82), (5, 2.0, 1.20, "B4", 78),
    (6, 0.0, 0.75, "B4", 80), (6, 1.0, 0.45, "D5", 84), (6, 1.5, 0.90, "E5", 86), (6, 3.0, 0.75, "D5", 80),
    (7, 0.0, 1.40, "D#5", 84), (7, 2.0, 1.20, "B4", 78),

    (8, 0.5, 0.45, "B4", 80), (8, 1.0, 0.75, "D5", 84), (8, 2.0, 0.90, "G5", 88), (8, 3.0, 0.75, "F#5", 84),
    (9, 0.0, 0.90, "E5", 84), (9, 1.5, 0.45, "C#5", 78), (9, 2.0, 1.40, "A4", 78),
    (10, 0.0, 0.75, "B4", 82), (10, 1.0, 0.45, "D5", 86), (10, 1.5, 0.90, "F#5", 88), (10, 3.0, 0.75, "D5", 82),
    (11, 0.0, 1.40, "E5", 84), (11, 2.0, 1.30, "C#5", 80),
    (12, 0.0, 0.75, "D5", 82), (12, 1.0, 0.45, "E5", 84), (12, 1.5, 0.90, "F#5", 86), (12, 3.0, 0.75, "E5", 82),
    (13, 0.0, 1.40, "C#5", 82), (13, 2.0, 1.30, "B4", 78),
    (14, 0.0, 1.40, "A4", 80), (14, 2.0, 1.40, "C#5", 82),
    (15, 0.0, 1.80, "D#5", 82), (15, 2.5, 0.90, "B4", 76),

    # Section C (24-31)
    (24, 0.5, 0.45, "B4", 82), (24, 1.0, 0.75, "D5", 86), (24, 2.0, 0.90, "F#5", 88), (24, 3.0, 0.75, "E5", 84),
    (25, 0.0, 0.90, "C#5", 84), (25, 1.5, 0.45, "E5", 84), (25, 2.0, 1.40, "G5", 88),
    (26, 0.0, 0.90, "F#5", 86), (26, 1.5, 0.45, "E5", 82), (26, 2.0, 1.40, "D5", 84),
    (27, 0.0, 0.75, "B4", 82), (27, 1.0, 0.45, "D5", 86), (27, 1.5, 1.30, "F#5", 88),
    (28, 0.0, 0.90, "E5", 86), (28, 1.5, 0.45, "C#5", 80), (28, 2.0, 1.40, "A4", 80),
    (29, 0.0, 0.90, "B4", 82), (29, 1.5, 0.45, "D5", 84), (29, 2.0, 1.40, "F#5", 86),
    (30, 0.0, 0.90, "E5", 84), (30, 1.5, 0.45, "C#5", 80), (30, 2.0, 1.40, "B4", 82),
    (31, 0.0, 1.60, "D#5", 84), (31, 2.0, 1.20, "B4", 78),
]

MARSH_C_VIBE_B: list[tuple[int, float, float, str, int]] = [
    # Section B (16-23): Shimmering vibraphone solo
    (16, 0.0, 0.90, "F#5", 84), (16, 1.0, 0.45, "A5", 88), (16, 1.5, 1.40, "B5", 90),
    (17, 0.0, 0.90, "A5", 86), (17, 1.0, 0.45, "F#5", 82), (17, 1.5, 1.60, "E5", 84),
    (18, 0.0, 0.90, "D5", 82), (18, 1.0, 0.45, "F#5", 86), (18, 1.5, 1.50, "G5", 88),
    (19, 0.0, 1.40, "F#5", 84), (19, 2.0, 1.40, "E5", 80),
    (20, 0.0, 0.90, "E5", 84), (20, 1.0, 0.45, "G5", 88), (20, 1.5, 1.50, "B5", 90),
    (21, 0.0, 0.90, "A5", 86), (21, 1.0, 0.45, "F#5", 82), (21, 1.5, 1.60, "D5", 82),
    (22, 0.0, 0.90, "E5", 84), (22, 1.0, 0.45, "G5", 88), (22, 1.5, 1.50, "A5", 88),
    (23, 0.0, 2.40, "F#5", 84),
]


def compose_marsh_c(path: Path) -> None:
    rng = random.Random(603)
    trumpet = MidiTrack("Muted Trumpet", 0, program=59)
    vibe = MidiTrack("Vibraphone", 1, program=11)
    ep = MidiTrack("Electric Piano 2", 2, program=5)
    bass = MidiTrack("Fretless Bass", 3, program=35)
    kalimba = MidiTrack("Kalimba", 4, program=108)
    drums = MidiTrack("Percussion", 9, program=None)

    for t, v, pan, r, c in [
        (trumpet, 84, 60, 54, 12), (vibe, 88, 76, 58, 18),
        (ep, 74, 42, 56, 26), (bass, 98, 64, 20, 0),
        (kalimba, 62, 92, 62, 18), (drums, 74, 64, 32, 0),
    ]:
        t.cc(0, 7, v); t.cc(0, 10, pan); t.cc(0, 91, r); t.cc(0, 93, c)

    sw = 0.06
    ht = lambda t, s=8: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=5: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, nm, vel in MARSH_C_TRUMPET:
            trumpet.note(ht(beat_tick(off + bar, beat, sw), 9), int(dur * TPQ), n(nm), hv(vel, 4))
        for bar, beat, dur, nm, vel in MARSH_C_VIBE_B:
            vibe.note(ht(beat_tick(off + bar, beat, sw)), int(dur * TPQ), n(nm), hv(vel, 4))

        for bar in range(BARS):
            ab = off + bar
            root, chord = MARSH_C_CHORDS[bar]
            sec = bar // 8
            # Syncopated jazzy EP comping
            for pb, pd, pv in [(0.0, 1.4, 66), (1.5, 0.8, 56), (2.5, 1.2, 62)]:
                t0 = ht(beat_tick(ab, pb, sw))
                for i, pitch in enumerate(chord):
                    ep.note(t0 + i * 10, int(pd * TPQ), pitch, hv(pv, 4))
            # Funky smooth fretless bass
            fifth = root + 7 if (root + 7) <= n("E3") else root - 5
            bass.note(ht(beat_tick(ab, 0.0), 5), int(1.3 * TPQ), root, hv(88, 4))
            bass.note(ht(beat_tick(ab, 1.5, sw), 6), int(0.45 * TPQ), root + 12, hv(74, 4))
            bass.note(ht(beat_tick(ab, 2.0), 5), int(1.1 * TPQ), fifth, hv(82, 4))
            bass.note(ht(beat_tick(ab, 3.5, sw), 6), int(0.45 * TPQ), root + 10, hv(72, 4))
            if sec in (1, 3):
                for i, bp in enumerate([0.5, 1.5, 2.5, 3.5]):
                    kalimba.note(ht(beat_tick(ab, bp, sw)), int(0.4 * TPQ), chord[i % 4] + 12, hv(58, 5))
            # Groovy swamp percussion
            drums.note(ht(beat_tick(ab, 0.0), 4), 120, 36, hv(68, 4))
            drums.note(ht(beat_tick(ab, 2.5, sw), 5), 120, 36, hv(56, 4))
            drums.note(ht(beat_tick(ab, 1.0), 5), 100, 37, hv(58, 4))
            drums.note(ht(beat_tick(ab, 3.0), 5), 100, 64, hv(64, 5))
            drums.note(ht(beat_tick(ab, 3.5, sw), 6), 100, 63, hv(60, 5))
            for e in range(8):
                drums.note(ht(beat_tick(ab, e * 0.5, sw), 6), 80, 69, hv(44 if e % 2 == 0 else 28, 4))

    trumpet.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(path, [trumpet, vibe, ep, bass, kalimba, drums], MARSH_C_BPM)
    print(f"Wrote {path} (loop = {BARS * 4 * 60.0 / MARSH_C_BPM:.6f}s)")


# ===========================================================================
# 4. MARSH D ("Dewdrop Hollow") — G Dorian, 86 BPM, serene mossy zen hollow
# ===========================================================================
MARSH_D_BPM = 86
MARSH_D_CHORDS: list[tuple[int, list[int]]] = [
    (n("G2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),   # Gm9
    (n("C2"), [n("E3"), n("G3"), n("Bb3"), n("D4")]),   # C9
    (n("G2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("C2"), [n("E3"), n("G3"), n("A3"), n("D4")]),    # C13
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),    # Fmaj9
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),    # Dm9
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),  # Ebmaj9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),   # D9

    (n("G2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("C2"), [n("E3"), n("G3"), n("Bb3"), n("D4")]),
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),   # Bbmaj9
    (n("A2"), [n("G3"), n("C4"), n("E4"), n("G4")]),    # Am7
    (n("G2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("C2"), [n("E3"), n("G3"), n("Bb3"), n("D4")]),
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),

    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),
    (n("A2"), [n("G3"), n("C4"), n("E4"), n("G4")]),
    (n("G2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),
    (n("C2"), [n("E3"), n("G3"), n("Bb3"), n("D4")]),
    (n("D2"), [n("G3"), n("A3"), n("C4"), n("E4")]),

    (n("G2"), [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("C2"), [n("E3"), n("G3"), n("Bb3"), n("D4")]),
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),
    (n("A2"), [n("G3"), n("C4"), n("E4"), n("G4")]),
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),
    (n("C2"), [n("E3"), n("G3"), n("Bb3"), n("D4")]),
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),
]

MARSH_D_FLUTE: list[tuple[int, float, float, str, int]] = [
    (0, 0.0, 1.40, "D5", 76), (0, 1.5, 0.45, "F5", 80), (0, 2.0, 1.60, "A5", 82),
    (1, 0.0, 1.40, "G5", 78), (1, 1.5, 0.45, "E5", 74), (1, 2.0, 1.60, "D5", 76),
    (2, 0.0, 0.90, "C5", 76), (2, 1.0, 0.45, "D5", 78), (2, 1.5, 1.80, "F5", 80),
    (3, 0.0, 2.60, "E5", 76),
    (4, 0.0, 1.40, "E5", 78), (4, 1.5, 0.45, "G5", 80), (4, 2.0, 1.60, "A5", 82),
    (5, 0.0, 1.40, "F5", 78), (5, 2.0, 1.60, "E5", 74),
    (6, 0.0, 1.40, "D5", 78), (6, 1.5, 0.45, "F5", 80), (6, 2.0, 1.60, "G5", 80),
    (7, 0.0, 2.60, "F#5", 78),

    (8, 0.0, 1.40, "D5", 78), (8, 1.5, 0.45, "F5", 82), (8, 2.0, 1.60, "Bb5", 84),
    (9, 0.0, 1.40, "A5", 80), (9, 1.5, 0.45, "G5", 78), (9, 2.0, 1.60, "E5", 78),
    (10, 0.0, 1.40, "F5", 80), (10, 1.5, 0.45, "A5", 82), (10, 2.0, 1.60, "C6", 84),
    (11, 0.0, 2.60, "G5", 78),
    (12, 0.0, 1.40, "A5", 80), (12, 1.5, 0.45, "G5", 78), (12, 2.0, 1.60, "F5", 78),
    (13, 0.0, 1.40, "E5", 78), (13, 2.0, 1.60, "D5", 76),
    (14, 0.0, 1.80, "E5", 78), (14, 2.0, 1.60, "C5", 74),
    (15, 0.0, 2.60, "D5", 76),

    # Section B (16-23): Gentle flute rests, returns in C
    (24, 0.0, 1.40, "D5", 78), (24, 1.5, 0.45, "F5", 82), (24, 2.0, 1.60, "A5", 84),
    (25, 0.0, 1.40, "G5", 80), (25, 1.5, 0.45, "E5", 76), (25, 2.0, 1.60, "D5", 78),
    (26, 0.0, 1.40, "E5", 80), (26, 1.5, 0.45, "G5", 82), (26, 2.0, 1.60, "A5", 84),
    (27, 0.0, 2.60, "F5", 80),
    (28, 0.0, 1.40, "G5", 80), (28, 1.5, 0.45, "A5", 82), (28, 2.0, 1.60, "C6", 84),
    (29, 0.0, 1.40, "A5", 80), (29, 2.0, 1.60, "F5", 78),
    (30, 0.0, 1.40, "G5", 80), (30, 1.5, 0.45, "E5", 76), (30, 2.0, 1.60, "D5", 78),
    (31, 0.0, 2.60, "F#5", 78),
]


def compose_marsh_d(path: Path) -> None:
    rng = random.Random(604)
    shaku = MidiTrack("Shakuhachi", 0, program=77)
    koto = MidiTrack("Koto", 1, program=107)
    harp = MidiTrack("Orchestral Harp", 2, program=46)
    celesta = MidiTrack("Celesta", 3, program=8)
    pad = MidiTrack("Warm Pad", 4, program=89)
    bass = MidiTrack("Acoustic Bass", 5, program=32)
    drums = MidiTrack("Percussion", 9, program=None)

    for t, v, pan, r, c in [
        (shaku, 80, 62, 74, 16), (koto, 78, 40, 66, 14),
        (harp, 74, 84, 72, 18), (celesta, 74, 92, 78, 22),
        (pad, 54, 64, 86, 32), (bass, 86, 64, 24, 0),
        (drums, 54, 64, 52, 0),
    ]:
        t.cc(0, 7, v); t.cc(0, 10, pan); t.cc(0, 91, r); t.cc(0, 93, c)

    ht = lambda t, s=8: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=4: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, nm, vel in MARSH_D_FLUTE:
            shaku.note(ht(beat_tick(off + bar, beat), 10), int(dur * TPQ), n(nm), hv(vel))

        for bar in range(BARS):
            ab = off + bar
            root, chord = MARSH_D_CHORDS[bar]
            sec = bar // 8
            # Koto meditative pentatonic water-plucks
            for i, bp in enumerate([0.0, 1.0, 1.5, 2.5, 3.0]):
                koto.note(ht(beat_tick(ab, bp), 7), int(0.8 * TPQ), chord[i % 4] + (12 if i == 3 else 0), hv(68 if i == 0 else 58))
            # Harp ripples
            for i, pitch in enumerate([chord[0], chord[1], chord[2], chord[3]]):
                harp.note(ht(beat_tick(ab, i * 1.0), 6), int(1.2 * TPQ), pitch, hv(60))
            # Celesta takes a sparkling solo in Section B (16-23)!
            if sec == 2:
                celesta.note(ht(beat_tick(ab, 0.0)), int(1.2 * TPQ), chord[3] + 12, hv(78))
                celesta.note(ht(beat_tick(ab, 1.5)), int(0.8 * TPQ), chord[2] + 12, hv(74))
                celesta.note(ht(beat_tick(ab, 2.5)), int(1.2 * TPQ), chord[1] + 12, hv(76))
            elif sec in (1, 3):
                celesta.note(ht(beat_tick(ab, 2.5)), int(0.9 * TPQ), chord[3] + 12, hv(60))
            # Warm mossy pad
            for pitch in (chord[0], chord[2], chord[3]):
                pad.note(beat_tick(ab, 0.0), int(3.95 * TPQ), pitch, hv(48 if sec == 0 else 54, 3))
            # Deep calm bass
            bass.note(ht(beat_tick(ab, 0.0), 6), int(3.4 * TPQ), root, hv(78))
            # Water-droplet woodblocks
            if bar % 2 == 0:
                drums.note(ht(beat_tick(ab, 1.5), 6), 100, 77, hv(52))
                drums.note(ht(beat_tick(ab, 2.0), 6), 100, 76, hv(56))
            drums.note(ht(beat_tick(ab, 3.0), 6), 120, 81, hv(42))

    shaku.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(path, [shaku, koto, harp, celesta, pad, bass, drums], MARSH_D_BPM)
    print(f"Wrote {path} (loop = {BARS * 4 * 60.0 / MARSH_D_BPM:.6f}s)")


# ===========================================================================
# 5. LAGOON C ("Aurora Tide") — Db Major, 92 BPM, Dire Dire Docks crystal EP
# ===========================================================================
LAGOON_C_BPM = 92
LAGOON_C_CHORDS: list[tuple[int, list[int]]] = [
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),  # Dbmaj9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),  # Bbm9
    (n("Gb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]), # Gbmaj9
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("C4"), n("Eb4")]), # Ab9
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),  # Fm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),  # Bbm9
    (n("Eb2"), [n("F3"), n("Gb3"), n("Bb3"), n("Db4")]), # Ebm9
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("Db4"), n("Eb4")]),# Ab9sus4

    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),
    (n("Gb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),
    (n("F2"),  [n("Eb3"), n("Ab3"), n("C4"), n("Eb4")]),
    (n("Eb2"), [n("F3"), n("Gb3"), n("Bb3"), n("Db4")]),
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("C4"), n("Eb4")]),
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("Db4"), n("Eb4")]),

    (n("Gb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),
    (n("Eb2"), [n("F3"), n("Gb3"), n("Bb3"), n("Db4")]),
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),
    (n("Gb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),
    (n("F2"),  [n("Eb3"), n("A3"), n("C4"), n("Eb4")]),  # F7 (cosmic glow!)
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("C4"), n("Eb4")]),

    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),
    (n("Gb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("C4"), n("Eb4")]),
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),
    (n("Eb2"), [n("F3"), n("Gb3"), n("Bb3"), n("Db4")]),
    (n("Ab2"), [n("Gb3"), n("Bb3"), n("C4"), n("Eb4")]),
]

LAGOON_C_FLUTE: list[tuple[int, float, float, str, int]] = [
    # Iconic underwater Dire-Dire-Docks-style soaring flute over shimmering DX7 EP
    (0, 0.0, 1.40, "Ab5", 76), (0, 1.5, 0.45, "Bb5", 78), (0, 2.0, 1.60, "C6", 82),
    (1, 0.0, 1.40, "Bb5", 78), (1, 1.5, 0.45, "Ab5", 76), (1, 2.0, 1.60, "F5", 76),
    (2, 0.0, 1.40, "Gb5", 78), (2, 1.5, 0.45, "F5", 76), (2, 2.0, 1.60, "Eb5", 76),
    (3, 0.0, 2.80, "F5", 76),
    (4, 0.0, 1.40, "G5", 78), (4, 1.5, 0.45, "Ab5", 80), (4, 2.0, 1.60, "C6", 82),
    (5, 0.0, 1.40, "Bb5", 80), (5, 2.0, 1.60, "Ab5", 76),
    (6, 0.0, 1.40, "Gb5", 78), (6, 1.5, 0.45, "F5", 76), (6, 2.0, 1.60, "Db5", 76),
    (7, 0.0, 2.80, "Eb5", 76),

    (16, 0.0, 1.40, "Bb5", 80), (16, 1.5, 0.45, "C6", 82), (16, 2.0, 1.60, "Db6", 84),
    (17, 0.0, 1.40, "C6", 80), (17, 2.0, 1.60, "Ab5", 78),
    (18, 0.0, 1.40, "Bb5", 80), (18, 1.5, 0.45, "Ab5", 78), (18, 2.0, 1.60, "Gb5", 78),
    (19, 0.0, 2.80, "F5", 78),
    (20, 0.0, 1.40, "Bb5", 80), (20, 1.5, 0.45, "C6", 82), (20, 2.0, 1.60, "Db6", 84),
    (21, 0.0, 1.40, "C6", 82), (21, 2.0, 1.60, "A5", 80),
    (22, 0.0, 1.40, "Bb5", 82), (22, 1.5, 0.45, "C6", 82), (22, 2.0, 1.60, "Ab5", 78),
    (23, 0.0, 2.80, "Eb5", 76),

    (24, 0.0, 1.40, "Ab5", 80), (24, 1.5, 0.45, "Bb5", 82), (24, 2.0, 1.60, "C6", 84),
    (25, 0.0, 1.40, "Bb5", 80), (25, 1.5, 0.45, "Ab5", 78), (25, 2.0, 1.60, "F5", 78),
    (26, 0.0, 1.40, "Gb5", 80), (26, 1.5, 0.45, "Ab5", 82), (26, 2.0, 1.60, "Bb5", 84),
    (27, 0.0, 2.60, "Ab5", 80),
    (28, 0.0, 1.40, "G5", 80), (28, 1.5, 0.45, "Ab5", 82), (28, 2.0, 1.60, "C6", 84),
    (29, 0.0, 1.40, "Db6", 84), (29, 2.0, 1.60, "Bb5", 80),
    (30, 0.0, 1.40, "Gb5", 80), (30, 1.5, 0.45, "F5", 78), (30, 2.0, 1.60, "Eb5", 78),
    (31, 0.0, 2.80, "Eb5", 76),
]


def compose_lagoon_c(path: Path) -> None:
    rng = random.Random(605)
    ep = MidiTrack("DX7 Electric Piano", 0, program=5)
    crystal = MidiTrack("FX Crystal", 1, program=98)
    harp = MidiTrack("Orchestral Harp", 2, program=46)
    flute = MidiTrack("Flute", 3, program=73)
    strings = MidiTrack("Slow Strings", 4, program=49)
    bass = MidiTrack("Acoustic Bass", 5, program=32)
    drums = MidiTrack("Percussion", 9, program=None)

    for t, v, pan, r, c in [
        (ep, 88, 52, 74, 34), (crystal, 66, 86, 86, 32),
        (harp, 78, 38, 76, 18), (flute, 78, 66, 78, 16),
        (strings, 54, 70, 84, 28), (bass, 86, 64, 24, 0),
        (drums, 50, 64, 52, 0),
    ]:
        t.cc(0, 7, v); t.cc(0, 10, pan); t.cc(0, 91, r); t.cc(0, 93, c)

    ht = lambda t, s=7: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=4: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, nm, vel in LAGOON_C_FLUTE:
            flute.note(ht(beat_tick(off + bar, beat), 10), int(dur * TPQ), n(nm), hv(vel))

        for bar in range(BARS):
            ab = off + bar
            root, chord = LAGOON_C_CHORDS[bar]
            sec = bar // 8
            # Iconic rolling 8th-note DX7 EP underwater arpeggio (Dire Dire Docks vibe!)
            arp = [root + 12, chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[0]]
            for i, pitch in enumerate(arp):
                ep.note(ht(beat_tick(ab, i * 0.5), 5), int(0.9 * TPQ), pitch, hv(72 if i in (0, 4) else 60))
            # Crystal bells in A', B, C (leads Section A'!)
            if sec == 1:
                crystal.note(ht(beat_tick(ab, 0.0)), int(1.6 * TPQ), chord[3] + 12, hv(78))
                crystal.note(ht(beat_tick(ab, 2.0)), int(1.6 * TPQ), chord[2] + 12, hv(74))
            elif sec in (2, 3):
                crystal.note(ht(beat_tick(ab, 2.0)), int(1.4 * TPQ), chord[3] + 12, hv(64))
            # Harp water glints
            harp.note(ht(beat_tick(ab, 0.0)), int(1.4 * TPQ), chord[1] + 12, hv(60))
            harp.note(ht(beat_tick(ab, 2.0)), int(1.4 * TPQ), chord[3] + 12, hv(62))
            # Strings in B and C
            if sec in (1, 2, 3):
                for pitch in (chord[0], chord[2], chord[3]):
                    strings.note(beat_tick(ab, 0.0), int(3.95 * TPQ), pitch, hv(48 if sec == 1 else 54, 3))
            bass.note(ht(beat_tick(ab, 0.0), 6), int(3.6 * TPQ), root, hv(78))
            if bar % 2 == 0:
                drums.note(ht(beat_tick(ab, 0.0), 5), 160, 81, hv(42))
            for q in (0.5, 1.5, 2.5, 3.5):
                drums.note(ht(beat_tick(ab, q), 6), 80, 70, hv(28))

    ep.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(path, [ep, crystal, harp, flute, strings, bass, drums], LAGOON_C_BPM)
    print(f"Wrote {path} (loop = {BARS * 4 * 60.0 / LAGOON_C_BPM:.6f}s)")


# ===========================================================================
# 6. LAGOON D ("Midnight Lotus") — Bb Major / Gm9, 78 BPM, music-box nocturne
# ===========================================================================
LAGOON_D_BPM = 78
LAGOON_D_CHORDS: list[tuple[int, list[int]]] = [
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),   # Gm9
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),   # Ebmaj9
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),    # Bbmaj9
    (n("F2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),    # Fmaj9
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),
    (n("D2"),  [n("F#3"), n("A3"), n("C4"), n("Eb4")]),  # D7b9 -> Gm9 (nocturne sigh!)

    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),
    (n("D2"),  [n("F3"), n("A3"), n("C4"), n("D4")]),    # Dm7
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),
    (n("F2"),  [n("Eb3"), n("G3"), n("A3"), n("C4")]),   # F9
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),
    (n("D2"),  [n("F#3"), n("A3"), n("C4"), n("E4")]),   # D9

    # Section B (16-23): Warm nostalgic oboe & cello nocturne
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),
    (n("F2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),
    (n("D2"),  [n("F3"), n("A3"), n("C4"), n("E4")]),
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),
    (n("F2"),  [n("Eb3"), n("G3"), n("A3"), n("C4")]),
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),
    (n("D2"),  [n("F#3"), n("A3"), n("C4"), n("E4")]),

    # Section C (24-31)
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),
    (n("F2"),  [n("E3"), n("G3"), n("A3"), n("C4")]),
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),
    (n("D2"),  [n("F#3"), n("A3"), n("C4"), n("E4")]),
]

LAGOON_D_BOX: list[tuple[int, float, float, str, int]] = [
    (0, 0.0, 0.90, "D5", 82), (0, 1.0, 0.90, "F5", 86), (0, 2.0, 1.50, "A5", 90),
    (1, 0.0, 1.40, "G5", 86), (1, 1.5, 0.45, "F5", 82), (1, 2.0, 1.60, "D5", 84),
    (2, 0.0, 0.90, "C5", 82), (2, 1.0, 0.90, "D5", 84), (2, 2.0, 1.50, "F5", 88),
    (3, 0.0, 2.60, "E5", 84),
    (4, 0.0, 0.90, "D5", 82), (4, 1.0, 0.90, "F5", 86), (4, 2.0, 1.50, "Bb5", 90),
    (5, 0.0, 1.40, "A5", 86), (5, 2.0, 1.60, "G5", 84),
    (6, 0.0, 0.90, "F5", 86), (6, 1.0, 0.90, "G5", 86), (6, 2.0, 1.50, "D5", 84),
    (7, 0.0, 2.60, "C5", 82),

    (8, 0.0, 0.90, "D5", 84), (8, 1.0, 0.90, "F5", 88), (8, 2.0, 1.50, "A5", 92),
    (9, 0.0, 1.40, "Bb5", 90), (9, 1.5, 0.45, "A5", 86), (9, 2.0, 1.60, "G5", 86),
    (10, 0.0, 0.90, "F5", 86), (10, 1.0, 0.90, "A5", 90), (10, 2.0, 1.50, "C6", 92),
    (11, 0.0, 2.60, "A5", 86),
    (12, 0.0, 0.90, "G5", 86), (12, 1.0, 0.90, "Bb5", 90), (12, 2.0, 1.50, "A5", 88),
    (13, 0.0, 1.40, "G5", 86), (13, 2.0, 1.60, "F5", 84),
    (14, 0.0, 2.60, "D5", 86),
    (15, 0.0, 2.60, "F#5", 84),

    (24, 0.0, 0.90, "D5", 84), (24, 1.0, 0.90, "F5", 88), (24, 2.0, 1.50, "A5", 92),
    (25, 0.0, 1.40, "G5", 88), (25, 1.5, 0.45, "F5", 84), (25, 2.0, 1.60, "D5", 86),
    (26, 0.0, 0.90, "C5", 84), (26, 1.0, 0.90, "D5", 86), (26, 2.0, 1.50, "F5", 90),
    (27, 0.0, 2.60, "E5", 86),
    (28, 0.0, 0.90, "G5", 86), (28, 1.0, 0.90, "Bb5", 90), (28, 2.0, 1.50, "A5", 90),
    (29, 0.0, 1.40, "Bb5", 90), (29, 2.0, 1.60, "G5", 86),
    (30, 0.0, 0.90, "F5", 86), (30, 1.0, 0.90, "D5", 84), (30, 2.0, 1.50, "Bb4", 84),
    (31, 0.0, 2.60, "A4", 82),
]

LAGOON_D_OBOE: list[tuple[int, float, float, str, int]] = [
    (16, 0.0, 1.40, "G5", 74), (16, 1.5, 0.45, "A5", 76), (16, 2.0, 1.60, "Bb5", 78),
    (17, 0.0, 1.40, "A5", 76), (17, 2.0, 1.60, "G5", 74),
    (18, 0.0, 1.40, "F5", 74), (18, 1.5, 0.45, "G5", 76), (18, 2.0, 1.60, "A5", 78),
    (19, 0.0, 2.60, "D5", 74),
    (20, 0.0, 1.40, "Eb5", 76), (20, 1.5, 0.45, "F5", 78), (20, 2.0, 1.60, "G5", 80),
    (21, 0.0, 1.40, "F5", 78), (21, 2.0, 1.60, "Eb5", 76),
    (22, 0.0, 2.60, "D5", 76),
    (23, 0.0, 2.60, "F#5", 76),
]


def compose_lagoon_d(path: Path) -> None:
    rng = random.Random(606)
    mbox = MidiTrack("Music Box", 0, program=10)
    piano = MidiTrack("Grand Piano", 1, program=0)
    cello = MidiTrack("Cello", 2, program=42)
    oboe = MidiTrack("Oboe", 3, program=68)
    harp = MidiTrack("Orchestral Harp", 4, program=46)
    choir = MidiTrack("Choir Pad", 5, program=52)

    for t, v, pan, r, c in [
        (mbox, 88, 56, 78, 22), (piano, 76, 44, 68, 14),
        (cello, 72, 64, 72, 12), (oboe, 74, 72, 74, 14),
        (harp, 74, 86, 76, 18), (choir, 48, 64, 90, 34),
    ]:
        t.cc(0, 7, v); t.cc(0, 10, pan); t.cc(0, 91, r); t.cc(0, 93, c)

    ht = lambda t, s=8: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=4: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, nm, vel in LAGOON_D_BOX:
            mbox.note(ht(beat_tick(off + bar, beat), 7), int(dur * TPQ), n(nm), hv(vel))
            # Soft piano octave echo on beat 0 in C
            if bar >= 24 and beat == 0.0:
                piano.note(ht(beat_tick(off + bar, beat), 9), int(dur * TPQ), n(nm) - 12, hv(vel - 18))
        for bar, beat, dur, nm, vel in LAGOON_D_OBOE:
            oboe.note(ht(beat_tick(off + bar, beat), 10), int(dur * TPQ), n(nm), hv(vel))

        for bar in range(BARS):
            ab = off + bar
            root, chord = LAGOON_D_CHORDS[bar]
            sec = bar // 8
            # Gentle nocturne piano arpeggio
            arp = [root + 12, chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[0]]
            for i, pitch in enumerate(arp):
                piano.note(ht(beat_tick(ab, i * 0.5), 6), int(0.95 * TPQ), pitch, hv(60 if i == 0 else 50))
            # Warm expressive cello bass
            cello.note(beat_tick(ab, 0.0), int(3.8 * TPQ), root + 12, hv(64 if sec == 0 else 72, 3))
            # Harp & choir bloom in A', B, C
            if sec in (1, 2, 3):
                for i, pitch in enumerate(chord):
                    harp.note(ht(beat_tick(ab, i * 0.5 + 2.0), 6), int(1.0 * TPQ), pitch + 12, hv(56))
                for pitch in (chord[0], chord[2], chord[3]):
                    choir.note(beat_tick(ab, 0.0), int(3.95 * TPQ), pitch, hv(44 if sec == 1 else 52, 3))

    mbox.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(path, [mbox, piano, cello, oboe, harp, choir], LAGOON_D_BPM)
    print(f"Wrote {path} (loop = {BARS * 4 * 60.0 / LAGOON_D_BPM:.6f}s)")


if __name__ == "__main__":
    out_dir = Path(__file__).parent
    compose_pond_c(out_dir / "bgm_pond_c.mid")
    compose_pond_d(out_dir / "bgm_pond_d.mid")
    compose_marsh_c(out_dir / "bgm_marsh_c.mid")
    compose_marsh_d(out_dir / "bgm_marsh_d.mid")
    compose_lagoon_c(out_dir / "bgm_lagoon_c.mid")
    compose_lagoon_d(out_dir / "bgm_lagoon_d.mid")
    print("All 6 Vol. 2 MIDI tracks composed!")
