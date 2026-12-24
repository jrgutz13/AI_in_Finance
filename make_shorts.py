#!/usr/bin/env python3
"""Cut vertical (9:16) YouTube Shorts out of a long video and lay a guided
breathing animation over them, in the style of meditatewithfractals.com: a
circle that grows as you breathe in, holds, and shrinks as you breathe out,
with INHALE / HOLD / EXHALE inside it.

    python make_shorts.py "C:\\path\\long video.mp4" [--count 10] [--music song.mp3]

Half the Shorts guide 4-7-8 breathing (in 4 s, hold 7 s, out 8 s: 9 rounds,
2:51) and half box breathing (in 4, hold 4, out 4, hold 4: 11 rounds, 2:56),
alternating. Each ends exactly at the end of a round, under 3 minutes.

Footage: the long video from Enhance Clips is one sequence repeated, so the
tool first finds how long that sequence is (from the keyframes, in about a
minute) and spreads the Shorts across it, so they don't show the same
footage. The centre of the frame is used (a 16:9 video cropped to 9:16).

Music: the video's own sound by default. --music takes a song, which every
Short uses from its start, or a folder of songs, which the Shorts take in
turn (Short 1 the first song, Short 2 the second ...). A song shorter than
the Short repeats. Faded in and out either way.

Saved in output\\<video name>_shorts\\ as  01_4-7-8_breathing.mp4 ...
"""

import argparse
import os
import re
import shutil
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
W, H, FPS = 1080, 1920, 24
OY = 200                       # the overlay band starts this far down the frame
OH = 1300                      # ... and is this tall
CY = 700                       # circle centre inside the band (y = 900 on screen)
R0 = 190                       # circle radius at rest; it grows to 1.5x

PATTERNS = {
    "478": {"title": "title_478", "name": "4-7-8_breathing", "rounds": 9,
            "phases": [("INHALE", 4, "help_nose", "grow"), ("HOLD", 7, "help_hold", "full"),
                       ("EXHALE", 8, "help_mouth", "shrink")]},
    "box": {"title": "title_box", "name": "box_breathing", "rounds": 11,
            "phases": [("INHALE", 4, "help_nose", "grow"), ("HOLD", 4, "help_hold", "full"),
                       ("EXHALE", 4, "help_slow", "shrink"), ("HOLD", 4, "help_rest", "rest")]},
}


# ---------------------------------------------------------------------------
# the breathing overlay
# ---------------------------------------------------------------------------

def ease(x):
    """CSS ease-in-out, cubic-bezier(.42, 0, .58, 1)."""
    x = min(max(x, 0.0), 1.0)
    lo, hi = 0.0, 1.0
    for _ in range(30):                      # solve bezier x(s) = x for s
        s = (lo + hi) / 2
        bx = 3 * (1 - s) ** 2 * s * 0.42 + 3 * (1 - s) * s * s * 0.58 + s ** 3
        lo, hi = (s, hi) if bx < x else (lo, s)
    return 3 * (1 - s) * s * s + s ** 3


class Overlay:
    def __init__(self, kind):
        self.p = PATTERNS[kind]
        z = np.load(os.path.join(HERE, "shorts_assets", "breath_text.npz"))
        self.spr = {}
        for k in z.files:
            a = z[k].astype(np.float32) / 255
            a[..., :3] *= a[..., 3:4]            # premultiply
            self.spr[k] = a
        self.cycle = sum(d for _, d, _, _ in self.p["phases"])
        yy, xx = np.mgrid[0:OH, 0:W].astype(np.float32)
        self.r = np.hypot(xx - W / 2, yy - CY)

    def phase_at(self, t):
        t %= self.cycle
        b = 0.0
        for i, ph in enumerate(self.p["phases"]):
            if t < b + ph[1]:
                return i, t - b
            b += ph[1]
        return len(self.p["phases"]) - 1, self.p["phases"][-1][1]

    def scale_at(self, t):
        i, tau = self.phase_at(t)
        kind, d = self.p["phases"][i][3], self.p["phases"][i][1]
        e = ease(tau / d)
        return {"grow": e, "full": 1.0, "shrink": 1 - e, "rest": 0.0}[kind]

    def put(self, img, key, cx, cy, alpha):
        if alpha <= 0.002:
            return
        s = self.spr[key]
        h, w = s.shape[:2]
        x0, y0 = int(round(cx - w / 2)), int(round(cy - h / 2))
        img[y0:y0 + h, x0:x0 + w] = s * alpha + img[y0:y0 + h, x0:x0 + w] * (1 - s[..., 3:4] * alpha)

    def frame(self, t):
        img = np.zeros((OH, W, 4), np.float32)
        k = self.scale_at(t)                        # 0 at rest .. 1 full
        R = R0 * (1 + 0.5 * k)
        op = 0.62 + 0.33 * k                        # the site: opacity .5 -> .9
        col = np.array([1.0, 1.0, 1.0]) * (1 - k) + np.array([100, 200, 255]) / 255 * k
        dist = np.abs(self.r - R)
        ring = np.clip(3.2 - dist, 0, 1)            # ~6 px crisp line
        glow = np.exp(-dist / 16) * (0.18 + 0.30 * k)
        a = np.clip(ring * op + glow * (1 - ring), 0, 1)
        # a faint dark disc inside the circle helps the words stand out
        inner = np.clip((R - 4 - self.r) / 30, 0, 1) * 0.22
        img[..., :3] = col * (ring * op + glow * (1 - ring))[..., None]
        img[..., 3] = a + inner * (1 - a)

        # the label: the old one fades out as the new one fades in
        i, tau = self.phase_at(t)
        phases = self.p["phases"]
        lab = phases[i][0]
        new_a = min(max((tau - 0.35) / 0.3, 0), 1)
        if tau < 0.3:
            self.put(img, phases[i - 1][0], W / 2, CY, (1 - tau / 0.3) * min(1, op + 0.1))
        self.put(img, lab, W / 2, CY, new_a * min(1, op + 0.1))

        a = img[..., 3:4]
        rgb = np.where(a > 1e-5, img[..., :3] / np.maximum(a, 1e-5), 0)   # straight alpha
        return np.clip(np.dstack([rgb, a]) * 255 + 0.5, 0, 255).astype(np.uint8)


