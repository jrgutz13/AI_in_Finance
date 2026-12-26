"""Crash-safe rendering for long videos.

Long renders are split into ~10-minute parts, each written as a finished
MPEG-TS segment. A manifest.json in the parts folder records the settings
and which parts are done. If the machine shuts off mid-render, running with
--resume (or answering the prompt in make_video.bat) re-renders only the
part that was interrupted and everything after it — hours of finished work
survive. When all parts exist they are joined (stream copy, no quality
loss), the music is muxed in, and the parts folder is deleted.

Everything is deterministic from the seed, so a resumed render is
bit-identical to what an uninterrupted one would have produced."""

import glob
import json
import math
import os
import shutil
import subprocess

import numpy as np

from .renderer import decode_audio, encode, looped_audio_args

MANIFEST = "manifest.json"


def parts_dir_for(out_path):
    return out_path.rsplit(".", 1)[0] + "_parts"


def rendered_length(settings):
    """Seconds actually rendered: one loop of a looping video, else all of it."""
    return settings.get("loop") or settings["duration"]


def plan_parts(duration, part_length):
    """List of (start, end) covering [0, duration)."""
    spans = []
    t = 0.0
    while t < duration:
        spans.append((t, min(t + part_length, duration)))
        t += part_length
    return spans


def write_manifest(pdir, settings, done):
    tmp = os.path.join(pdir, MANIFEST + ".tmp")
    with open(tmp, "w") as f:
        json.dump({"settings": settings, "done": sorted(done)}, f, indent=1)
    os.replace(tmp, os.path.join(pdir, MANIFEST))


def load_manifest(pdir):
    with open(os.path.join(pdir, MANIFEST)) as f:
        data = json.load(f)
    return data["settings"], set(data["done"])


def find_unfinished(output_dir="output"):
    """Most recently touched parts folder with a manifest, or None."""
    candidates = glob.glob(os.path.join(output_dir, "*_parts", MANIFEST))
    if not candidates:
        return None
    return os.path.dirname(max(candidates, key=os.path.getmtime))


def _probe_pair(path, t, gap):
    """Two small grey frames, `gap` seconds apart, starting near t. Decodes
    from well before t: a seek that lands after the last keyframe of a
    segment returns nothing even though the picture is there."""
    back = max(t - 15.0, 0.0)
    cmd = ["ffmpeg", "-v", "error"] + (["-ss", f"{back:.2f}"] if back > 0 else [])
    raw = subprocess.run(cmd + ["-i", path, "-ss", f"{t - back:.2f}", "-vf",
                                f"fps={1.0 / gap:.4f},scale=160:90:flags=area", "-frames:v", "2",
                                "-f", "rawvideo", "-pix_fmt", "gray", "-"],
                         capture_output=True).stdout
    n = 160 * 90
    if len(raw) < 2 * n:
        return None
    f = np.frombuffer(raw[:2 * n], np.uint8).astype(np.float32)
    return f[:n], f[n:]


def part_problem(path, seconds):
    """None if a finished part looks right, else what is wrong with it.
    After a laptop sleeps, a render can lose the graphics card and race
    through black or frozen frames; an interrupted write can leave an empty
    or short file. Looks at five spots: the picture must exist and move."""
    if not os.path.isfile(path) or os.path.getsize(path) == 0:
        return "the file is empty"
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                          "-of", "csv=p=0", path], capture_output=True, text=True).stdout.strip()
    try:
        length = float(out)
    except ValueError:
        return "the file can't be read"
    if length < seconds - 1.0:
        return f"it is too short ({length:.0f} of {seconds:.0f} seconds)"
    if seconds < 1.5:
        return None
    gap = min(1.0, seconds / 6)
    for f in (0.02, 0.25, 0.5, 0.75, 0.97):
        t = f * max(seconds - 3 * gap, 0.0)
        pair = _probe_pair(path, t, gap)
        if pair is None:
            return "part of the picture is missing"
        if np.abs(pair[0] - pair[1]).mean() < 0.01:
            return f"the picture is black or frozen around {t / 60:.1f} minutes in"
    return None


