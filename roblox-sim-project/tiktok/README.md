# TikTok Assembly Tool

Assembles vertical 1080×1920 @30fps TikTok videos from `scripts.json` using Python 3 + FFmpeg.

## Setup (TTS)

Recommended (`edge-tts`):

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
```

Optional local neural TTS (`kokoro`, auto-selected first if installed):

```bash
.venv/bin/pip install kokoro soundfile
```

If neither `kokoro` nor `edge-tts` is available, the tool falls back to macOS `say`.

## Where to Drop Clips

Place gameplay clips in `tiktok/clips/` using these exact filenames from `scripts.json`:

### Video 1 (code: `FROGLUCK`)
- `clips/v1_s01.mp4` (1.5s) — Beat 1: RUN.
- `clips/v1_s02.mp4` (1.5s) — Beat 1: THE EGG THIEF
- `clips/v1_s03.mp4` (2.0s) — Beat 2: weakest player on the server
- `clips/v1_s04.mp4` (2.0s) — Beat 2: 1 frog. 3 coins.
- `clips/v1_s05.mp4` (2.0s) — Beat 3: THEN THEY TOOK EVERYTHING
- `clips/v1_s06.mp4` (2.0s) — Beat 3: empty plot
- `clips/v1_s07.mp4` (2.0s) — Beat 4: last coin...
- `clips/v1_s08.mp4` (2.5s) — Beat 4: 1 IN 1,000 SECRET
- `clips/v1_s09.mp4` (2.0s) — Beat 5: now EVERYONE wants it
- `clips/v1_s10.mp4` (2.5s) — Beat 5: (end shot before CTA)

### Video 2 (code: `SECRETFROG`)
- `clips/v2_s01.mp4` (1.5s) — Beat 1: 100 EGGS.
- `clips/v2_s02.mp4` (1.5s) — Beat 1: 0 LUCK.
- `clips/v2_s03.mp4` (2.0s) — Beat 2: common. common. common.
- `clips/v2_s04.mp4` (2.0s) — Beat 2: server is laughing
- `clips/v2_s05.mp4` (2.0s) — Beat 3: egg 99: COMMON
- `clips/v2_s06.mp4` (2.0s) — Beat 3: egg 100: COMMON
- `clips/v2_s07.mp4` (2.0s) — Beat 4: egg 101...
- `clips/v2_s08.mp4` (2.5s) — Beat 4: SECRET 1/1000
- `clips/v2_s09.mp4` (2.0s) — Beat 5: who's laughing now
- `clips/v2_s10.mp4` (2.5s) — Beat 5: (end shot before CTA)

### Video 3 (code: `MOCHIWIN`)
- `clips/v3_s01.mp4` (1.5s) — Beat 1: GET OUT OF THE WAY
- `clips/v3_s02.mp4` (1.5s) — Beat 1: rebirth or lose it all
- `clips/v3_s03.mp4` (2.0s) — Beat 2: everyone had legendaries
- `clips/v3_s04.mp4` (2.0s) — Beat 2: i had... this guy
- `clips/v3_s05.mp4` (2.0s) — Beat 3: rebirthed. lost every coin
- `clips/v3_s06.mp4` (2.0s) — Beat 3: 0 coins
- `clips/v3_s07.mp4` (2.0s) — Beat 4: one. last. egg.
- `clips/v3_s08.mp4` (2.5s) — Beat 4: THE CROWN FROG
- `clips/v3_s09.mp4` (2.0s) — Beat 5: whole server came to look
- `clips/v3_s10.mp4` (2.5s) — Beat 5: (end shot before CTA)

Optional audio:
- Background music: path configured in `scripts.json` (`../audio/bgm_loop.mp3`).
- Beat-4 reveal SFX: `tiktok/sfx/beat4.mp3` (triggered on the first beat-4 shot whose caption contains `SECRET` or `1 IN`).

## Usage

```bash
# Dry-run timeline check (no render)
.venv/bin/python assemble_tiktok.py --video 1 --dry-run --placeholder

# Test end-to-end with solid-color placeholders for missing clips
.venv/bin/python assemble_tiktok.py --video 1 --placeholder

# Render a specific video using real clips
.venv/bin/python assemble_tiktok.py --video 1

# Render all videos in scripts.json
.venv/bin/python assemble_tiktok.py
```

Outputs are written to `out/tiktok_<id>.mp4` and `out/tiktok_<id>_caption.txt`. Cached VO audio is stored in `build/vo/`.

> Note: If your FFmpeg build includes `drawtext` (libfreetype), captions are burned via `drawtext`; otherwise (e.g., Homebrew's default FFmpeg 9 bottle), `assemble_tiktok.py` automatically renders transparent PNG overlays with Pillow and composites them via FFmpeg `overlay`.