def build_cycle(kind, path):
    """One breathing round as a short transparent video (looped while encoding)."""
    ov = Overlay(kind)
    n = int(round(ov.cycle * FPS))
    p = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgba",
                          "-s", f"{W}x{OH}", "-r", str(FPS), "-i", "-", "-c:v", "qtrle", path],
                         stdin=subprocess.PIPE)
    for f in range(n):
        p.stdin.write(ov.frame(f / FPS).tobytes())
        if f % FPS == 0 or f == n - 1:
            sys.stdout.write(f"\r  drawing the {kind} breathing guide: {f + 1}/{n}")
            sys.stdout.flush()
    p.stdin.close()
    if p.wait() != 0:
        raise RuntimeError("ffmpeg failed while writing the breathing guide")
    print()
    return ov.cycle


# ---------------------------------------------------------------------------
# the footage
# ---------------------------------------------------------------------------

def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_type",
                          "-of", "default=nw=1", path], capture_output=True, text=True).stdout
    dur = float(re.search(r"duration=([\d.]+)", out).group(1))
    return dur, "codec_type=audio" in out


def sequence_length(path, look=2700.0):
    """The long video repeats one sequence; find its length by matching
    keyframes (decoding only keyframes is fast). None if nothing repeats."""
    cmd = ["ffmpeg", "-v", "info", "-skip_frame", "nokey", "-t", str(look), "-i", path,
           "-vf", "scale=48:27:flags=area,showinfo", "-fps_mode", "passthrough",
           "-f", "rawvideo", "-pix_fmt", "gray", "-"]
    r = subprocess.run(cmd, capture_output=True)
    times = [float(x) for x in re.findall(rb"pts_time:([\d.]+)", r.stderr)]
    fr = np.frombuffer(r.stdout, np.uint8)
    n = min(len(times), len(fr) // (48 * 27))
    if n < 20:
        return None
    imgs = fr[:n * 48 * 27].reshape(n, -1).astype(np.int16)
    times = np.array(times[:n])
    lags = []
    for i in range(0, n, max(1, n // 60)):
        later = np.where(times > times[i] + 90)[0]
        if not len(later):
            continue
        diff = np.abs(imgs[later] - imgs[i]).mean(1)
        j = later[np.argmin(diff)]
        if diff.min() < 0.6:
            lags.append(round(times[j] - times[i], 1))
    if len(lags) < 5:
        return None
    vals, counts = np.unique(lags, return_counts=True)
    best = vals[np.argmax(counts)]
    return float(best) if counts.max() >= len(lags) * 0.5 else None


def encode_short(video, start, length, cycle_mov, out, has_audio, xpos=0.5, music=None):
    fade_out = length - 1.5
    vf = (f"[0:v]crop=ih*9/16:ih:(iw-ih*9/16)*{xpos:.3f}:0,scale={W}:{H}:flags=lanczos,fps={FPS},setsar=1[b];"
          f"[1:v]format=rgba,fade=t=in:st=0:d=1.5:alpha=1,fade=t=out:st={length - 2.5:.3f}:d=1.5:alpha=1[o];"
          f"[b][o]overlay=0:{OY}:shortest=0:eof_action=pass,"
          f"fade=t=in:st=0:d=1,fade=t=out:st={fade_out:.3f}:d=1.5,format=yuv420p[v]")
    cmd = ["ffmpeg", "-y", "-v", "error", "-stats", "-ss", f"{start:.3f}", "-t", f"{length:.3f}", "-i", video,
           "-stream_loop", "-1", "-i", cycle_mov]
    if music:
        cmd += ["-stream_loop", "-1", "-i", music]
    cmd += ["-filter_complex", vf, "-map", "[v]"]
    if music or has_audio:
        cmd += ["-map", "2:a:0" if music else "0:a:0", "-af", f"afade=t=in:st=0:d=1.5,afade=t=out:st={fade_out:.3f}:d=1.5",
                "-c:a", "aac", "-b:a", "192k"]
    # quality 18 with a 12 Mbit/s ceiling: well above what YouTube keeps, and
    # a 3-minute Short stays under ~270 MB even on very busy footage
    cmd += ["-c:v", "libx264", "-preset", "medium", "-crf", "18", "-maxrate", "12M", "-bufsize", "24M",
            "-g", str(FPS * 2),
            "-r", str(FPS), "-t", f"{length:.3f}", "-movflags", "+faststart", out + ".part.mp4"]
    subprocess.run(cmd, check=True)
    os.replace(out + ".part.mp4", out)


def fmt(s):
    s = int(round(s))
    return f"{s // 3600}:{s % 3600 // 60:02d}:{s % 60:02d}"


def main(argv=None):
    ap = argparse.ArgumentParser(description="Make breathing-guide YouTube Shorts from a long video.")
    ap.add_argument("video")
    ap.add_argument("--count", type=int, default=10)
    ap.add_argument("--out", default=None, help="folder for the Shorts")
    ap.add_argument("--music", default=None, help="a song, or a folder of songs, instead of the video's sound")
    ap.add_argument("--only", type=int, default=None, help=argparse.SUPPRESS)
    args = ap.parse_args(argv)
    if not os.path.isfile(args.video):
        print(f"Video not found: {args.video}")
        return 1
    if not shutil.which("ffmpeg"):
        print("ffmpeg not found. Run setup.bat in the PortalMachine folder first.")
        return 1

    songs = []
    if args.music:
        m = args.music.strip().strip('"')
        if os.path.isdir(m):
            key = lambda f: [int(x) if x.isdigit() else x.lower() for x in re.split(r"(\d+)", f)]  # noqa: E731
            songs = [os.path.join(m, f) for f in sorted(os.listdir(m), key=key)
                     if f.lower().endswith((".mp3", ".wav", ".m4a", ".aac", ".flac", ".ogg"))]
        elif os.path.isfile(m):
            songs = [m]
        if not songs:
            print(f"Music not found: {m}")
            return 1
    name = os.path.splitext(os.path.basename(args.video))[0]
    out_dir = args.out or os.path.join(HERE, "output", f"{name}_shorts")
    os.makedirs(out_dir, exist_ok=True)
    dur, has_audio = probe(args.video)
    print(f"video      {args.video} ({fmt(dur)})")
    print("finding where the clip sequence starts repeating ...")
    seq = sequence_length(args.video)
    span = min(seq, dur) if seq else dur
    print(f"sequence   {fmt(seq)} long, then it repeats" if seq else "sequence   no repeat found - using the whole video")

    kinds = ["478" if i % 2 == 0 else "box" for i in range(args.count)]
    plan = []
    lengths = {k: PATTERNS[k]["rounds"] * sum(p[1] for p in PATTERNS[k]["phases"]) for k in PATTERNS}
    longest = max(lengths.values())
    room = max(span - longest - 20, 0)
    overlap = args.count * longest > span - 20
    if overlap:
        print(f"note       {args.count} Shorts of ~3 min need {fmt(args.count * longest)} of footage but the "
              f"sequence is {fmt(span)}: some footage appears in more than one Short, so those\n"
              f"           Shorts show a different part of the frame (left / centre / right)")
    for i, k in enumerate(kinds):
        start = 10 + (room * i / (args.count - 1) if args.count > 1 else 0)
        xpos = [0.5, 0.15, 0.85][i % 3] if overlap else 0.5
        plan.append((i + 1, k, start, lengths[k], xpos))

    cycles = {}
    for k in sorted(set(kinds)):
        mov = os.path.join(out_dir, f"_guide_{k}.mov")
        if not os.path.exists(mov):
            build_cycle(k, mov + ".part.mov")
            os.replace(mov + ".part.mov", mov)
        cycles[k] = mov

    for n, k, start, length, xpos in plan:
        if args.only and n != args.only:
            continue
        out = os.path.join(out_dir, f"{n:02d}_{PATTERNS[k]['name']}.mp4")
        if os.path.exists(out):
            print(f"[{n}/{len(plan)}] {os.path.basename(out)} already made - skipped")
            continue
        print(f"[{n}/{len(plan)}] {os.path.basename(out)}: footage from {fmt(start)} to "
              f"{fmt(start + length)}, {length // 60}:{length % 60:02d} long")
        song = songs[(n - 1) % len(songs)] if songs else None
        if song:
            print(f"           music: {os.path.basename(song)}")
        encode_short(args.video, start, length, cycles[k], out, has_audio, xpos, song)
    for mov in cycles.values():
        os.remove(mov)
    print(f"\ndone       {len(plan)} Shorts in {out_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
