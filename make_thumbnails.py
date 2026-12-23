#!/usr/bin/env python3
"""Pick the best-looking moments of a finished video and save them as
YouTube thumbnail options: each as a full-size 4K JPG and a 1280x720 JPG
(YouTube's recommended thumbnail size, well under its 2 MB limit), plus an
overview sheet of all of them, numbered left to right, top to bottom.

    python make_thumbnails.py "C:\\path\\video.mp4" [--count 8]

How it chooses: it looks at a frame every few seconds through the video
(the first 40 minutes are plenty for a looping sequence), scores each for
colour and sharpness - so crossfade moments, which are a soft blend of two
clips, and very dark or washed-out frames score low - then keeps the best
ones, at least a minute apart so the options differ.
"""

import argparse
import os
import shutil
import subprocess
import sys

import numpy as np

SW, SH = 320, 180            # size the candidates are scored at


def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=width,height:format=duration", "-of", "default=nw=1", path],
                         capture_output=True, text=True).stdout
    vals = dict(line.split("=", 1) for line in out.split() if "=" in line)
    return int(vals["width"]), int(vals["height"]), float(vals["duration"])


def grab_small(path, t):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.3f}", "-i", path, "-frames:v", "1",
                          "-vf", f"scale={SW}:{SH}:flags=area", "-f", "rawvideo", "-pix_fmt", "rgb24",
                          "-"], capture_output=True).stdout
    if len(raw) != SW * SH * 3:
        return None
    return np.frombuffer(raw, np.uint8).reshape(SH, SW, 3).astype(np.float32)


def scores(img):
    r, g, b = img[..., 0], img[..., 1], img[..., 2]
    rg, yb = r - g, 0.5 * (r + g) - b
    colour = np.sqrt(rg.std() ** 2 + yb.std() ** 2) + 0.3 * np.sqrt(rg.mean() ** 2 + yb.mean() ** 2)
    grey = img @ np.array([0.299, 0.587, 0.114], np.float32)
    lap = (-4 * grey[1:-1, 1:-1] + grey[:-2, 1:-1] + grey[2:, 1:-1]
           + grey[1:-1, :-2] + grey[1:-1, 2:])
    sharp = np.log1p(lap.var())
    return colour, sharp, grey.mean()


def main(argv=None):
    ap = argparse.ArgumentParser(description="Make YouTube thumbnail options from a video.")
    ap.add_argument("video")
    ap.add_argument("--count", type=int, default=8, help="how many options (default 8)")
    ap.add_argument("--every", type=float, default=5.0, help="seconds between candidates looked at")
    ap.add_argument("--span", type=float, default=2400.0, help="how much of the video to look through (s)")
    ap.add_argument("--gap", type=float, default=60.0, help="minimum seconds between chosen moments")
    ap.add_argument("--out", default=None, help="folder for the JPGs")
    args = ap.parse_args(argv)

    if not os.path.isfile(args.video):
        print(f"Video not found: {args.video}")
        return 1
    if not shutil.which("ffmpeg"):
        print("ffmpeg not found. Run setup.bat in the PortalMachine folder first.")
        return 1
    w, h, dur = probe(args.video)
    span = min(dur, args.span)
    times = np.arange(3.0, max(span - 3.0, 3.5), args.every)
    name = os.path.splitext(os.path.basename(args.video))[0]
    out = args.out or os.path.join(os.path.dirname(os.path.abspath(args.video)), f"{name}_thumbnails")
    os.makedirs(out, exist_ok=True)
    print(f"video      {args.video}  ({w}x{h}, {dur / 60:.0f} min)")
    print(f"looking at {len(times)} moments in the first {span / 60:.0f} minutes ...")

    found = []
    for i, t in enumerate(times):
        img = grab_small(args.video, t)
        if img is not None:
            found.append((t, *scores(img)))
        sys.stdout.write(f"\r  {i + 1}/{len(times)}")
        sys.stdout.flush()
    print()
    if not found:
        print("Couldn't read frames from this video.")
        return 1
    a = np.array(found)
    z = lambda x: (x - x.mean()) / (x.std() + 1e-6)          # noqa: E731
    lum = a[:, 3]
    total = z(a[:, 1]) + z(a[:, 2]) - np.clip((35 - lum) / 10, 0, None) - np.clip((lum - 190) / 10, 0, None)
    picks = []
    for k in np.argsort(-total):
        if all(abs(a[k, 0] - a[j, 0]) >= args.gap for j in picks):
            picks.append(k)
        if len(picks) == args.count:
            break
    picks.sort(key=lambda k: a[k, 0])

    fit = "scale=3840:2160:force_original_aspect_ratio=increase:flags=lanczos,crop=3840:2160"
    thumbs = []
    for n, k in enumerate(picks, 1):
        t = a[k, 0]
        stamp = f"{int(t) // 3600}h{int(t) % 3600 // 60:02d}m{int(t) % 60:02d}s"
        big = os.path.join(out, f"{n}_{name}_{stamp}_4k.jpg")
        small = os.path.join(out, f"{n}_{name}_{stamp}_thumbnail_1280x720.jpg")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{t:.3f}", "-i", args.video, "-frames:v", "1",
                        "-vf", fit, "-q:v", "2", big], check=True)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", big, "-vf",
                        "scale=1280:720:flags=lanczos", "-q:v", "2", small], check=True)
        q = 2
        while os.path.getsize(small) > 1.9e6 and q < 10:     # YouTube's limit is 2 MB
            q += 2
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", big, "-vf",
                            "scale=1280:720:flags=lanczos", "-q:v", str(q), small], check=True)
        thumbs.append(small)
        print(f"  option {n}: {stamp.replace('h', ':').replace('m', ':').rstrip('s')}")

    # overview: every option side by side, numbered in reading order
    cols = 4 if len(thumbs) > 6 else 3 if len(thumbs) > 2 else len(thumbs)
    rows = -(-len(thumbs) // cols)
    sheet = os.path.join(out, f"0_{name}_overview.jpg")
    ins = sum((["-i", p] for p in thumbs), [])
    pads = len(thumbs) < rows * cols
    layout = "|".join(f"{(i % cols) * 480}_{(i // cols) * 270}" for i in range(len(thumbs)))
    filt = ";".join(f"[{i}]scale=480:270[s{i}]" for i in range(len(thumbs)))
    filt += ";" + "".join(f"[s{i}]" for i in range(len(thumbs)))
    filt += f"xstack=inputs={len(thumbs)}:layout={layout}" + (":fill=black" if pads else "")
    if len(thumbs) > 1:
        subprocess.run(["ffmpeg", "-y", "-v", "error", *ins, "-filter_complex", filt,
                        "-frames:v", "1", "-q:v", "2", sheet], check=True)
    print(f"\nsaved      {len(picks)} options (4K + 1280x720) in {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
