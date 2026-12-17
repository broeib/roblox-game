#!/usr/bin/env python3
"""Local Python + FFmpeg TikTok assembly tool."""

from __future__ import annotations

import argparse
import asyncio
import hashlib
import json
import os
import shutil
import subprocess
import sys
import textwrap
import wave
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
SCRIPTS_JSON = SCRIPT_DIR / "scripts.json"
CLIPS_DIR = SCRIPT_DIR / "clips"
SFX_DIR = SCRIPT_DIR / "sfx"
BUILD_DIR = SCRIPT_DIR / "build"
VO_DIR = BUILD_DIR / "vo"
OVERLAY_DIR = BUILD_DIR / "overlays"
OUT_DIR = SCRIPT_DIR / "out"

WIDTH = 1080
HEIGHT = 1920
FPS = 30
CTA_DUR = 2.0
MAX_ATEMPO = 1.35

BEAT_COLORS = {
    1: "0x2b1018",
    2: "0x102033",
    3: "0x241436",
    4: "0x0f2d2b",
    5: "0x171d38",
}

FONT_CANDIDATES = [
    "/System/Library/Fonts/Supplemental/Arial Black.ttf",
    "/System/Library/Fonts/HelveticaNeue.ttc",
]


def find_bin(preferred: str, fallback: str) -> str:
    if Path(preferred).is_file() and os.access(preferred, os.X_OK):
        return preferred
    found = shutil.which(fallback)
    if found:
        return found
    raise RuntimeError(f"Could not find {fallback} (checked {preferred} and PATH)")


def find_font() -> str:
    for p in FONT_CANDIDATES:
        if Path(p).is_file():
            return p
    raise RuntimeError(f"No suitable font found among: {FONT_CANDIDATES}")


def ffmpeg_has_drawtext(ffmpeg: str) -> bool:
    res = subprocess.run([ffmpeg, "-hide_banner", "-filters"], capture_output=True, text=True, check=False)
    for line in (res.stdout + "\n" + res.stderr).splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "drawtext":
            return True
    return False


