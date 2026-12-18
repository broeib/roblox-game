#!/usr/bin/env python3
"""
AAA Soundtrack Expansion for Mochi Frogs:
  B-Side Area Tracks (32-bar seamless 2-pass loops):
    1. Pond B   ("Sunny Meadow Stroll") — G Major, 4/4, 118 BPM (steel drums, nylon guitar, flute, clarinet)
    2. Marsh B  ("Firefly Bog")         — A Dorian, 4/4, 92 BPM (bassoon/clarinet, marimba, harp, Rhodes, congas)
    3. Lagoon B ("Starlight Drift")     — Eb Major, 3/4 waltz, 84 BPM (celesta, harp, strings, choir pad, vibraphone)

  Musical Stingers (one-shot fanfares):
    4. stinger_rare_hatch.mid   (~2.2s) — ascending harp + celesta + marimba chime
    5. stinger_mythic_hatch.mid (~3.2s) — triumphant brass + bells + harp + timpani fanfare
    6. stinger_rebirth.mid      (~3.5s) — magical harp glissando + shimmering bells + warm strings
    7. stinger_reward.mid       (~1.6s) — cheerful marimba + glockenspiel victory jingle
"""

from __future__ import annotations

import random
from pathlib import Path

from compose_bgm import TPQ, MidiTrack, beat_tick, n, write_midi

BARS = 32
PASSES = 2


def beat_tick_34(bar: int, beat: float) -> int:
    """3/4 time helper: 3 quarter-note beats per bar."""
    return int(round((bar * 3.0 + beat) * TPQ))


# ===========================================================================
# 1. POND B ("Sunny Meadow Stroll") — G Major, 118 BPM, joyful island stroll
# ===========================================================================
POND_B_BPM = 118

