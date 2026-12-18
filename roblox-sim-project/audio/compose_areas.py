#!/usr/bin/env python3
"""
Procedural MIDI composer for Mochi Frogs area tracks:
  1. Marsh  ("Mossy Grove")   — D Dorian, 98 BPM, 32-bar seamless loop
  2. Lagoon ("Moonlit Pond")  — Ab Major, 88 BPM, 32-bar seamless loop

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
# 1. MARSH ("Mossy Grove") — D Dorian, 98 BPM, earthy/jazzy cozy swamp
# ===========================================================================
MARSH_BPM = 98

MARSH_CHORDS: list[tuple[int, list[int]]] = [
    # Section A (0-7): Warm Dorian sway
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),   # Dm9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("E4")]),   # G13
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),   # Dm9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("D4")]),   # G9
    (n("C2"), [n("E3"), n("G3"), n("B3"), n("D4")]),   # Cmaj9
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("F#4")]),  # Em9 (lush lift)
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),  # A9 (turnaround to Dm)

    # Section A' (8-15): Fuller texture with kalimba echoes
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),   # Dm9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("E4")]),   # G13
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),   # Fmaj9
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),   # Dm9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("D4")]),   # G9
    (n("C2"), [n("E3"), n("G3"), n("B3"), n("D4")]),   # Cmaj9
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),  # A9

    # Section B (16-23): Misty ocarina bridge
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("E4")]),   # Fmaj7
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),   # Dm9
    (n("C2"), [n("E3"), n("G3"), n("B3"), n("D4")]),   # Cmaj9
    (n("Bb2"), [n("F3"), n("A3"), n("C4"), n("D4")]),  # Bbmaj9 (magical marsh color)
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("D4")]),   # G9
    (n("A2"), [n("G3"), n("A3"), n("D4"), n("E4")]),   # A7sus4

    # Section C (24-31): Cozy ensemble groove & turnaround
    (n("D2"), [n("F3"), n("A3"), n("C4"), n("E4")]),   # Dm9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("E4")]),   # G13
    (n("C2"), [n("E3"), n("G3"), n("B3"), n("D4")]),   # Cmaj9
    (n("F2"), [n("E3"), n("A3"), n("C4"), n("G4")]),   # Fmaj9
    (n("E2"), [n("G3"), n("B3"), n("D4"), n("E4")]),   # Em7
    (n("A2"), [n("G3"), n("B3"), n("C4"), n("E4")]),   # Am9
    (n("G2"), [n("F3"), n("A3"), n("B3"), n("D4")]),   # G9
    (n("A2"), [n("G3"), n("B3"), n("C#4"), n("E4")]),  # A9 -> back to Dm9
]

# Vibraphone lead (bar, beat, dur, note, vel)
MARSH_VIBE_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section A (0-7)
    (0, 0.0, 0.75, "A4", 82),
    (0, 1.0, 0.45, "C5", 86),
    (0, 1.5, 0.90, "E5", 90),
    (0, 3.0, 0.75, "D5", 84),

    (1, 0.0, 0.90, "B4", 84),
    (1, 1.5, 0.45, "A4", 80),
    (1, 2.0, 1.40, "G4", 82),

    (2, 0.0, 0.45, "F4", 80),
    (2, 0.5, 0.45, "A4", 84),
    (2, 1.0, 0.75, "C5", 88),
    (2, 2.0, 0.45, "D5", 86),
    (2, 2.5, 0.45, "C5", 82),
    (2, 3.0, 0.80, "A4", 84),

    (3, 0.0, 1.20, "B4", 86),
    (3, 1.5, 0.85, "D5", 88),
    (3, 3.0, 0.75, "B4", 80),

    (4, 0.0, 0.90, "E5", 90),
    (4, 1.0, 0.45, "D5", 84),
    (4, 1.5, 0.90, "C5", 86),
    (4, 3.0, 0.75, "B4", 82),

    (5, 0.0, 1.20, "C5", 86),
    (5, 1.5, 0.45, "B4", 82),
    (5, 2.0, 1.30, "A4", 84),

    (6, 0.0, 0.75, "B4", 84),
    (6, 1.0, 0.45, "D5", 88),
    (6, 1.5, 0.90, "F#5", 90),
    (6, 3.0, 0.75, "E5", 86),

    (7, 0.0, 1.40, "E5", 88),
    (7, 2.0, 0.85, "C#5", 82),
    (7, 3.0, 0.75, "A4", 78),

    # Section A' (8-15)
    (8, 0.0, 0.75, "A4", 84),
    (8, 1.0, 0.45, "C5", 88),
    (8, 1.5, 0.90, "E5", 92),
    (8, 3.0, 0.75, "F5", 90),

    (9, 0.0, 0.85, "E5", 88),
    (9, 1.0, 0.45, "D5", 84),
    (9, 1.5, 1.40, "B4", 84),

    (10, 0.0, 0.75, "C5", 86),
    (10, 1.0, 0.45, "E5", 90),
    (10, 1.5, 0.90, "G5", 94),
    (10, 3.0, 0.75, "E5", 86),

    (11, 0.0, 0.90, "D5", 86),
    (11, 1.5, 0.45, "B4", 82),
    (11, 2.0, 1.40, "G4", 82),

    (12, 0.0, 0.45, "A4", 84),
    (12, 0.5, 0.45, "C5", 88),
    (12, 1.0, 0.75, "D5", 90),
    (12, 2.0, 0.45, "E5", 88),
    (12, 2.5, 0.45, "D5", 84),
    (12, 3.0, 0.80, "C5", 86),

    (13, 0.0, 1.20, "B4", 86),
    (13, 1.5, 0.85, "A4", 82),
    (13, 2.5, 0.90, "B4", 84),

    (14, 0.0, 1.40, "D5", 88),
    (14, 2.0, 1.40, "C5", 84),

    (15, 0.0, 1.20, "C#5", 84),
    (15, 1.5, 0.85, "B4", 80),
    (15, 2.5, 0.90, "A4", 80),

    # Section B (16-23): Gentle vibraharp chord accents while Ocarina leads
    (16, 2.5, 0.90, "C5", 64),
    (17, 2.5, 0.90, "B4", 62),
    (18, 2.5, 0.90, "A4", 64),
    (19, 2.5, 0.90, "G4", 62),
    (20, 2.5, 0.90, "D5", 66),
    (21, 2.5, 0.90, "C5", 64),
    (22, 2.5, 0.90, "B4", 66),
    (23, 2.0, 0.75, "D5", 68),
    (23, 3.0, 0.75, "C5", 70),

    # Section C (24-31): Return with warm groove
    (24, 0.0, 0.75, "A4", 86),
    (24, 1.0, 0.45, "C5", 90),
    (24, 1.5, 0.90, "E5", 94),
    (24, 3.0, 0.75, "D5", 88),

    (25, 0.0, 0.85, "B4", 86),
    (25, 1.0, 0.45, "D5", 90),
    (25, 1.5, 1.40, "E5", 92),

    (26, 0.0, 0.85, "D5", 88),
    (26, 1.0, 0.45, "C5", 86),
    (26, 1.5, 0.90, "B4", 86),
    (26, 3.0, 0.75, "G4", 82),

    (27, 0.0, 0.75, "A4", 86),
    (27, 1.0, 0.45, "C5", 90),
    (27, 1.5, 1.40, "G5", 94),

    (28, 0.0, 0.85, "E5", 90),
    (28, 1.0, 0.45, "D5", 86),
    (28, 1.5, 1.40, "B4", 86),

    (29, 0.0, 0.75, "C5", 88),
    (29, 1.0, 0.45, "B4", 84),
    (29, 1.5, 1.40, "A4", 86),

    (30, 0.0, 0.75, "B4", 86),
    (30, 1.0, 0.45, "D5", 90),
    (30, 1.5, 0.90, "E5", 92),
    (30, 3.0, 0.75, "D5", 86),

    (31, 0.0, 1.20, "C#5", 86),
    (31, 1.5, 0.85, "B4", 82),
    (31, 2.5, 0.90, "A4", 80),
]

MARSH_OCARINA_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section B (16-23): Breezy, woody ocarina melody
    (16, 0.0, 1.30, "E5", 76),
    (16, 1.5, 0.45, "G5", 80),
    (16, 2.0, 1.60, "A5", 82),

    (17, 0.0, 0.90, "G5", 78),
    (17, 1.0, 0.45, "E5", 74),
    (17, 1.5, 1.80, "D5", 76),

    (18, 0.0, 0.90, "C5", 76),
    (18, 1.0, 0.45, "D5", 78),
    (18, 1.5, 0.45, "E5", 80),
    (18, 2.0, 1.50, "G5", 80),

    (19, 0.0, 1.40, "E5", 78),
    (19, 1.5, 1.60, "D5", 74),

    (20, 0.0, 1.30, "F5", 80),
    (20, 1.5, 0.45, "E5", 78),
    (20, 2.0, 1.60, "D5", 80),

    (21, 0.0, 0.90, "C5", 78),
    (21, 1.0, 0.45, "D5", 80),
    (21, 1.5, 1.80, "E5", 82),

    (22, 0.0, 0.90, "D5", 80),
    (22, 1.0, 0.45, "B4", 76),
    (22, 1.5, 1.80, "A4", 76),

    (23, 0.0, 2.40, "A4", 76),

    # Section C (24-31): Soft echoes on bars 25, 27, 29, 31
    (25, 2.0, 1.40, "G5", 64),
    (27, 2.0, 1.40, "A5", 64),
    (29, 2.0, 1.40, "E5", 62),
    (31, 0.0, 2.20, "E5", 60),
]


def compose_marsh(output_midi: Path) -> None:
    rng = random.Random(101)

    vibe = MidiTrack("Vibraphone", 0, program=11)
    rhodes = MidiTrack("Rhodes EP", 1, program=4)
    bass = MidiTrack("Fretless Bass", 2, program=35)
    kalimba = MidiTrack("Kalimba", 3, program=108)
    ocarina = MidiTrack("Ocarina", 4, program=79)
    pizz = MidiTrack("Pizzicato", 5, program=45)
    drums = MidiTrack("Percussion", 9, program=None)

    mix = [
        (vibe,    102, 58, 56, 18),
        (rhodes,   78, 76, 60, 26),
        (bass,     98, 64, 22,  0),
        (kalimba,  68, 92, 62, 18),
        (ocarina,  76, 68, 68, 12),
        (pizz,     72, 36, 48,  8),
        (drums,    74, 64, 34,  0),
    ]
    for trk, vol, pan, rev, cho in mix:
        trk.cc(0, 7, vol)
        trk.cc(0, 10, pan)
        trk.cc(0, 91, rev)
        trk.cc(0, 93, cho)

    swing = 0.055  # Laid-back jazzy marsh swing

    def ht(t: int, spread: int = 8) -> int:
        return max(0, t + rng.randint(-spread, spread))

    def hv(v: int, spread: int = 5) -> int:
        return max(1, min(127, v + rng.randint(-spread, spread)))

    for p in range(PASSES):
        bar_off = p * BARS

        for bar, beat, dur, name, vel in MARSH_VIBE_MELODY:
            vibe.note(ht(beat_tick(bar_off + bar, beat, swing), 7), int(dur * TPQ), n(name), hv(vel, 4))

        for bar, beat, dur, name, vel in MARSH_OCARINA_MELODY:
            ocarina.note(ht(beat_tick(bar_off + bar, beat, swing), 10), int(dur * TPQ), n(name), hv(vel, 4))

        for bar in range(BARS):
            abs_bar = bar_off + bar
            root, chord = MARSH_CHORDS[bar]
            section = bar // 8

            # Rhodes warm jazzy comping (beat 0 sustained + gentle syncopated stab on 2.5)
            t0 = ht(beat_tick(abs_bar, 0.0), 8)
            for idx, pitch in enumerate(chord):
                rhodes.note(t0 + idx * 14, int(2.2 * TPQ), pitch, hv(64, 4))
            t2 = ht(beat_tick(abs_bar, 2.5, swing), 8)
            for idx, pitch in enumerate(chord):
                rhodes.note(t2 + idx * 12, int(1.3 * TPQ), pitch, hv(54, 4))

            # Fretless bass: smooth swampy pulse
            fifth = root + 7 if (root + 7) <= n("D3") else root - 5
            next_root = MARSH_CHORDS[(bar + 1) % BARS][0]
            approach = next_root - 1 if next_root > root else next_root + 2
            bass.note(ht(beat_tick(abs_bar, 0.0), 6), int(1.6 * TPQ), root, hv(86, 4))
            bass.note(ht(beat_tick(abs_bar, 2.0), 6), int(1.2 * TPQ), fifth, hv(78, 4))
            if bar % 2 == 1:
                bass.note(ht(beat_tick(abs_bar, 3.5, swing), 6), int(0.45 * TPQ), approach, hv(72, 4))

            # Kalimba watery ripples in A', B, C
            if section in (1, 2, 3):
                for step_i, b_pos in enumerate([0.5, 1.5, 2.5, 3.5]):
                    pitch = chord[step_i % len(chord)] + 12
                    kalimba.note(ht(beat_tick(abs_bar, b_pos, swing), 7), int(0.45 * TPQ), pitch, hv(58, 5))

            # Pizzicato frog hops in A, A', C
            if section in (0, 1, 3) and bar % 2 == 0:
                pizz.note(ht(beat_tick(abs_bar, 1.5, swing), 6), int(0.22 * TPQ), chord[1] + 12, hv(72, 5))
                pizz.note(ht(beat_tick(abs_bar, 2.0), 6), int(0.22 * TPQ), chord[2] + 12, hv(76, 5))

            # Organic marsh percussion: soft kick, congas (62=Mute Hi Conga, 63=Open Hi Conga, 64=Low Conga), shaker, woodblock
            drums.note(ht(beat_tick(abs_bar, 0.0), 5), 120, 36, hv(64, 4))
            drums.note(ht(beat_tick(abs_bar, 2.5, swing), 6), 120, 36, hv(50, 4))
            drums.note(ht(beat_tick(abs_bar, 1.0), 5), 100, 37, hv(54, 4))  # Rim
            drums.note(ht(beat_tick(abs_bar, 3.0), 5), 100, 64, hv(64, 5))  # Low conga
            drums.note(ht(beat_tick(abs_bar, 3.5, swing), 6), 100, 63, hv(58, 5))  # Hi conga
            if bar % 2 == 1:
                drums.note(ht(beat_tick(abs_bar, 1.5, swing), 6), 90, 77, hv(60, 5))  # Lo woodblock
                drums.note(ht(beat_tick(abs_bar, 2.0), 6), 90, 76, hv(62, 5))        # Hi woodblock
            for eighth in range(8):
                b = eighth * 0.5
                drums.note(ht(beat_tick(abs_bar, b, swing), 6), 80, 69, hv(42 if eighth % 2 == 0 else 28, 4))

    vibe.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(output_midi, [vibe, rhodes, bass, kalimba, ocarina, pizz, drums], MARSH_BPM)
    loop_sec = BARS * 4 * 60.0 / MARSH_BPM
    print(f"Wrote {output_midi} ({BARS} bars x {PASSES} passes @ {MARSH_BPM} BPM, loop = {loop_sec:.6f}s)")


# ===========================================================================
# 2. LAGOON ("Moonlit Pond") — Ab Major, 88 BPM, starry nocturnal magic
# ===========================================================================
LAGOON_BPM = 88

LAGOON_CHORDS: list[tuple[int, list[int]]] = [
    # Section A (0-7): Shimmering moonlit sway
    (n("Ab2"), [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Abmaj7
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Fm9
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),   # Dbmaj9
    (n("Eb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),  # Eb9sus4
    (n("Ab2"), [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Abmaj7
    (n("C2"),  [n("Eb3"), n("G3"), n("Bb3"), n("D4")]),   # Cm9
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),   # Dbmaj9
    (n("Eb2"), [n("G3"), n("Bb3"), n("Db4"), n("F4")]),   # Eb9

    # Section A' (8-15): Deeper glow with music box sparkles
    (n("Ab2"), [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Abmaj7
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Fm9
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),   # Dbmaj9
    (n("C2"),  [n("Eb3"), n("G3"), n("Bb3"), n("C4")]),   # Cm7
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),   # Bbm9
    (n("Eb2"), [n("G3"), n("Bb3"), n("Db4"), n("F4")]),   # Eb9
    (n("Ab2"), [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Abmaj7
    (n("Eb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),  # Eb9sus4

    # Section B (16-23): Floating starry pan-flute bridge
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),   # Dbmaj9
    (n("C2"),  [n("Eb3"), n("G3"), n("Bb3"), n("D4")]),   # Cm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),   # Bbm9
    (n("Ab2"), [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Abmaj7
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),   # Dbmaj9
    (n("C2"),  [n("E3"), n("G3"), n("Bb3"), n("D4")]),    # C9 (warm dreamy lift!)
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Fm9
    (n("Eb2"), [n("F3"), n("Ab3"), n("Bb3"), n("Db4")]),  # Eb9sus4

    # Section C (24-31): Luminous moonlit return
    (n("Ab2"), [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Abmaj7
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Fm9
    (n("Db2"), [n("F3"), n("Ab3"), n("C4"), n("Eb4")]),   # Dbmaj9
    (n("Eb2"), [n("G3"), n("Bb3"), n("Db4"), n("F4")]),   # Eb9
    (n("C2"),  [n("Eb3"), n("G3"), n("Bb3"), n("D4")]),   # Cm9
    (n("F2"),  [n("Eb3"), n("G3"), n("Ab3"), n("C4")]),   # Fm9
    (n("Bb2"), [n("F3"), n("Ab3"), n("C4"), n("Db4")]),   # Bbm9
    (n("Eb2"), [n("G3"), n("Bb3"), n("Db4"), n("F4")]),   # Eb9 -> back to Abmaj7
]

LAGOON_CELESTA_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section A (0-7): Delicate starry bell motif
    (0, 0.0, 0.90, "C5", 82),
    (0, 1.0, 0.90, "Eb5", 86),
    (0, 2.0, 1.40, "G5", 90),
    (0, 3.5, 0.45, "F5", 80),

    (1, 0.0, 1.40, "Eb5", 84),
    (1, 1.5, 0.45, "C5", 78),
    (1, 2.0, 1.60, "Ab4", 80),

    (2, 0.0, 0.90, "Bb4", 82),
    (2, 1.0, 0.90, "C5", 84),
    (2, 2.0, 1.40, "Eb5", 88),
    (2, 3.5, 0.45, "F5", 82),

    (3, 0.0, 1.80, "Eb5", 86),
    (3, 2.0, 1.50, "Db5", 80),

    (4, 0.0, 0.90, "C5", 82),
    (4, 1.0, 0.90, "Eb5", 86),
    (4, 2.0, 1.40, "Ab5", 92),
    (4, 3.5, 0.45, "G5", 84),

    (5, 0.0, 1.40, "G5", 86),
    (5, 1.5, 0.45, "F5", 82),
    (5, 2.0, 1.60, "Eb5", 84),

    (6, 0.0, 0.90, "F5", 86),
    (6, 1.0, 0.90, "Eb5", 84),
    (6, 2.0, 1.40, "C5", 82),

    (7, 0.0, 1.60, "Bb4", 82),
    (7, 2.0, 1.40, "G4", 76),

    # Section A' (8-15): Higher twinkling shimmer
    (8, 0.0, 0.90, "C5", 84),
    (8, 1.0, 0.90, "Eb5", 88),
    (8, 2.0, 0.90, "G5", 92),
    (8, 3.0, 0.90, "Ab5", 94),

    (9, 0.0, 1.40, "G5", 88),
    (9, 1.5, 0.45, "Eb5", 82),
    (9, 2.0, 1.60, "C5", 82),

    (10, 0.0, 0.90, "F5", 86),
    (10, 1.0, 0.90, "Eb5", 84),
    (10, 2.0, 1.40, "C5", 84),
    (10, 3.5, 0.45, "Db5", 80),

    (11, 0.0, 1.60, "Eb5", 86),
    (11, 2.0, 1.40, "Bb4", 80),

    (12, 0.0, 0.90, "C5", 84),
    (12, 1.0, 0.90, "Db5", 86),
    (12, 2.0, 1.40, "F5", 90),
    (12, 3.5, 0.45, "Eb5", 84),

    (13, 0.0, 1.60, "Db5", 86),
    (13, 2.0, 1.40, "Bb4", 82),

    (14, 0.0, 1.80, "C5", 86),
    (14, 2.0, 1.60, "Eb5", 84),

    (15, 0.0, 2.40, "Db5", 82),

    # Section B (16-23): Gentle high starlight bells while Pan Flute leads
    (16, 2.0, 1.40, "Ab5", 66),
    (17, 2.0, 1.40, "G5", 64),
    (18, 2.0, 1.40, "F5", 66),
    (19, 2.0, 1.40, "Eb5", 64),
    (20, 2.0, 1.40, "Ab5", 68),
    (21, 2.0, 1.40, "G5", 66),
    (22, 2.0, 1.40, "C6", 68),
    (23, 2.0, 1.40, "Bb5", 66),

    # Section C (24-31): Luminous return
    (24, 0.0, 0.90, "C5", 86),
    (24, 1.0, 0.90, "Eb5", 90),
    (24, 2.0, 1.40, "G5", 94),
    (24, 3.5, 0.45, "Ab5", 90),

    (25, 0.0, 1.40, "G5", 88),
    (25, 1.5, 0.45, "F5", 84),
    (25, 2.0, 1.60, "Eb5", 86),

    (26, 0.0, 0.90, "F5", 88),
    (26, 1.0, 0.90, "Ab5", 92),
    (26, 2.0, 1.40, "G5", 88),

    (27, 0.0, 1.60, "F5", 88),
    (27, 2.0, 1.40, "Eb5", 84),

    (28, 0.0, 0.90, "D5", 84),
    (28, 1.0, 0.90, "Eb5", 88),
    (28, 2.0, 1.40, "G5", 90),

    (29, 0.0, 1.40, "Ab5", 92),
    (29, 1.5, 0.45, "G5", 86),
    (29, 2.0, 1.60, "Eb5", 84),

    (30, 0.0, 0.90, "F5", 86),
    (30, 1.0, 0.90, "Eb5", 84),
    (30, 2.0, 1.40, "Db5", 84),

    (31, 0.0, 1.60, "Bb4", 82),
    (31, 2.0, 1.40, "G4", 78),
]

LAGOON_FLUTE_MELODY: list[tuple[int, float, float, str, int]] = [
    # Section B (16-23): Dreamy moonlit pan-flute
    (16, 0.0, 1.80, "F5", 74),
    (16, 2.0, 1.60, "Eb5", 72),

    (17, 0.0, 1.40, "D5", 72),
    (17, 1.5, 0.45, "Eb5", 74),
    (17, 2.0, 1.60, "G5", 76),

    (18, 0.0, 1.80, "F5", 74),
    (18, 2.0, 1.60, "Db5", 72),

    (19, 0.0, 2.80, "C5", 72),

    (20, 0.0, 1.40, "F5", 76),
    (20, 1.5, 0.45, "Ab5", 78),
    (20, 2.0, 1.60, "G5", 76),

    (21, 0.0, 1.80, "E5", 76),
    (21, 2.0, 1.60, "G5", 78),

    (22, 0.0, 1.80, "Ab5", 78),
    (22, 2.0, 1.60, "G5", 74),

    (23, 0.0, 2.80, "F5", 74),

    # Section C (24-31): Soft floating harmony cushions
    (24, 2.0, 1.80, "Eb5", 58),
    (26, 2.0, 1.80, "C5", 58),
    (28, 2.0, 1.80, "Bb4", 58),
    (30, 2.0, 1.80, "Ab4", 56),
]


def compose_lagoon(output_midi: Path) -> None:
    rng = random.Random(202)

    celesta = MidiTrack("Celesta", 0, program=8)
    harp = MidiTrack("Orchestral Harp", 1, program=46)
    rhodes = MidiTrack("Rhodes EP", 2, program=4)
    pad = MidiTrack("Warm Pad", 3, program=89)
    bass = MidiTrack("Acoustic Bass", 4, program=32)
    panflute = MidiTrack("Pan Flute", 5, program=75)
    musicbox = MidiTrack("Music Box", 6, program=10)
    drums = MidiTrack("Percussion", 9, program=None)

    mix = [
        (celesta,   98, 56, 72, 24),
        (harp,      82, 40, 74, 18),
        (rhodes,    70, 78, 66, 28),
        (pad,       54, 64, 84, 34),
        (bass,      88, 64, 24,  0),
        (panflute,  76, 70, 76, 16),
        (musicbox,  58, 94, 78, 22),
        (drums,     56, 64, 48,  0),
    ]
    for trk, vol, pan, rev, cho in mix:
        trk.cc(0, 7, vol)
        trk.cc(0, 10, pan)
        trk.cc(0, 91, rev)
        trk.cc(0, 93, cho)

    def ht(t: int, spread: int = 8) -> int:
        return max(0, t + rng.randint(-spread, spread))

    def hv(v: int, spread: int = 4) -> int:
        return max(1, min(127, v + rng.randint(-spread, spread)))

    for p in range(PASSES):
        bar_off = p * BARS

        for bar, beat, dur, name, vel in LAGOON_CELESTA_MELODY:
            celesta.note(ht(beat_tick(bar_off + bar, beat), 7), int(dur * TPQ), n(name), hv(vel, 4))

        for bar, beat, dur, name, vel in LAGOON_FLUTE_MELODY:
            panflute.note(ht(beat_tick(bar_off + bar, beat), 10), int(dur * TPQ), n(name), hv(vel, 4))

        for bar in range(BARS):
            abs_bar = bar_off + bar
            root, chord = LAGOON_CHORDS[bar]
            section = bar // 8

            # Flowing Orchestral Harp eighth-note water ripples
            arp = [root + 12, chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[0]]
            for step_i, pitch in enumerate(arp):
                b = step_i * 0.5
                vel = 66 if step_i in (0, 4) else 54
                harp.note(ht(beat_tick(abs_bar, b), 6), int(0.85 * TPQ), pitch, hv(vel, 4))

            # Rhodes lush sustained chords
            t0 = ht(beat_tick(abs_bar, 0.0), 8)
            for idx, pitch in enumerate(chord):
                rhodes.note(t0 + idx * 16, int(3.8 * TPQ), pitch, hv(60, 4))

            # Warm Pad in A', B, C (floating night sky)
            if section in (1, 2, 3):
                for pitch in (chord[0], chord[2], chord[3]):
                    pad.note(beat_tick(abs_bar, 0.0), int(3.95 * TPQ), pitch, hv(48 if section == 1 else 54, 3))

            # Deep, breathing acoustic bass (half-notes)
            fifth = root + 7 if (root + 7) <= n("Eb3") else root - 5
            bass.note(ht(beat_tick(abs_bar, 0.0), 6), int(1.9 * TPQ), root, hv(80, 4))
            bass.note(ht(beat_tick(abs_bar, 2.0), 6), int(1.8 * TPQ), fifth, hv(70, 4))

            # Starry Music Box twinkle in A' and C
            if section in (1, 3):
                musicbox.note(ht(beat_tick(abs_bar, 1.5), 6), int(0.6 * TPQ), chord[2] + 12, hv(62, 5))
                musicbox.note(ht(beat_tick(abs_bar, 3.0), 6), int(0.8 * TPQ), chord[3] + 12, hv(66, 5))

            # Ultra-gentle nocturnal percussion: soft triangle (81=Open Triangle), soft shaker (70), muted rim (37)
            if bar % 2 == 0:
                drums.note(ht(beat_tick(abs_bar, 0.0), 5), 160, 81, hv(46, 4))  # Triangle sparkle
            drums.note(ht(beat_tick(abs_bar, 2.0), 6), 100, 37, hv(40, 4))      # Soft rim
            for q in (0.5, 1.5, 2.5, 3.5):
                drums.note(ht(beat_tick(abs_bar, q), 6), 80, 70, hv(30, 4))     # Whisper shaker

    celesta.add_meta(beat_tick(PASSES * BARS + 2, 0.0), 0x01, b"END")
    write_midi(output_midi, [celesta, harp, rhodes, pad, bass, panflute, musicbox, drums], LAGOON_BPM)
    loop_sec = BARS * 4 * 60.0 / LAGOON_BPM
    print(f"Wrote {output_midi} ({BARS} bars x {PASSES} passes @ {LAGOON_BPM} BPM, loop = {loop_sec:.6f}s)")


if __name__ == "__main__":
    out_dir = Path(__file__).parent
    compose_marsh(out_dir / "bgm_marsh.mid")
    compose_lagoon(out_dir / "bgm_lagoon.mid")