def render_caption_png(
    out_path: Path,
    caption: str,
    font_path: str,
    placeholder_tag: str | None = None,
) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    img = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    if placeholder_tag:
        tag_font = ImageFont.truetype(font_path, 34)
        bbox = draw.textbbox((0, 0), placeholder_tag, font=tag_font, stroke_width=3)
        tw = bbox[2] - bbox[0]
        draw.text(
            ((WIDTH - tw) // 2, 120),
            placeholder_tag,
            font=tag_font,
            fill=(255, 255, 255, 150),
            stroke_width=3,
            stroke_fill=(0, 0, 0, 180),
        )

    clean = strip_non_bmp(caption)
    if clean:
        lines = textwrap.wrap(clean, width=15, break_long_words=False) or [clean]
        cap_font = ImageFont.truetype(font_path, 88)
        line_height = 108
        total_h = len(lines) * line_height
        start_y = int(HEIGHT * 0.62) - total_h // 2
        for idx, line in enumerate(lines):
            bbox = draw.textbbox((0, 0), line, font=cap_font, stroke_width=10)
            tw = bbox[2] - bbox[0]
            x = (WIDTH - tw) // 2
            y = start_y + idx * line_height
            # Drop shadow
            draw.text((x + 5, y + 5), line, font=cap_font, fill=(0, 0, 0, 180))
            # White bold text with thick black outline
            draw.text(
                (x, y),
                line,
                font=cap_font,
                fill=(255, 255, 255, 255),
                stroke_width=10,
                stroke_fill=(0, 0, 0, 255),
            )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    return out_path


def render_cta_png(out_path: Path, game_name: str, code: str, font_path: str) -> Path:
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    img = Image.new("RGB", (WIDTH, HEIGHT), (16, 16, 36))
    draw = ImageDraw.Draw(img)

    # Subtle vertical dark gradient
    for y in range(HEIGHT):
        t = abs((y / HEIGHT) - 0.48) * 2.0
        r = max(8, int(28 - 18 * t))
        g = max(8, int(26 - 16 * t))
        b = max(16, int(58 - 32 * t))
        draw.line([(0, y), (WIDTH, y)], fill=(r, g, b))

    title = strip_non_bmp(game_name).upper()
    code_txt = f"CODE: {strip_non_bmp(code).upper()}"
    sub_txt = "500 COINS + FREE RARE EGG"

    items = [
        (title, 108, (255, 255, 255), 12, int(HEIGHT * 0.38)),
        (code_txt, 92, (255, 224, 51), 10, int(HEIGHT * 0.52)),
        (sub_txt, 50, (235, 235, 245), 8, int(HEIGHT * 0.63)),
    ]
    for txt, size, color, stroke, y in items:
        fnt = ImageFont.truetype(font_path, size)
        bbox = draw.textbbox((0, 0), txt, font=fnt, stroke_width=stroke)
        tw = bbox[2] - bbox[0]
        x = (WIDTH - tw) // 2
        draw.text((x + 5, y + 5), txt, font=fnt, fill=(0, 0, 0))
        draw.text((x, y), txt, font=fnt, fill=color, stroke_width=stroke, stroke_fill=(0, 0, 0))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    return out_path


def strip_non_bmp(text: str) -> str:
    cleaned = "".join(ch for ch in text if ord(ch) <= 0xFFFF)
    return " ".join(cleaned.split()).strip()


def escape_drawtext(text: str) -> str:
    """Escape text for FFmpeg drawtext (used with expansion=none inside single quotes)."""
    # Replace straight single quote with typographic apostrophe to avoid filtergraph
    # quote-termination issues across FFmpeg versions, then escape filtergraph specials.
    s = text.replace("'", "\u2019")
    s = s.replace("\\", "\\\\")
    s = s.replace(":", "\\:")
    s = s.replace(",", "\\,")
    s = s.replace(";", "\\;")
    s = s.replace("%", "\\%")
    s = s.replace("[", "\\[")
    s = s.replace("]", "\\]")
    return s


def ffprobe_duration(ffprobe: str, path: Path) -> float:
    cmd = [
        ffprobe,
        "-v",
        "error",
        "-show_entries",
        "format=duration",
        "-of",
        "default=noprint_wrappers=1:nokey=1",
        str(path),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    val = res.stdout.strip()
    if not val or val == "N/A":
        raise RuntimeError(f"Could not determine duration for {path}")
    return float(val)


def detect_tts_backend() -> str:
    try:
        import kokoro  # noqa: F401
        return "kokoro"
    except Exception:
        pass
    try:
        import edge_tts  # noqa: F401
        return "edge-tts"
    except Exception:
        pass
    if shutil.which("edge-tts"):
        return "edge-tts-cli"
    if shutil.which("say"):
        return "say"
    raise RuntimeError("No TTS backend available (tried kokoro, edge-tts, macOS say).")


def _synth_kokoro(text: str, wav_path: Path) -> None:
    from kokoro import KPipeline  # type: ignore
    import numpy as np  # type: ignore

    pipeline = KPipeline(lang_code="a")
    chunks = []
    for _, _, audio in pipeline(text, voice="af_heart", speed=1.05):
        chunks.append(np.asarray(audio, dtype=np.float32))
    if not chunks:
        raise RuntimeError("Kokoro produced no audio")
    samples = np.concatenate(chunks)
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(str(wav_path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(24000)
        wf.writeframes(pcm.tobytes())


def _synth_edge_tts_py(text: str, raw_mp3: Path, voice: str = "en-US-GuyNeural", rate: str = "+15%") -> None:
    import edge_tts  # type: ignore

    async def _run() -> None:
        comm = edge_tts.Communicate(text=text, voice=voice, rate=rate)
        await comm.save(str(raw_mp3))

    asyncio.run(_run())


def _synth_edge_tts_cli(text: str, raw_mp3: Path, voice: str = "en-US-GuyNeural", rate: str = "+15%") -> None:
    subprocess.run(
        ["edge-tts", "--voice", voice, f"--rate={rate}", "--text", text, "--write-media", str(raw_mp3)],
        check=True,
        capture_output=True,
        text=True,
    )


def _synth_say(text: str, raw_aiff: Path) -> None:
    subprocess.run(
        ["say", "-r", "205", "-o", str(raw_aiff), text],
        check=True,
        capture_output=True,
        text=True,
    )


def synthesize_vo(
    text: str,
    video_id: int,
    shot_idx: int,
    backend: str,
    ffmpeg: str,
) -> tuple[Path, str]:
    """Generate (or reuse cached) 44.1kHz mono WAV for a shot's VO line.

    Returns (wav_path, actual_backend_used).
    """
    VO_DIR.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha1(f"{backend}|{text}".encode("utf-8")).hexdigest()[:8]
    wav_path = VO_DIR / f"v{video_id}_s{shot_idx:02d}_{backend}_{digest}.wav"
    if wav_path.is_file() and wav_path.stat().st_size > 0:
        return wav_path, backend

    order: list[str] = []
    for b in [backend, "edge-tts", "edge-tts-cli", "say"]:
        if b not in order:
            order.append(b)

    last_err: Exception | None = None
    for candidate in order:
        cand_digest = hashlib.sha1(f"{candidate}|{text}".encode("utf-8")).hexdigest()[:8]
        cand_wav = VO_DIR / f"v{video_id}_s{shot_idx:02d}_{candidate}_{cand_digest}.wav"
        if cand_wav.is_file() and cand_wav.stat().st_size > 0:
            return cand_wav, candidate
        try:
            if candidate == "kokoro":
                tmp_wav = cand_wav.with_suffix(".raw.wav")
                _synth_kokoro(text, tmp_wav)
                subprocess.run(
                    [ffmpeg, "-y", "-v", "error", "-i", str(tmp_wav), "-ar", "44100", "-ac", "1", str(cand_wav)],
                    check=True,
                )
                tmp_wav.unlink(missing_ok=True)
                return cand_wav, candidate
            elif candidate == "edge-tts":
                tmp_mp3 = cand_wav.with_suffix(".mp3")
                _synth_edge_tts_py(text, tmp_mp3)
                subprocess.run(
                    [ffmpeg, "-y", "-v", "error", "-i", str(tmp_mp3), "-ar", "44100", "-ac", "1", str(cand_wav)],
                    check=True,
                )
                tmp_mp3.unlink(missing_ok=True)
                return cand_wav, candidate
            elif candidate == "edge-tts-cli":
                if not shutil.which("edge-tts"):
                    continue
                tmp_mp3 = cand_wav.with_suffix(".mp3")
                _synth_edge_tts_cli(text, tmp_mp3)
                subprocess.run(
                    [ffmpeg, "-y", "-v", "error", "-i", str(tmp_mp3), "-ar", "44100", "-ac", "1", str(cand_wav)],
                    check=True,
                )
                tmp_mp3.unlink(missing_ok=True)
                return cand_wav, candidate
            elif candidate == "say":
                if not shutil.which("say"):
                    continue
                tmp_aiff = cand_wav.with_suffix(".aiff")
                _synth_say(text, tmp_aiff)
                subprocess.run(
                    [ffmpeg, "-y", "-v", "error", "-i", str(tmp_aiff), "-ar", "44100", "-ac", "1", str(cand_wav)],
                    check=True,
                )
                tmp_aiff.unlink(missing_ok=True)
                return cand_wav, candidate
        except Exception as exc:
            last_err = exc
            print(f"[WARN] TTS backend '{candidate}' failed on v{video_id} s{shot_idx:02d}: {exc}", file=sys.stderr)
            continue

    raise RuntimeError(f"All TTS backends failed for v{video_id} s{shot_idx:02d}: {last_err}")


def build_caption_filters(caption: str, font_path: str) -> list[str]:
    clean = strip_non_bmp(caption)
    if not clean:
        return []
    lines = textwrap.wrap(clean, width=15, break_long_words=False) or [clean]
    fontsize = 88
    line_height = 104
    total_h = len(lines) * line_height
    center_y = int(HEIGHT * 0.62)
    start_y = center_y - total_h // 2
    font_esc = escape_drawtext(font_path)
    filters: list[str] = []
    for idx, line in enumerate(lines):
        y = start_y + idx * line_height
        txt_esc = escape_drawtext(line)
        filters.append(
            f"drawtext=fontfile='{font_esc}':text='{txt_esc}':expansion=none"
            f":fontsize={fontsize}:fontcolor=white"
            f":borderw=10:bordercolor=black"
            f":shadowx=4:shadowy=4:shadowcolor=black@0.7"
            f":x=(w-text_w)/2:y={y}"
        )
    return filters


def build_cta_filter(game_name: str, code: str, font_path: str, out_label: str) -> str:
    font_esc = escape_drawtext(font_path)
    title_esc = escape_drawtext(strip_non_bmp(game_name).upper())
    code_esc = escape_drawtext(f"CODE: {strip_non_bmp(code).upper()}")
    sub_esc = escape_drawtext("500 COINS + FREE RARE EGG")

    chain = [
        f"color=c=0x141428:s={WIDTH}x{HEIGHT}:r={FPS}:d={CTA_DUR:.4f}",
        "vignette=PI/4",
        (
            f"drawtext=fontfile='{font_esc}':text='{title_esc}':expansion=none"
            f":fontsize=110:fontcolor=white:borderw=12:bordercolor=black"
            f":shadowx=5:shadowy=5:shadowcolor=black@0.8"
            f":x=(w-text_w)/2:y={int(HEIGHT * 0.38)}"
        ),
        (
            f"drawtext=fontfile='{font_esc}':text='{code_esc}':expansion=none"
            f":fontsize=94:fontcolor=0xFFE033:borderw=10:bordercolor=black"
            f":shadowx=4:shadowy=4:shadowcolor=black@0.8"
            f":x=(w-text_w)/2:y={int(HEIGHT * 0.52)}"
        ),
        (
            f"drawtext=fontfile='{font_esc}':text='{sub_esc}':expansion=none"
            f":fontsize=50:fontcolor=white:borderw=8:bordercolor=black"
            f":shadowx=3:shadowy=3:shadowcolor=black@0.7"
            f":x=(w-text_w)/2:y={int(HEIGHT * 0.63)}"
        ),
        "format=yuv420p,setsar=1",
    ]
    return ",".join(chain) + f"[{out_label}]"


def find_sfx_shot_offset(shots: list[dict[str, Any]]) -> float | None:
    offset = 0.0
    for shot in shots:
        cap_upper = str(shot.get("caption", "")).upper()
        if shot.get("beat") == 4 and ("SECRET" in cap_upper or "1 IN" in cap_upper):
            return offset
        offset += float(shot["dur"])
    return None


def assemble_video(
    video: dict[str, Any],
    game_name: str,
    music_rel: str | None,
    ffmpeg: str,
    ffprobe: str,
    font_path: str,
    use_drawtext: bool,
    tts_backend: str,
    placeholder: bool,
    dry_run: bool,
) -> dict[str, Any]:
    vid = int(video["id"])
    code = str(video["code"])
    shots: list[dict[str, Any]] = video["shots"]
    shots_dur = sum(float(s["dur"]) for s in shots)
    total_dur = shots_dur + CTA_DUR

    # Check clips
    missing_clips: list[Path] = []
    clip_paths: list[Path] = []
    for s in shots:
        p = CLIPS_DIR / s["clip"]
        clip_paths.append(p)
        if not p.is_file():
            missing_clips.append(p)

    if missing_clips and not placeholder:
        missing_str = "\n  - ".join(str(p) for p in missing_clips)
        raise FileNotFoundError(
            f"Video {vid} is missing {len(missing_clips)} clip(s) (pass --placeholder to test without clips):\n  - {missing_str}"
        )

    music_path = (SCRIPT_DIR / music_rel).resolve() if music_rel else None
    has_music = bool(music_path and music_path.is_file())
    if music_rel and not has_music:
        print(f"[WARN] Music file not found: {music_path} — proceeding without background music.", file=sys.stderr)

    sfx_path = SFX_DIR / "beat4.mp3"
    sfx_offset = find_sfx_shot_offset(shots) if sfx_path.is_file() else None

    out_mp4 = OUT_DIR / f"tiktok_{vid}.mp4"
    out_txt = OUT_DIR / f"tiktok_{vid}_caption.txt"

    if dry_run:
        print(f"=== DRY RUN: Video {vid} (code={code}) ===")
        print(f"  TTS backend: {tts_backend}")
        print(f"  Text render: {'ffmpeg drawtext' if use_drawtext else 'Pillow PNG overlay (ffmpeg lacks drawtext)'}")
        print(f"  Font:        {font_path}")
        print(f"  Music:       {music_path if has_music else 'NONE (missing)'}")
        print(f"  SFX beat4:   {f'{sfx_path} @ {sfx_offset:.2f}s' if sfx_offset is not None else 'NONE'}")
        print(f"  Output MP4:  {out_mp4}")
        print(f"  Caption TXT: {out_txt}")
        offset = 0.0
        for idx, s in enumerate(shots, start=1):
            p = CLIPS_DIR / s["clip"]
            status = "FOUND" if p.is_file() else ("PLACEHOLDER" if placeholder else "MISSING")
            print(
                f"  s{idx:02d} [{offset:5.2f}s - {offset + float(s['dur']):5.2f}s] "
                f"beat={s['beat']} clip={s['clip']} ({status}) cap={s['caption']!r} vo={s['vo']!r}"
            )
            offset += float(s["dur"])
        print(f"  CTA [{offset:5.2f}s - {total_dur:5.2f}s] {game_name.upper()} / CODE: {code.upper()}")
        print(f"  Total duration: {total_dur:.2f}s")
        return {"id": vid, "dry_run": True, "tts_backend": tts_backend}

    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # Synthesize VO per shot
    vo_entries: list[tuple[int, float, float, Path, float]] = []
    actual_backends: set[str] = set()
    offset = 0.0
    for idx, s in enumerate(shots, start=1):
        dur = float(s["dur"])
        vo_text = str(s.get("vo", "")).strip()
        if vo_text:
            wav_path, used_backend = synthesize_vo(vo_text, vid, idx, tts_backend, ffmpeg)
            actual_backends.add(used_backend)
            vo_dur = ffprobe_duration(ffprobe, wav_path)
            vo_entries.append((idx, offset, dur, wav_path, vo_dur))
        offset += dur

    # Build FFmpeg inputs & filter_complex
    inputs: list[str] = []
    filter_parts: list[str] = []
    input_idx = 0

    video_labels: list[str] = []
    font_esc = escape_drawtext(font_path)

    for idx, (s, clip_path) in enumerate(zip(shots, clip_paths), start=1):
        dur = float(s["dur"])
        beat = int(s["beat"])
        v_label = f"v{idx}"
        cap_raw = str(s.get("caption", ""))
        cap_clean = strip_non_bmp(cap_raw)
        is_placeholder = not clip_path.is_file()
        placeholder_tag = f"PLACEHOLDER: {s['clip']} (beat {beat})" if is_placeholder else None

        if not is_placeholder:
            clip_dur = ffprobe_duration(ffprobe, clip_path)
            inputs.extend(["-i", str(clip_path)])
            src_idx = input_idx
            input_idx += 1

            chain = [
                f"scale={WIDTH}:{HEIGHT}:force_original_aspect_ratio=increase",
                f"crop={WIDTH}:{HEIGHT}",
                f"fps={FPS}",
                "setsar=1",
            ]
            # Image-to-video clips open on the static reference pose; skip into the action
            # (up to 1.5s) when the clip is long enough, so no shot starts frozen.
            start = max(0.0, min(1.5, clip_dur - dur - 0.1)) if clip_dur > dur else 0.0
            if clip_dur < dur:
                pad_dur = (dur - clip_dur) + 0.5
                chain.append(f"tpad=stop_mode=clone:stop_duration={pad_dur:.4f}")
            chain.append(f"trim={start:.4f}:{start + dur:.4f}")
            chain.append("setpts=PTS-STARTPTS")
            if use_drawtext:
                chain.extend(build_caption_filters(cap_raw, font_path))
                chain.append("format=yuv420p")
                filter_parts.append(f"[{src_idx}:v]" + ",".join(chain) + f"[{v_label}]")
            elif cap_clean:
                ov_png = render_caption_png(OVERLAY_DIR / f"v{vid}_s{idx:02d}.png", cap_raw, font_path)
                inputs.extend(["-i", str(ov_png)])
                ov_idx = input_idx
                input_idx += 1
                base_lbl = f"v{idx}_base"
                filter_parts.append(f"[{src_idx}:v]" + ",".join(chain) + f"[{base_lbl}]")
                filter_parts.append(f"[{base_lbl}][{ov_idx}:v]overlay=0:0,format=yuv420p[{v_label}]")
            else:
                chain.append("format=yuv420p")
                filter_parts.append(f"[{src_idx}:v]" + ",".join(chain) + f"[{v_label}]")
        else:
            # Placeholder solid color clip
            bg = BEAT_COLORS.get(beat, "0x1a1a2e")
            if use_drawtext:
                tag = escape_drawtext(placeholder_tag or "")
                chain = [
                    f"color=c={bg}:s={WIDTH}x{HEIGHT}:r={FPS}:d={dur:.4f}",
                    (
                        f"drawtext=fontfile='{font_esc}':text='{tag}':expansion=none"
                        f":fontsize=34:fontcolor=white@0.55:borderw=3:bordercolor=black@0.7"
                        f":x=(w-text_w)/2:y=120"
                    ),
                ]
                chain.extend(build_caption_filters(cap_raw, font_path))
                chain.append("format=yuv420p,setsar=1")
                filter_parts.append(",".join(chain) + f"[{v_label}]")
            else:
                ov_png = render_caption_png(
                    OVERLAY_DIR / f"v{vid}_s{idx:02d}.png",
                    cap_raw,
                    font_path,
                    placeholder_tag=placeholder_tag,
                )
                inputs.extend(["-i", str(ov_png)])
                ov_idx = input_idx
                input_idx += 1
                base_lbl = f"v{idx}_base"
                filter_parts.append(f"color=c={bg}:s={WIDTH}x{HEIGHT}:r={FPS}:d={dur:.4f}[{base_lbl}]")
                filter_parts.append(f"[{base_lbl}][{ov_idx}:v]overlay=0:0,format=yuv420p,setsar=1[{v_label}]")

        video_labels.append(v_label)

    # CTA end-card
    cta_label = "vcta"
    if use_drawtext:
        filter_parts.append(build_cta_filter(game_name, code, font_path, cta_label))
    else:
        cta_png = render_cta_png(OVERLAY_DIR / f"v{vid}_cta.png", game_name, code, font_path)
        inputs.extend(["-loop", "1", "-t", f"{CTA_DUR:.4f}", "-r", str(FPS), "-i", str(cta_png)])
        cta_idx = input_idx
        input_idx += 1
        filter_parts.append(
            f"[{cta_idx}:v]fps={FPS},trim=0:{CTA_DUR:.4f},setpts=PTS-STARTPTS,format=yuv420p,setsar=1[{cta_label}]"
        )
    video_labels.append(cta_label)

    concat_inputs = "".join(f"[{lbl}]" for lbl in video_labels)
    filter_parts.append(f"{concat_inputs}concat=n={len(video_labels)}:v=1:a=0[vout]")

    # Audio graph: VO lines
    vo_labels: list[str] = []
    for idx, shot_offset, shot_dur, wav_path, vo_dur in vo_entries:
        inputs.extend(["-i", str(wav_path)])
        src_idx = input_idx
        input_idx += 1

        a_chain: list[str] = ["aformat=sample_fmts=fltp:sample_rates=44100:channel_layouts=stereo"]
        if vo_dur > shot_dur:
            speed = min(vo_dur / shot_dur, MAX_ATEMPO)
            a_chain.append(f"atempo={speed:.4f}")
            a_chain.append(f"atrim=0:{shot_dur:.4f}")
            a_chain.append("asetpts=PTS-STARTPTS")
        delay_ms = int(round(shot_offset * 1000))
        if delay_ms > 0:
            a_chain.append(f"adelay={delay_ms}:all=1")
        lbl = f"vo{idx}"
        filter_parts.append(f"[{src_idx}:a]" + ",".join(a_chain) + f"[{lbl}]")
        vo_labels.append(lbl)

    if vo_labels:
        if len(vo_labels) == 1:
            filter_parts.append(
                f"[{vo_labels[0]}]apad=whole_dur={total_dur:.4f},atrim=0:{total_dur:.4f},asetpts=PTS-STARTPTS[vo_bus]"
            )
        else:
            vo_in = "".join(f"[{lbl}]" for lbl in vo_labels)
            filter_parts.append(
                f"{vo_in}amix=inputs={len(vo_labels)}:duration=longest:normalize=0,"
                f"apad=whole_dur={total_dur:.4f},atrim=0:{total_dur:.4f},asetpts=PTS-STARTPTS[vo_bus]"
            )
    else:
        filter_parts.append(
            f"anullsrc=r=44100:cl=stereo,atrim=0:{total_dur:.4f},asetpts=PTS-STARTPTS[vo_bus]"
        )

    mix_streams: list[str] = []

    if has_music and music_path is not None:
        inputs.extend(["-stream_loop", "-1", "-i", str(music_path)])
        bgm_idx = input_idx
        input_idx += 1
        filter_parts.append("[vo_bus]asplit=2[vo_mix][vo_sc]")
        filter_parts.append(
            f"[{bgm_idx}:a]aformat=sample_fmts=fltp:sample_rates=44100:channel_layouts=stereo,"
            f"atrim=0:{total_dur:.4f},asetpts=PTS-STARTPTS,volume=0.25[bgm_raw]"
        )
        filter_parts.append(
            "[bgm_raw][vo_sc]sidechaincompress=threshold=0.02:ratio=6:attack=50:release=300[bgm_ducked]"
        )
        mix_streams.extend(["vo_mix", "bgm_ducked"])
    else:
        mix_streams.append("vo_bus")

    if sfx_offset is not None and sfx_path.is_file():
        inputs.extend(["-i", str(sfx_path)])
        sfx_idx = input_idx
        input_idx += 1
        delay_ms = int(round(sfx_offset * 1000))
        sfx_chain = ["aformat=sample_fmts=fltp:sample_rates=44100:channel_layouts=stereo"]
        if delay_ms > 0:
            sfx_chain.append(f"adelay={delay_ms}:all=1")
        sfx_chain.append(f"apad=whole_dur={total_dur:.4f}")
        sfx_chain.append(f"atrim=0:{total_dur:.4f}")
        sfx_chain.append("asetpts=PTS-STARTPTS")
        filter_parts.append(f"[{sfx_idx}:a]" + ",".join(sfx_chain) + "[sfx_bus]")
        mix_streams.append("sfx_bus")

    if len(mix_streams) == 1:
        filter_parts.append(
            f"[{mix_streams[0]}]loudnorm=I=-14:TP=-1.5:LRA=11,atrim=0:{total_dur:.4f},asetpts=PTS-STARTPTS[aout]"
        )
    else:
        m_in = "".join(f"[{lbl}]" for lbl in mix_streams)
        filter_parts.append(
            f"{m_in}amix=inputs={len(mix_streams)}:duration=longest:normalize=0,"
            f"loudnorm=I=-14:TP=-1.5:LRA=11,atrim=0:{total_dur:.4f},asetpts=PTS-STARTPTS[aout]"
        )

    filter_graph = ";\n".join(filter_parts)
    filter_script_path = BUILD_DIR / f"v{vid}_filter.txt"
    filter_script_path.write_text(filter_graph + "\n", encoding="utf-8")

    cmd = [
        ffmpeg,
        "-y",
        "-v",
        "warning",
        *inputs,
        "-filter_complex",
        filter_graph,
        "-map",
        "[vout]",
        "-map",
        "[aout]",
        "-c:v",
        "libx264",
        "-preset",
        "medium",
        "-crf",
        "20",
        "-pix_fmt",
        "yuv420p",
        "-r",
        str(FPS),
        "-c:a",
        "aac",
        "-b:a",
        "192k",
        "-ar",
        "44100",
        "-ac",
        "2",
        "-movflags",
        "+faststart",
        "-t",
        f"{total_dur:.4f}",
        str(out_mp4),
    ]

    print(f"[INFO] Rendering Video {vid} -> {out_mp4} (target {total_dur:.2f}s, TTS={sorted(actual_backends)})")
    subprocess.run(cmd, check=True)

    caption_text = (
        f"CAPTION:\n{video.get('caption', '')}\n\n"
        f"PINNED COMMENT:\n{video.get('pinned_comment', '')}\n"
    )
    out_txt.write_text(caption_text, encoding="utf-8")
    print(f"[INFO] Wrote {out_mp4} and {out_txt}")

    return {
        "id": vid,
        "output": str(out_mp4),
        "caption_file": str(out_txt),
        "target_dur": total_dur,
        "tts_backends": sorted(actual_backends),
    }


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Assemble TikTok videos from scripts.json using FFmpeg.")
    parser.add_argument("--video", type=int, default=None, help="Render only the video with this id (default: all).")
    parser.add_argument("--dry-run", action="store_true", help="Validate inputs and print timeline without rendering.")
    parser.add_argument(
        "--placeholder",
        action="store_true",
        help="Generate solid-color placeholder clips for any missing files in clips/.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    if not SCRIPTS_JSON.is_file():
        print(f"[ERROR] scripts.json not found at {SCRIPTS_JSON}", file=sys.stderr)
        return 1

    data = json.loads(SCRIPTS_JSON.read_text(encoding="utf-8"))
    game_name = str(data.get("game_name", "Game"))
    music_rel = data.get("music")
    videos: list[dict[str, Any]] = data.get("videos", [])

    if args.video is not None:
        videos = [v for v in videos if int(v["id"]) == args.video]
        if not videos:
            print(f"[ERROR] No video with id={args.video} found in {SCRIPTS_JSON}", file=sys.stderr)
            return 1

    ffmpeg = find_bin("/opt/homebrew/bin/ffmpeg", "ffmpeg")
    ffprobe = find_bin("/opt/homebrew/bin/ffprobe", "ffprobe")
    font_path = find_font()
    use_drawtext = ffmpeg_has_drawtext(ffmpeg)
    tts_backend = detect_tts_backend()

    for video in videos:
        try:
            assemble_video(
                video=video,
                game_name=game_name,
                music_rel=music_rel,
                ffmpeg=ffmpeg,
                ffprobe=ffprobe,
                font_path=font_path,
                use_drawtext=use_drawtext,
                tts_backend=tts_backend,
                placeholder=args.placeholder,
                dry_run=args.dry_run,
            )
        except Exception as exc:
            print(f"[ERROR] Failed on video {video.get('id')}: {exc}", file=sys.stderr)
            return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