POND_B_CHORDS: list[tuple[int, list[int]]] = [
    # Section A (0-7): Bright sunny calypso-stroll
    (n("G2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Gmaj7
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("A2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # Am7
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("G2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Gmaj7
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("C2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Cmaj7
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("D4")]),  # D7

    # Section A' (8-15): Sparkling variation with E7 lift
    (n("G2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Gmaj7
    (n("E2"), [n("G#3"), n("B3"), n("D4"), n("E4")]),  # E7 (sunny pop lift!)
    (n("A2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # Am7
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("A2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # Am7
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9

    # Section B (16-23): Breezy clarinet & flute bridge
    (n("C2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Cmaj7
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("A2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # Am7
    (n("G2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Gmaj7
    (n("C2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Cmaj7
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("A2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # Am7
    (n("D2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # D9sus4

    # Section C (24-31): Full joyful island chorus
    (n("G2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Gmaj7
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("C2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Cmaj7
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("A2"), [n("G3"), n("A3"), n("C4"), n("E4")]),   # Am7
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9 -> back to Gmaj7
]

POND_B_STEEL_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section A (0-7): Playful sunny steel-drum melody
    (0, 0.0, 0.45, "B4", 86), (0, 0.5, 0.45, "D5", 90), (0, 1.0, 0.75, "G5", 96),
    (0, 2.0, 0.45, "F#5", 88), (0, 2.5, 0.45, "E5", 84), (0, 3.0, 0.80, "D5", 88),
    (1, 0.0, 0.45, "B4", 84), (1, 0.5, 0.45, "D5", 88), (1, 1.0, 0.90, "E5", 92),
    (1, 2.5, 0.45, "D5", 82), (1, 3.0, 0.75, "B4", 84),
    (2, 0.0, 0.45, "C5", 88), (2, 0.5, 0.45, "B4", 82), (2, 1.0, 0.45, "A4", 84),
    (2, 1.5, 0.45, "C5", 88), (2, 2.0, 0.90, "E5", 92), (2, 3.0, 0.75, "D5", 84),
    (3, 0.0, 0.90, "C5", 86), (3, 1.0, 0.45, "B4", 82), (3, 1.5, 0.90, "A4", 84),
    (3, 3.0, 0.45, "A4", 78), (3, 3.5, 0.45, "B4", 84),
    (4, 0.0, 0.45, "B4", 88), (4, 0.5, 0.45, "D5", 92), (4, 1.0, 0.75, "G5", 98),
    (4, 2.0, 0.45, "A5", 96), (4, 2.5, 0.45, "G5", 90), (4, 3.0, 0.80, "F#5", 92),
    (5, 0.0, 0.90, "D5", 88), (5, 1.0, 0.45, "B4", 82), (5, 1.5, 0.45, "D5", 86),
    (5, 2.0, 1.20, "F#5", 90),
    (6, 0.0, 0.45, "E5", 90), (6, 0.5, 0.45, "D5", 84), (6, 1.0, 0.45, "C5", 86),
    (6, 1.5, 0.45, "B4", 82), (6, 2.0, 0.80, "A4", 86), (6, 3.0, 0.75, "C5", 86),
    (7, 0.0, 1.30, "B4", 88), (7, 1.5, 0.85, "A4", 82), (7, 3.0, 0.45, "A4", 78), (7, 3.5, 0.45, "B4", 84),

    # Section A' (8-15)
    (8, 0.0, 0.45, "B4", 88), (8, 0.5, 0.45, "D5", 92), (8, 1.0, 0.75, "G5", 98),
    (8, 2.0, 0.45, "F#5", 88), (8, 2.5, 0.45, "G5", 92), (8, 3.0, 0.80, "A5", 96),
    (9, 0.0, 0.85, "G#5", 94), (9, 1.0, 0.45, "E5", 86), (9, 1.5, 0.45, "D5", 84), (9, 2.0, 1.20, "B4", 86),
    (10, 0.0, 0.45, "C5", 88), (10, 0.5, 0.45, "E5", 92), (10, 1.0, 0.75, "G5", 96),
    (10, 2.0, 0.45, "F#5", 88), (10, 2.5, 0.45, "E5", 86), (10, 3.0, 0.80, "D5", 88),
    (11, 0.0, 0.90, "E5", 90), (11, 1.0, 0.45, "D5", 84), (11, 1.5, 0.90, "C5", 86), (11, 3.0, 0.75, "A4", 82),
    (12, 0.0, 0.45, "B4", 88), (12, 0.5, 0.45, "D5", 92), (12, 1.0, 0.75, "F#5", 94),
    (12, 2.0, 0.45, "A5", 96), (12, 2.5, 0.45, "F#5", 88), (12, 3.0, 0.80, "D5", 88),
    (13, 0.0, 0.85, "E5", 92), (13, 1.0, 0.45, "D5", 86), (13, 1.5, 0.45, "B4", 84), (13, 2.0, 1.20, "G4", 84),
    (14, 0.0, 0.45, "A4", 86), (14, 0.5, 0.45, "B4", 88), (14, 1.0, 0.45, "C5", 90),
    (14, 1.5, 0.45, "E5", 94), (14, 2.0, 0.80, "G5", 96), (14, 3.0, 0.75, "F#5", 90),
    (15, 0.0, 1.50, "E5", 92), (15, 2.0, 1.40, "D5", 88),

    # Section B (16-23): Gentle offbeat steel-drum sparkles while Clarinet leads
    (16, 2.5, 0.45, "G4", 66), (16, 3.0, 0.45, "B4", 70),
    (17, 2.5, 0.45, "F#4", 64), (17, 3.0, 0.45, "A4", 68),
    (18, 2.5, 0.45, "A4", 66), (18, 3.0, 0.45, "C5", 70),
    (19, 2.5, 0.45, "B4", 68), (19, 3.0, 0.75, "D5", 72),
    (20, 2.5, 0.45, "G4", 66), (20, 3.0, 0.45, "B4", 70),
    (21, 2.5, 0.45, "F#4", 64), (21, 3.0, 0.45, "A4", 68),
    (22, 2.5, 0.45, "C5", 70), (22, 3.0, 0.45, "E5", 74),
    (23, 2.0, 0.45, "D5", 74), (23, 2.5, 0.45, "C5", 76), (23, 3.0, 0.45, "B4", 80), (23, 3.5, 0.45, "A4", 84),

    # Section C (24-31): Full joyful return
    (24, 0.0, 0.45, "B4", 90), (24, 0.5, 0.45, "D5", 94), (24, 1.0, 0.75, "G5", 100),
    (24, 2.0, 0.45, "A5", 96), (24, 2.5, 0.45, "G5", 90), (24, 3.0, 0.80, "F#5", 92),
    (25, 0.0, 0.85, "E5", 92), (25, 1.0, 0.45, "D5", 86), (25, 1.5, 0.45, "B4", 84), (25, 2.0, 1.20, "G4", 86),
    (26, 0.0, 0.45, "C5", 90), (26, 0.5, 0.45, "B4", 86), (26, 1.0, 0.45, "C5", 90),
    (26, 1.5, 0.45, "E5", 94), (26, 2.0, 0.85, "G5", 98), (26, 3.0, 0.75, "E5", 90),
    (27, 0.0, 0.85, "F#5", 94), (27, 1.0, 0.45, "E5", 88), (27, 1.5, 0.90, "D5", 90), (27, 3.0, 0.75, "A4", 84),
    (28, 0.0, 0.45, "B4", 88), (28, 0.5, 0.45, "D5", 92), (28, 1.0, 0.75, "F#5", 96),
    (28, 2.0, 0.45, "A5", 98), (28, 2.5, 0.45, "G5", 92), (28, 3.0, 0.80, "F#5", 92),
    (29, 0.0, 0.85, "G5", 96), (29, 1.0, 0.45, "E5", 88), (29, 1.5, 0.45, "D5", 86), (29, 2.0, 1.20, "B4", 88),
    (30, 0.0, 0.45, "C5", 88), (30, 0.5, 0.45, "B4", 84), (30, 1.0, 0.45, "A4", 86),
    (30, 1.5, 0.45, "C5", 90), (30, 2.0, 0.80, "E5", 94), (30, 3.0, 0.75, "D5", 88),
    (31, 0.0, 1.20, "A4", 86), (31, 1.5, 0.80, "B4", 86), (31, 2.5, 0.45, "C5", 84),
    (31, 3.0, 0.45, "A4", 80), (31, 3.5, 0.45, "A4", 78),
]

POND_B_CLARINET_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section B (16-23): Warm, cheerful wooden clarinet lead
    (16, 0.0, 1.30, "E5", 76), (16, 1.5, 0.45, "G5", 80), (16, 2.0, 1.50, "B5", 82),
    (17, 0.0, 0.90, "A5", 78), (17, 1.0, 0.45, "F#5", 74), (17, 1.5, 1.70, "D5", 76),
    (18, 0.0, 0.90, "E5", 76), (18, 1.0, 0.45, "G5", 80), (18, 1.5, 0.45, "A5", 82), (18, 2.0, 1.40, "G5", 80),
    (19, 0.0, 0.90, "F#5", 78), (19, 1.0, 0.45, "E5", 74), (19, 1.5, 1.70, "D5", 76),
    (20, 0.0, 1.30, "E5", 78), (20, 1.5, 0.45, "G5", 82), (20, 2.0, 1.50, "B5", 84),
    (21, 0.0, 0.90, "A5", 80), (21, 1.0, 0.45, "B5", 82), (21, 1.5, 1.70, "D6", 82),
    (22, 0.0, 0.90, "C6", 80), (22, 1.0, 0.45, "B5", 78), (22, 1.5, 0.45, "A5", 76), (22, 2.0, 1.40, "G5", 78),
    (23, 0.0, 1.80, "A5", 78), (23, 2.0, 1.40, "F#5", 74),
    # Section C (24-31): Warm harmony cushions
    (24, 1.0, 1.50, "B5", 62), (25, 0.0, 1.60, "G5", 62),
    (26, 1.0, 1.50, "E5", 62), (27, 0.0, 1.60, "A5", 64),
    (28, 1.0, 1.50, "A5", 62), (29, 0.0, 1.60, "B5", 64),
    (30, 1.0, 1.50, "G5", 62), (31, 0.0, 2.00, "F#5", 60),
]


def compose_pond_b(output_midi: Path) -> None:
    rng = random.Random(303)
    steel = MidiTrack("Steel Drums", 0, program=114)      # Steel Drums (island bounce!)
    guitar = MidiTrack("Nylon Guitar", 1, program=24)
    bass = MidiTrack("Acoustic Bass", 2, program=32)
    clarinet = MidiTrack("Clarinet", 3, program=71)       # Warm wooden clarinet
    marimba = MidiTrack("Marimba", 4, program=12)         # Harmonic marimba backing
    kalimba = MidiTrack("Kalimba", 5, program=108)
    rhodes = MidiTrack("Rhodes EP", 6, program=4)
    drums = MidiTrack("Percussion", 9, program=None)

    mix = [
        (steel,    94, 58, 44, 14),
        (guitar,   78, 40, 46, 12),
        (bass,     98, 64, 18,  0),
        (clarinet, 78, 70, 58, 12),
        (marimba,  68, 86, 46, 10),
        (kalimba,  62, 96, 62, 18),
        (rhodes,   60, 78, 54, 24),
        (drums,    74, 64, 28,  0),
    ]
    for trk, vol, pan, rev, cho in mix:
        trk.cc(0, 7, vol); trk.cc(0, 10, pan); trk.cc(0, 91, rev); trk.cc(0, 93, cho)

    swing = 0.04
    ht = lambda t, s=7: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=5: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, name, vel in POND_B_STEEL_MELODY:
            steel.note(ht(beat_tick(off + bar, beat, swing)), int(dur * TPQ), n(name), hv(vel))
        for bar, beat, dur, name, vel in POND_B_CLARINET_MELODY:
            clarinet.note(ht(beat_tick(off + bar, beat, swing), 10), int(dur * TPQ), n(name), hv(vel, 4))

        for bar in range(BARS):
            ab = off + bar
            root, chord = POND_B_CHORDS[bar]
            sec = bar // 8

            # Guitar island strum
            guitar.note(ht(beat_tick(ab, 0.0)), int(0.85 * TPQ), root + 12, hv(68, 4))
            guitar.note(ht(beat_tick(ab, 2.0)), int(0.85 * TPQ), root + 19, hv(62, 4))
            for pb, pv in [(0.5, 62), (1.5, 66), (2.5, 58), (3.5, 64)]:
                bt = beat_tick(ab, pb, swing)
                for i, pitch in enumerate(chord[:3]):
                    guitar.note(ht(bt + i * 10, 4), int(0.45 * TPQ), pitch, hv(pv, 4))

            # Bouncy bass
            fifth = root + 7 if (root + 7) <= n("E3") else root - 5
            nr = POND_B_CHORDS[(bar + 1) % BARS][0]
            app = nr - 1 if nr > root else nr + 2
            bass.note(ht(beat_tick(ab, 0.0), 5), int(1.2 * TPQ), root, hv(88, 4))
            bass.note(ht(beat_tick(ab, 1.5, swing), 6), int(0.45 * TPQ), fifth, hv(72, 4))
            bass.note(ht(beat_tick(ab, 2.0), 5), int(1.1 * TPQ), fifth, hv(80, 4))
            bass.note(ht(beat_tick(ab, 3.5, swing), 6), int(0.45 * TPQ), app if bar % 2 == 1 else root + 12, hv(72, 4))

            # Rhodes pad in B and C
            if sec in (1, 2, 3):
                for i, pitch in enumerate(chord):
                    rhodes.note(ht(beat_tick(ab, 0.0)) + i * 12, int(3.7 * TPQ), pitch, hv(52 if sec == 1 else 60, 4))

            # Marimba rhythmic chord pulse in A' and C
            if sec in (1, 3):
                for b_pos in (0.0, 1.5, 2.5):
                    marimba.note(ht(beat_tick(ab, b_pos, swing)), int(0.35 * TPQ), chord[1] + 12, hv(64, 5))
                    marimba.note(ht(beat_tick(ab, b_pos, swing)), int(0.35 * TPQ), chord[2] + 12, hv(60, 5))

            # Kalimba sparkles in B
            if sec == 2:
                for idx, b_pos in enumerate([0.5, 1.5, 2.5, 3.5]):
                    kalimba.note(ht(beat_tick(ab, b_pos, swing)), int(0.4 * TPQ), chord[idx % 4] + 12, hv(58, 5))

            # Sunny percussion (kick, rim, shaker, agogo/woodblock)
            drums.note(ht(beat_tick(ab, 0.0), 4), 120, 36, hv(68, 4))
            if sec != 2:
                drums.note(ht(beat_tick(ab, 2.5, swing), 5), 120, 36, hv(56, 4))
            drums.note(ht(beat_tick(ab, 1.0), 5), 100, 37, hv(58, 5))
            drums.note(ht(beat_tick(ab, 3.0), 5), 100, 37, hv(60, 5))
            for e in range(8):
                drums.note(ht(beat_tick(ab, e * 0.5, swing), 6), 80, 70, hv(46 if e % 2 == 0 else 32, 4))
            if bar % 2 == 1:
                drums.note(ht(beat_tick(ab, 1.5, swing), 5), 90, 68, hv(54, 5))  # Low Agogo
                drums.note(ht(beat_tick(ab, 3.5, swing), 5), 90, 67, hv(58, 5))  # High Agogo

    steel.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(output_midi, [steel, guitar, bass, clarinet, marimba, kalimba, rhodes, drums], POND_B_BPM)
    print(f"Wrote {output_midi} (loop = {BARS * 4 * 60.0 / POND_B_BPM:.6f}s)")


# ===========================================================================
# 2. MARSH B ("Firefly Bog") — A Dorian, 92 BPM, quirky frog-bounce mystery
# ===========================================================================
MARSH_B_BPM = 92

MARSH_B_CHORDS: list[tuple[int, list[int]]] = [
    # Section A (0-7)
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("D4")]),  # D7
    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Gmaj9
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Em9
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("E4")]),   # Fmaj7 (mysterious swamp shift)
    (n("E2"), [n("G#3"), n("B3"), n("D4"), n("E4")]),  # E7

    # Section A' (8-15)
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("C2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Cmaj9
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Gmaj9
    (n("E2"), [n("G#3"), n("B3"), n("D4"), n("E4")]),  # E7

    # Section B (16-23): Glowing firefly harp & flute bridge
    (n("C2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Cmaj9
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Gmaj9
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),   # Fmaj9
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Em9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("E2"), [n("A3"), n("B3"), n("D4"), n("E4")]),   # E7sus4

    # Section C (24-31)
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("G2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Gmaj9
    (n("C2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Cmaj9
    (n("B2"), [n("F#3"), n("A3"), n("B3"), n("D4")]),  # Bm7
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Em9
    (n("D2"), [n("F#3"), n("A3"), n("C4"), n("E4")]),  # D9
    (n("E2"), [n("G#3"), n("B3"), n("D4"), n("E4")]),  # E7 -> back to Am9
]

MARSH_B_MARIMBA_MELODY: list[tuple[int, float, float, str, int]] = [
    # Playful quirky staccato frog-groove in A Dorian
    (0, 0.0, 0.45, "E4", 84), (0, 0.5, 0.45, "G4", 86), (0, 1.0, 0.75, "B4", 90), (0, 2.5, 0.45, "A4", 82), (0, 3.0, 0.75, "G4", 84),
    (1, 0.0, 0.85, "F#4", 84), (1, 1.0, 0.45, "A4", 88), (1, 1.5, 0.90, "C5", 90), (1, 3.0, 0.75, "A4", 82),
    (2, 0.0, 0.45, "B4", 86), (2, 0.5, 0.45, "A4", 82), (2, 1.0, 0.45, "G4", 84), (2, 1.5, 0.45, "E4", 80), (2, 2.0, 1.20, "C5", 90),
    (3, 0.0, 0.90, "B4", 86), (3, 1.5, 0.45, "A4", 82), (3, 2.0, 1.20, "F#4", 84),
    (4, 0.0, 0.45, "G4", 84), (4, 0.5, 0.45, "B4", 88), (4, 1.0, 0.75, "D5", 92), (4, 2.0, 0.45, "C5", 86), (4, 2.5, 0.45, "B4", 84), (4, 3.0, 0.80, "A4", 86),
    (5, 0.0, 1.20, "B4", 86), (5, 1.5, 0.85, "G4", 82), (5, 3.0, 0.75, "E4", 80),
    (6, 0.0, 0.75, "A4", 86), (6, 1.0, 0.45, "C5", 90), (6, 1.5, 0.90, "E5", 92), (6, 3.0, 0.75, "C5", 84),
    (7, 0.0, 1.20, "B4", 86), (7, 1.5, 0.85, "G#4", 82), (7, 3.0, 0.75, "E4", 78),

    # Section A' (8-15)
    (8, 0.0, 0.45, "E4", 86), (8, 0.5, 0.45, "G4", 88), (8, 1.0, 0.75, "B4", 92), (8, 2.0, 0.45, "C5", 90), (8, 2.5, 0.45, "B4", 86), (8, 3.0, 0.80, "A4", 88),
    (9, 0.0, 0.85, "F#4", 86), (9, 1.0, 0.45, "A4", 90), (9, 1.5, 1.20, "D5", 94),
    (10, 0.0, 0.75, "E5", 92), (10, 1.0, 0.45, "D5", 86), (10, 1.5, 0.90, "B4", 86), (10, 3.0, 0.75, "G4", 82),
    (11, 0.0, 1.20, "A4", 86), (11, 1.5, 1.20, "F#4", 82),
    (12, 0.0, 0.45, "G4", 84), (12, 0.5, 0.45, "A4", 86), (12, 1.0, 0.75, "C5", 90), (12, 2.0, 0.45, "B4", 86), (12, 2.5, 0.45, "A4", 84), (12, 3.0, 0.80, "G4", 84),
    (13, 0.0, 0.90, "A4", 88), (13, 1.5, 0.90, "C5", 90), (13, 3.0, 0.75, "A4", 84),
    (14, 0.0, 1.40, "B4", 88), (14, 2.0, 1.40, "A4", 84),
    (15, 0.0, 1.20, "G#4", 84), (15, 1.5, 0.85, "B4", 84), (15, 2.5, 0.90, "E4", 80),

    # Section B (16-23): Gentle marimba echoes while Clarinet/Harp float
    (16, 2.5, 0.75, "E5", 62), (17, 2.5, 0.75, "D5", 60),
    (18, 2.5, 0.75, "C5", 62), (19, 2.5, 0.75, "B4", 60),
    (20, 2.5, 0.75, "C5", 64), (21, 2.5, 0.75, "B4", 62),
    (22, 2.5, 0.75, "A4", 64), (23, 2.0, 0.75, "B4", 66), (23, 3.0, 0.75, "A4", 68),

    # Section C (24-31)
    (24, 0.0, 0.45, "E4", 86), (24, 0.5, 0.45, "G4", 90), (24, 1.0, 0.75, "B4", 94), (24, 2.0, 0.45, "C5", 92), (24, 2.5, 0.45, "B4", 88), (24, 3.0, 0.80, "A4", 88),
    (25, 0.0, 0.85, "F#4", 86), (25, 1.0, 0.45, "A4", 90), (25, 1.5, 1.30, "D5", 94),
    (26, 0.0, 0.85, "B4", 88), (26, 1.0, 0.45, "A4", 86), (26, 1.5, 0.90, "G4", 86), (26, 3.0, 0.75, "D4", 82),
    (27, 0.0, 0.75, "G4", 86), (27, 1.0, 0.45, "B4", 90), (27, 1.5, 1.30, "E5", 94),
    (28, 0.0, 0.85, "D5", 90), (28, 1.0, 0.45, "B4", 86), (28, 1.5, 1.30, "A4", 86),
    (29, 0.0, 0.75, "B4", 88), (29, 1.0, 0.45, "G4", 84), (29, 1.5, 1.30, "E4", 86),
    (30, 0.0, 0.75, "F#4", 86), (30, 1.0, 0.45, "A4", 90), (30, 1.5, 0.90, "C5", 92), (30, 3.0, 0.75, "B4", 86),
    (31, 0.0, 1.20, "G#4", 84), (31, 1.5, 0.85, "B4", 84), (31, 2.5, 0.90, "E4", 80),
]

MARSH_B_CLARINET_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section B (16-23): Mellow firefly clarinet solo
    (16, 0.0, 1.40, "G5", 74), (16, 1.5, 0.45, "E5", 72), (16, 2.0, 1.60, "D5", 76),
    (17, 0.0, 0.90, "B4", 72), (17, 1.0, 0.45, "D5", 74), (17, 1.5, 1.70, "F#5", 76),
    (18, 0.0, 0.90, "E5", 74), (18, 1.0, 0.45, "C5", 72), (18, 1.5, 1.70, "B4", 74),
    (19, 0.0, 1.40, "A4", 72), (19, 1.5, 1.60, "G4", 70),
    (20, 0.0, 1.30, "A4", 74), (20, 1.5, 0.45, "C5", 76), (20, 2.0, 1.60, "E5", 78),
    (21, 0.0, 0.90, "D5", 76), (21, 1.0, 0.45, "B4", 74), (21, 1.5, 1.70, "G4", 74),
    (22, 0.0, 0.90, "A4", 76), (22, 1.0, 0.45, "C5", 78), (22, 1.5, 1.60, "D5", 78),
    (23, 0.0, 2.40, "B4", 74),
]


def compose_marsh_b(output_midi: Path) -> None:
    rng = random.Random(404)
    marimba = MidiTrack("Marimba", 0, program=12)
    harp = MidiTrack("Orchestral Harp", 1, program=46)
    rhodes = MidiTrack("Rhodes EP", 2, program=4)
    bass = MidiTrack("Fretless Bass", 3, program=35)
    clarinet = MidiTrack("Clarinet", 4, program=71)
    bassoon = MidiTrack("Bassoon", 5, program=70)          # Quirky frog-bounce bassoon!
    celesta = MidiTrack("Celesta", 6, program=8)           # Firefly glints
    drums = MidiTrack("Percussion", 9, program=None)

    mix = [
        (marimba,  98, 56, 52, 14),
        (harp,     76, 38, 66, 16),
        (rhodes,   74, 78, 60, 26),
        (bass,     96, 64, 22,  0),
        (clarinet, 78, 68, 66, 12),
        (bassoon,  66, 44, 48,  6),
        (celesta,  64, 92, 74, 22),
        (drums,    72, 64, 34,  0),
    ]
    for trk, vol, pan, rev, cho in mix:
        trk.cc(0, 7, vol); trk.cc(0, 10, pan); trk.cc(0, 91, rev); trk.cc(0, 93, cho)

    swing = 0.055
    ht = lambda t, s=8: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=5: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, name, vel in MARSH_B_MARIMBA_MELODY:
            marimba.note(ht(beat_tick(off + bar, beat, swing)), int(dur * TPQ), n(name), hv(vel, 4))
        for bar, beat, dur, name, vel in MARSH_B_CLARINET_MELODY:
            clarinet.note(ht(beat_tick(off + bar, beat, swing), 10), int(dur * TPQ), n(name), hv(vel, 4))

        for bar in range(BARS):
            ab = off + bar
            root, chord = MARSH_B_CHORDS[bar]
            sec = bar // 8

            # Rhodes warm swamp chords
            t0 = ht(beat_tick(ab, 0.0))
            for i, pitch in enumerate(chord):
                rhodes.note(t0 + i * 14, int(2.3 * TPQ), pitch, hv(62, 4))
            t2 = ht(beat_tick(ab, 2.5, swing))
            for i, pitch in enumerate(chord):
                rhodes.note(t2 + i * 12, int(1.3 * TPQ), pitch, hv(52, 4))

            # Harp ripples
            for i, b_pos in enumerate([0.0, 1.0, 2.0, 3.0]):
                harp.note(ht(beat_tick(ab, b_pos)), int(0.8 * TPQ), chord[i % 4], hv(62, 4))

            # Fretless bass
            fifth = root + 7 if (root + 7) <= n("E3") else root - 5
            bass.note(ht(beat_tick(ab, 0.0), 6), int(1.6 * TPQ), root, hv(86, 4))
            bass.note(ht(beat_tick(ab, 2.0), 6), int(1.3 * TPQ), fifth, hv(78, 4))

            # Quirky bassoon frog-hops in A, A', C
            if sec in (0, 1, 3) and bar % 2 == 1:
                bassoon.note(ht(beat_tick(ab, 1.5, swing)), int(0.28 * TPQ), root + 12, hv(72, 4))
                bassoon.note(ht(beat_tick(ab, 2.0)), int(0.32 * TPQ), root + 15, hv(76, 4))

            # Firefly celesta glints in A', B, C
            if sec in (1, 2, 3):
                celesta.note(ht(beat_tick(ab, 1.5, swing)), int(0.55 * TPQ), chord[2] + 12, hv(60, 5))
                if bar % 2 == 0:
                    celesta.note(ht(beat_tick(ab, 3.5, swing)), int(0.55 * TPQ), chord[3] + 12, hv(64, 5))

            # Organic marsh percussion (bongos 60/61, congas 63/64, cabasa 69, soft kick/rim)
            drums.note(ht(beat_tick(ab, 0.0), 5), 120, 36, hv(62, 4))
            drums.note(ht(beat_tick(ab, 1.0), 5), 100, 37, hv(52, 4))
            drums.note(ht(beat_tick(ab, 2.5, swing), 6), 100, 61, hv(58, 5))  # Low bongo
            drums.note(ht(beat_tick(ab, 3.0), 5), 100, 60, hv(62, 5))        # High bongo
            drums.note(ht(beat_tick(ab, 3.5, swing), 6), 100, 64, hv(58, 5))  # Low conga
            for e in range(8):
                drums.note(ht(beat_tick(ab, e * 0.5, swing), 6), 80, 69, hv(40 if e % 2 == 0 else 26, 4))

    marimba.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(output_midi, [marimba, harp, rhodes, bass, clarinet, bassoon, celesta, drums], MARSH_B_BPM)
    print(f"Wrote {output_midi} (loop = {BARS * 4 * 60.0 / MARSH_B_BPM:.6f}s)")


# ===========================================================================
# 3. LAGOON B ("Starlight Drift") — Eb Major, 3/4 Waltz, 84 BPM (Ghibli magic)
# ===========================================================================
LAGOON_B_BPM = 84

LAGOON_B_CHORDS: list[tuple[int, list[int]]] = [
    # Section A (0-7): Gentle starry waltz
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),   # Ebmaj9
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("Ab2"), [n("G3"), n("Bb3"), n("C4"), n("Eb4")]),  # Abmaj9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("D4")]),   # Bb9
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),   # Gm9
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),  # Fm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),  # Bb9sus4

    # Section A' (8-15): Lush strings enter
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),   # Ebmaj9
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("Ab2"), [n("G3"), n("Bb3"), n("C4"), n("Eb4")]),  # Abmaj9
    (n("G2"),  [n("F3"), n("Bb3"), n("D4"), n("Eb4")]),  # Gm7
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),  # Fm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("D4")]),   # Bb9
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),   # Ebmaj9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),  # Bb9sus4

    # Section B (16-23): Floating celestial bridge
    (n("Ab2"), [n("G3"), n("Bb3"), n("C4"), n("Eb4")]),  # Abmaj9
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),   # Gm9
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),  # Fm9
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),   # Ebmaj9
    (n("Ab2"), [n("G3"), n("Bb3"), n("C4"), n("Eb4")]),  # Abmaj9
    (n("G2"),  [n("F3"), n("A3"), n("B3"), n("D4")]),    # G9 (magical lift!)
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("D4")]),   # Bb9

    # Section C (24-31): Full shimmering waltz
    (n("Eb2"), [n("G3"), n("Bb3"), n("D4"), n("F4")]),   # Ebmaj9
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("Ab2"), [n("G3"), n("Bb3"), n("C4"), n("Eb4")]),  # Abmaj9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("D4")]),   # Bb9
    (n("G2"),  [n("F3"), n("A3"), n("Bb3"), n("D4")]),   # Gm9
    (n("C2"),  [n("G3"), n("Bb3"), n("D4"), n("Eb4")]),  # Cm9
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),  # Fm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("D4")]),   # Bb9 -> back to Ebmaj9
]

# 3/4 waltz melody: (bar, beat_0_to_3, dur, note, vel)
LAGOON_B_VIBE_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section A (0-7)
    (0, 0.0, 1.80, "Bb4", 82), (0, 2.0, 0.90, "D5", 84),
    (1, 0.0, 1.80, "Eb5", 88), (1, 2.0, 0.90, "G5", 90),
    (2, 0.0, 1.80, "F5", 86),  (2, 2.0, 0.90, "Eb5", 82),
    (3, 0.0, 2.50, "D5", 84),
    (4, 0.0, 1.80, "D5", 84),  (4, 2.0, 0.90, "F5", 88),
    (5, 0.0, 1.80, "G5", 90),  (5, 2.0, 0.90, "Eb5", 84),
    (6, 0.0, 1.80, "C5", 84),  (6, 2.0, 0.90, "Eb5", 84),
    (7, 0.0, 2.50, "D5", 82),

    # Section A' (8-15)
    (8, 0.0, 1.00, "Bb4", 84), (8, 1.0, 0.90, "D5", 86), (8, 2.0, 0.90, "F5", 90),
    (9, 0.0, 1.80, "G5", 92),  (9, 2.0, 0.90, "Bb5", 94),
    (10, 0.0, 1.80, "Ab5", 90), (10, 2.0, 0.90, "G5", 86),
    (11, 0.0, 2.50, "F5", 86),
    (12, 0.0, 1.00, "Eb5", 86), (12, 1.0, 0.90, "F5", 88), (12, 2.0, 0.90, "G5", 90),
    (13, 0.0, 1.80, "F5", 88),  (13, 2.0, 0.90, "D5", 84),
    (14, 0.0, 2.60, "Eb5", 88),
    (15, 0.0, 2.40, "D5", 82),

    # Section B (16-23): Gentle celesta/vibe chime on beat 1 while Flute floats
    (16, 0.0, 2.00, "G5", 66), (17, 0.0, 2.00, "F5", 64),
    (18, 0.0, 2.00, "Eb5", 66), (19, 0.0, 2.00, "D5", 64),
    (20, 0.0, 2.00, "G5", 68), (21, 0.0, 2.00, "F5", 66),
    (22, 0.0, 2.00, "G5", 68), (23, 0.0, 2.00, "F5", 66),

    # Section C (24-31): Shimmering return
    (24, 0.0, 1.80, "Bb4", 86), (24, 2.0, 0.90, "D5", 88),
    (25, 0.0, 1.80, "Eb5", 92), (25, 2.0, 0.90, "G5", 94),
    (26, 0.0, 1.80, "Ab5", 92), (26, 2.0, 0.90, "G5", 88),
    (27, 0.0, 2.50, "F5", 88),
    (28, 0.0, 1.80, "D5", 86),  (28, 2.0, 0.90, "F5", 90),
    (29, 0.0, 1.80, "G5", 92),  (29, 2.0, 0.90, "Eb5", 86),
    (30, 0.0, 1.80, "C5", 86),  (30, 2.0, 0.90, "Eb5", 86),
    (31, 0.0, 2.50, "D5", 84),
]

LAGOON_B_FLUTE_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section B (16-23): Soaring Ghibli waltz flute
    (16, 0.0, 1.80, "C5", 76), (16, 2.0, 0.90, "Eb5", 78),
    (17, 0.0, 1.80, "D5", 76), (17, 2.0, 0.90, "Bb4", 74),
    (18, 0.0, 1.80, "C5", 76), (18, 2.0, 0.90, "Ab4", 72),
    (19, 0.0, 2.60, "Bb4", 74),
    (20, 0.0, 1.80, "C5", 78), (20, 2.0, 0.90, "Eb5", 80),
    (21, 0.0, 1.80, "D5", 78), (21, 2.0, 0.90, "G5", 82),
    (22, 0.0, 1.80, "Eb5", 80), (22, 2.0, 0.90, "D5", 76),
    (23, 0.0, 2.60, "F5", 78),
]