def render_parts(renderer, frame_fn, settings, done_cb=None):
    """Renders all missing parts. Returns the parts dir."""
    out = settings["out"]
    pdir = parts_dir_for(out)
    os.makedirs(pdir, exist_ok=True)
    spans = plan_parts(rendered_length(settings), settings["part_length"] or 600.0)
    try:
        _, done = load_manifest(pdir)
    except FileNotFoundError:
        done = set()
    # resuming: make sure the finished parts really are fine, redo any that aren't
    if done:
        print("checking the finished parts...")
        for i in sorted(done):
            t0, t1 = spans[i]
            problem = part_problem(os.path.join(pdir, f"part_{i:05d}.ts"), t1 - t0)
            print(f"  part {i + 1}/{len(spans)}  " + (f"BAD: {problem} - it will be rendered again"
                                                     if problem else "ok"))
            if problem:
                done.discard(i)
    write_manifest(pdir, settings, done)

    for i, (t0, t1) in enumerate(spans):
        if i in done:
            continue
        part_path = os.path.join(pdir, f"part_{i:05d}.ts")
        encode(renderer, frame_fn, t1 - t0, settings["fps"], part_path,
               codec=settings["codec"], crf=settings["crf"],
               preset=settings["preset"], maxrate_mbps=settings["maxrate"],
               t_start=t0, container="ts",
               label=f"part {i + 1}/{len(spans)}  ")
        problem = part_problem(part_path, t1 - t0)
        marker = part_path + ".retry"
        if problem and not os.path.exists(marker):
            open(marker, "w").close()
            raise SystemExit(f"\nPart {i + 1} did not come out right: {problem}.\n"
                             "This can happen when the computer sleeps during a render. The parts\n"
                             "before it are safe: start again and answer Y to finish this video.")
        if problem:                     # the same twice: not a sleep glitch
            print(f"NOTE: part {i + 1} may have a problem: {problem}. Have a look at the result.")
        done.add(i)
        write_manifest(pdir, settings, done)
        if done_cb:
            done_cb(len(done), len(spans))
    return pdir


def join_parts(settings):
    """Concatenates finished parts into the final mp4, muxes audio, and
    removes the parts folder."""
    out = settings["out"]
    pdir = parts_dir_for(out)
    spans = plan_parts(rendered_length(settings), settings["part_length"] or 600.0)
    listfile = os.path.join(pdir, "list.txt")
    # a looping video plays its parts through again until it is full length
    repeats = math.ceil(settings["duration"] / rendered_length(settings) - 1e-9)
    with open(listfile, "w") as f:
        for _ in range(repeats):
            for i in range(len(spans)):
                f.write(f"file 'part_{i:05d}.ts'\n")

    audio = settings.get("audio")
    cmd = ["ffmpeg", "-y", "-loglevel", "error",
           "-f", "concat", "-safe", "0", "-i", listfile]
    a_in, a_out = [], []
    if audio:
        wav = decode_audio(audio, os.path.join(pdir, "music.wav"))
        a_in, a_out = looped_audio_args(wav, settings["duration"])
    cmd += a_in + ["-map", "0:v"] + a_out
    cmd += ["-c:v", "copy"]
    # faststart makes ffmpeg rewrite the whole file through a temp copy at
    # the end — that needs ANOTHER final-file-sized chunk of disk on top of
    # the parts + the final file. Only ask for it when that clearly fits
    # (it only helps direct progressive playback; YouTube re-encodes anyway).
    parts_bytes = sum(
        os.path.getsize(os.path.join(pdir, f"part_{i:05d}.ts"))
        for i in range(len(spans))) * repeats
    free = shutil.disk_usage(os.path.dirname(os.path.abspath(out)) or ".").free
    if free > parts_bytes * 2.4:
        cmd += ["-movflags", "+faststart"]
    else:
        print("(skipping faststart remux to stay inside free disk space)")
    cmd += ["-t", f"{settings['duration']:.3f}", out]
    subprocess.run(cmd, check=True)
    shutil.rmtree(pdir, ignore_errors=True)