def compose_lagoon_b(output_midi: Path) -> None:
    rng = random.Random(505)
    vibe = MidiTrack("Vibraphone", 0, program=11)
    harp = MidiTrack("Orchestral Harp", 1, program=46)
    strings = MidiTrack("Slow Strings", 2, program=49)     # Lush warm strings
    choir = MidiTrack("Choir Pad", 3, program=52)          # Soft ethereal choir aahs
    bass = MidiTrack("Acoustic Bass", 4, program=32)
    flute = MidiTrack("Flute", 5, program=73)
    celesta = MidiTrack("Celesta", 6, program=8)
    drums = MidiTrack("Percussion", 9, program=None)

    mix = [
        (vibe,    94, 56, 74, 24),
        (harp,    84, 38, 76, 18),
        (strings, 56, 72, 84, 28),
        (choir,   44, 64, 90, 34),
        (bass,    86, 64, 24,  0),
        (flute,   78, 68, 76, 14),
        (celesta, 62, 92, 80, 22),
        (drums,   52, 64, 50,  0),
    ]
    for trk, vol, pan, rev, cho in mix:
        trk.cc(0, 7, vol); trk.cc(0, 10, pan); trk.cc(0, 91, rev); trk.cc(0, 93, cho)

    ht = lambda t, s=8: max(0, t + rng.randint(-s, s))
    hv = lambda v, s=4: max(1, min(127, v + rng.randint(-s, s)))

    for p in range(PASSES):
        off = p * BARS
        for bar, beat, dur, name, vel in LAGOON_B_VIBE_MELODY:
            vibe.note(ht(beat_tick_34(off + bar, beat)), int(dur * TPQ), n(name), hv(vel))
        for bar, beat, dur, name, vel in LAGOON_B_FLUTE_MELODY:
            flute.note(ht(beat_tick_34(off + bar, beat), 10), int(dur * TPQ), n(name), hv(vel))

        for bar in range(BARS):
            ab = off + bar
            root, chord = LAGOON_B_CHORDS[bar]
            sec = bar // 8

            # 3/4 flowing waltz harp (6 eighth notes per bar!)
            arp = [root + 12, chord[0], chord[1], chord[2], chord[3], chord[2]]
            for i, pitch in enumerate(arp):
                harp.note(ht(beat_tick_34(ab, i * 0.5), 6), int(0.85 * TPQ), pitch, hv(64 if i == 0 else 54))

            # Bass on beat 0 (waltz downbeat)
            bass.note(ht(beat_tick_34(ab, 0.0), 6), int(2.7 * TPQ), root, hv(78))

            # Lush slow strings in A', B, C
            if sec in (1, 2, 3):
                for pitch in (chord[0], chord[2], chord[3]):
                    strings.note(beat_tick_34(ab, 0.0), int(2.95 * TPQ), pitch, hv(48 if sec == 1 else 56, 3))

            # Ethereal choir pad in B and C
            if sec in (2, 3):
                for pitch in (chord[1], chord[3]):
                    choir.note(beat_tick_34(ab, 0.0), int(2.95 * TPQ), pitch, hv(46, 3))

            # Starry celesta twinkles on beat 2 in A' and C
            if sec in (1, 3):
                celesta.note(ht(beat_tick_34(ab, 2.0), 6), int(0.9 * TPQ), chord[3] + 12, hv(64, 4))

            # Whisper triangle every 2 bars
            if bar % 2 == 0:
                drums.note(ht(beat_tick_34(ab, 0.0), 5), 180, 81, hv(44, 4))

    vibe.add_meta(beat_tick_34(PASSES * BARS + 2, 0.0), 0x01, b"END")
    # Write 3/4 time signature in header via write_midi (tempo is exact regardless of time sig meta)
    write_midi(output_midi, [vibe, harp, strings, choir, bass, flute, celesta, drums], LAGOON_B_BPM)
    print(f"Wrote {output_midi} (loop = {BARS * 3 * 60.0 / LAGOON_B_BPM:.6f}s)")


# ===========================================================================
# 4-7. MUSICAL FANFARE STINGERS (one-shots in F Major / C Major)
# ===========================================================================
def compose_stinger_rare(path: Path) -> None:
    """Sparkly ascending harp + celesta + marimba chime (~2.2s)."""
    bpm = 132
    harp = MidiTrack("Harp", 0, program=46)
    celesta = MidiTrack("Celesta", 1, program=8)
    marimba = MidiTrack("Marimba", 2, program=12)
    for t, v, r in [(harp, 100, 68), (celesta, 108, 72), (marimba, 92, 48)]:
        t.cc(0, 7, v); t.cc(0, 91, r)

    # Fast upward Fmaj9 harp glissando + bright celesta landing
    notes = ["F4", "A4", "C5", "E5", "G5", "A5", "C6"]
    for i, nm in enumerate(notes):
        t = int(i * 0.14 * TPQ)
        harp.note(t, int(1.6 * TPQ), n(nm), 88 + i * 3)
        if i >= 2:
            celesta.note(t + 15, int(1.4 * TPQ), n(nm), 92 + i * 2)
    # Warm Fmaj7 marimba chord hit at peak
    peak = int(6 * 0.14 * TPQ)
    for nm in ("F4", "A4", "C5", "E5"):
        marimba.note(peak, int(1.2 * TPQ), n(nm), 86)
    celesta.note(peak + int(0.45 * TPQ), int(1.4 * TPQ), n("F6"), 102)
    celesta.add_meta(int(5.2 * TPQ), 0x01, b"END")
    write_midi(path, [harp, celesta, marimba], bpm)


def compose_stinger_mythic(path: Path) -> None:
    """Triumphant brass + bells + harp + timpani fanfare (~3.2s)."""
    bpm = 128
    brass = MidiTrack("Brass", 0, program=61)               # Brass Section
    bells = MidiTrack("Tubular/Glock", 1, program=9)       # Glockenspiel
    harp = MidiTrack("Harp", 2, program=46)
    strings = MidiTrack("Strings", 3, program=48)          # String Ensemble 1
    timpani = MidiTrack("Timpani", 4, program=47)          # Timpani
    for t, v, r in [(brass, 94, 60), (bells, 104, 72), (harp, 96, 68), (strings, 84, 70), (timpani, 100, 50)]:
        t.cc(0, 7, v); t.cc(0, 91, r)

    # Classic Zelda/Nintendo hero fanfare rhythm: ta-ta-ta-TAAA! (C5 - D5 - E5 - F5 -> A5!)
    fanfare = [
        (0.0, 0.30, ["C4", "F4", "C5"], 92),
        (0.35, 0.30, ["D4", "G4", "D5"], 96),
        (0.70, 0.30, ["E4", "A4", "E5"], 100),
        (1.05, 2.20, ["F4", "A4", "C5", "F5"], 112),
    ]
    for b, dur, chord, vel in fanfare:
        t = int(b * TPQ)
        for nm in chord:
            brass.note(t, int(dur * TPQ), n(nm), vel)
            strings.note(t, int((dur + 0.4) * TPQ), n(nm), vel - 12)
        bells.note(t, int((dur + 0.5) * TPQ), n(chord[-1]) + 12, vel)

    # Timpani roll & booming F2 hit
    timpani.note(int(0.0 * TPQ), int(0.3 * TPQ), n("C3"), 88)
    timpani.note(int(0.70 * TPQ), int(0.3 * TPQ), n("C3"), 96)
    timpani.note(int(1.05 * TPQ), int(1.6 * TPQ), n("F2"), 114)

    # Shimmering harp sweep on the final chord
    sweep = ["F4", "A4", "C5", "E5", "F5", "A5", "C6", "F6"]
    for i, nm in enumerate(sweep):
        harp.note(int((1.05 + i * 0.11) * TPQ), int(1.8 * TPQ), n(nm), 90 + i * 2)

    brass.add_meta(int(7.2 * TPQ), 0x01, b"END")
    write_midi(path, [brass, bells, harp, strings, timpani], bpm)


def compose_stinger_rebirth(path: Path) -> None:
    """Magical harp glissando + shimmering celesta + choir/strings swell (~3.5s)."""
    bpm = 110
    harp = MidiTrack("Harp", 0, program=46)
    celesta = MidiTrack("Celesta", 1, program=8)
    strings = MidiTrack("Slow Strings", 2, program=49)
    choir = MidiTrack("Choir", 3, program=52)
    for t, v, r in [(harp, 102, 78), (celesta, 104, 82), (strings, 84, 84), (choir, 76, 90)]:
        t.cc(0, 7, v); t.cc(0, 91, r)

    # Sweeping magical Lydian harp arpeggio (F -> G -> A -> B -> C -> E -> F -> A -> C)
    gliss = ["F3", "A3", "C4", "E4", "F4", "G4", "A4", "B4", "C5", "E5", "F5", "A5", "C6"]
    for i, nm in enumerate(gliss):
        t = int(i * 0.13 * TPQ)
        harp.note(t, int(2.2 * TPQ), n(nm), 80 + i * 2)
        if i % 2 == 0 and i >= 4:
            celesta.note(t + 12, int(2.0 * TPQ), n(nm), 88 + i)

    # Radiant Fmaj9 swell
    swell_t = int(1.2 * TPQ)
    for nm in ("F3", "C4", "E4", "G4", "A4"):
        strings.note(swell_t, int(3.0 * TPQ), n(nm), 88)
        choir.note(swell_t, int(3.0 * TPQ), n(nm), 78)
    celesta.note(int(2.2 * TPQ), int(2.2 * TPQ), n("F6"), 100)

    harp.add_meta(int(6.8 * TPQ), 0x01, b"END")
    write_midi(path, [harp, celesta, strings, choir], bpm)


def compose_stinger_reward(path: Path) -> None:
    """Cheerful 4-note marimba + glockenspiel victory jingle (~1.6s)."""
    bpm = 138
    marimba = MidiTrack("Marimba", 0, program=12)
    glock = MidiTrack("Glockenspiel", 1, program=9)
    for t, v, r in [(marimba, 104, 48), (glock, 96, 64)]:
        t.cc(0, 7, v); t.cc(0, 91, r)

    # Bright bouncy C5 - E5 - G5 - C6!
    jingle = [(0.0, 0.28, "C5", 92), (0.30, 0.28, "E5", 96), (0.60, 0.28, "G5", 100), (0.90, 1.20, "C6", 108)]
    for b, dur, nm, vel in jingle:
        t = int(b * TPQ)
        marimba.note(t, int(dur * TPQ), n(nm), vel)
        glock.note(t, int((dur + 0.35) * TPQ), n(nm), vel - 6)
    # Warm Cmaj7 support on final hit
    for nm in ("C4", "E4", "G4", "B4"):
        marimba.note(int(0.90 * TPQ), int(1.0 * TPQ), n(nm), 78)

    marimba.add_meta(int(3.8 * TPQ), 0x01, b"END")
    write_midi(path, [marimba, glock], bpm)


if __name__ == "__main__":
    out_dir = Path(__file__).parent
    compose_pond_b(out_dir / "bgm_pond_b.mid")
    compose_marsh_b(out_dir / "bgm_marsh_b.mid")
    compose_lagoon_b(out_dir / "bgm_lagoon_b.mid")
    compose_stinger_rare(out_dir / "stinger_rare_hatch.mid")
    compose_stinger_mythic(out_dir / "stinger_mythic_hatch.mid")
    compose_stinger_rebirth(out_dir / "stinger_rebirth.mid")
    compose_stinger_reward(out_dir / "stinger_reward.mid")
    print("All 7 MIDI files composed!")
