# Portal Machine

A video generator for long-form psychedelic visuals: portal tunnels,
kaleidoscopes, infinite zooms of many kinds, wormholes, mandalas, and
Refik Anadol-style data sculptures — 23 styles in all. It renders videos of
any length (3-hour meditation videos included), and every run produces a
completely different video. No stock footage, no licensing.

Everything is rendered procedurally on the GPU with GLSL shaders and piped
straight into ffmpeg.

## Easiest way (Windows)

1. Install **Python 3.12** from https://www.python.org/downloads/windows/
   (the graphics packages need 3.10–3.13; 3.14+ is too new for them). On the
   first installer screen, check **"Add python.exe to PATH"**.
2. Double-click **`setup.bat`** (one time only — installs everything else).
3. Double-click **`make_video.bat`**, type a length like `3h`, pick a style
   and resolution, optionally drag a music file into the window, press Enter.

The finished MP4 appears in the `output` folder along with a chapters file
for the YouTube description.

## Setup (Mac / Linux / manual)

Requires Python 3.9+, ffmpeg, and OpenGL (any desktop GPU works; on headless
Linux, Mesa works too).

```bash
pip install -r requirements.txt
# ffmpeg: https://ffmpeg.org/download.html  (or: apt install ffmpeg / brew install ffmpeg)
```

## Quick start

```bash
# 60-second 1080p test video with a random seed
python3 generate.py

# 3 hours of one continuously evolving spiral dive, with music
python3 generate.py --duration 3h --scenes spiral_dive --audio music.mp3

# 4K mix of everything
python3 generate.py --duration 3h --resolution 3840x2160 --audio music.mp3
```

Each run prints its seed and writes `output/portal_<seed>.mp4` plus a
`..._chapters.txt` file with YouTube-ready chapter timestamps.

## Two modes: continuous vs. montage

- **One style** (e.g. `--scenes wormhole`, or picking a single style in the
  Windows menu) renders in **continuous mode**: a single unbroken flight that
  never restarts. The motion runs forever while the shape and colors *drift*
  slowly between random waypoints, so the video keeps evolving but has no
  cuts or re-blends. Every video draws fresh random waypoints, so no two
  renders evolve the same way.
- **A mix of styles** (the default, or the "Mix of everything" menu option)
  renders in **montage mode**: random 7–10 second clips of different styles
  crossfaded together for variety.

Add `--clips` to force montage mode for a single style, or `--continuous`
to force a single-style continuous render.

## Scenes

| scene | look |
| --- | --- |
| `neon_tunnel` | glowing neon polygon portals flying past, like a laser tunnel |
| `kaleidoscope` | razor-sharp stained-glass kaleidoscope with sparkle |
| `fractal_zoom` | continuous zoom into bubbling fractal foam |
| `wormhole` | flight down an organic textured tube with luminous rings |
| `mandala` | crisp geometric mandala with pulsing rings and petals |
| `hyperdrive` | warp-speed light streaks over a nebula, star dust, chromatic core |
| `liquid` | slow liquid-marble flow, sometimes kaleido-folded |
| `machine_dream` | Refik Anadol-style churning cloud of a million data-particles |
| `data_wind` | luminous streamlines flowing through invisible turbulence |
| `machine_bloom` | Anadol "Unsupervised" style: a living bloom of particle pigment |
| `data_tide` | Anadol ocean style: rolling waves of luminous particles |
| `spiral_dive` | true infinite zoom down a logarithmic spiral |
| `droste_zoom` | endless rings of glowing gems growing from the center |
| `infinite_flower` | petals bloom from the center forever, golden-angle turned |
| `julia_dive` | dive into a morphing Julia fractal with electric tendrils |
| `nested_squares` | hypnotic hard-edged polygons nesting out of the center |
| `vortex` | whirlpool of glowing filaments spiraling outward forever |
| `galaxy_dive` | flying into a spiral galaxy: arms, dust lanes, star streams |
| `ripple_dive` | soft luminous ripples gliding out of infinite depth |
| `neon_stars` | floating through deep space past glowing neon outline stars; far stars soft and out of focus |
| `neon_star_tunnel` | flying down a winding, twisting tunnel of glowing neon star outlines |
| `rainbow_square_tunnel` | flying down a spiraling tunnel of glowing rainbow neon squares |
| `living_wormhole` | cinematic: gliding through a 3D volume of glowing gas that keeps changing shape and color, with stars and nebulas beyond |
| `portals` | Portals Compilation: one endless flight through 60 very different portals, a minute each; the next one is always in sight ahead |
| `halloween_tunnel` | spooky winding tunnel of neon jack-o'-lanterns with scary carved faces, embers and a foggy moon |

`living_wormhole` is the heaviest scene: every pixel marches a ray through a
real 3D volume of gas, and a lens pass adds bloom, a film tone curve and
grain. Above 1440p it is computed at 2/3 size and enlarged (add `--sharp` to
compute every pixel, over twice as slow). It is left out of the mix.

`portals` works the same way (3D, lens pass, `--loop 1h`). Its 60 portals are
listed by number in `portal_machine/portals.py`; change `ORDER` there to fly
through them in another order or to leave some out. It writes a
`..._chapters.txt` with every portal's name and time to paste into a YouTube
description.

With `--loop 1h` (what `make_video.bat` uses) it renders one hour whose last
frame flows exactly into its first, and repeats it to fill `--duration`: a
3-hour video takes the render time of one hour. Shorter videos ignore it.

On a laptop with two graphics chips, double-click `use_graphics_card.bat`
once so Windows runs Python on the fast one. Every render prints which chip
it is using (`graphics ...`).

All traveling scenes fly FORWARD (into the screen / toward the viewer), and
the infinite-zoom scenes use periodic/bounded math, so they can run
for hours without ever repeating or degrading.

Adding a scene = dropping a new `.glsl` file in `portal_machine/scenes/` and
registering it (with the ranges its random parameters are drawn from) in
`portal_machine/scenes/__init__.py`. Helpers (`pal`, `fbm`, `rot`, …) come
from `common.glsl`; four generic uniforms `u_p1..u_p4` carry the randomness.

## Weekly 3D videos (Blender)

Custom 3D videos made one per week live in `weekly/` — each week's folder has a
`render.bat` for the full video and a `speed_test.bat`. See `weekly/README.md`.

## AI video clips (Wan 2.2)

How to make AI video clips on your own computer with the free Wan 2.2 model
(prompt in, video out), plus prompt ideas: `ai_video/WAN_2.2_GUIDE.txt`.
The Clip Stitcher below joins the clips into longer videos.

## Enhance Clips (your clips, your order, slow motion, upscaling, music)

For a folder of short clips (AI-generated or otherwise) where you decide
exactly how they're strung together. Drag the folder onto
**`enhance_clips.bat`**. The first time, it writes **`clips_plan.txt`** into
the folder - listing every clip - and opens it in Notepad. Edit it and run
the .bat again:

```
length: 3h            # the sequence repeats until the video is this long
resolution: 1080p     # 720p, 1080p, 1440p or 4k: every clip is upscaled to this
upscale: standard     # standard (fast) or ai (sharper, many times slower)
crossfade: 2          # seconds each clip blends into the next
music: C:\Users\me\Music\Halloween     # a song or a folder of songs
music order: Skeleton Dance; Dark Walk

pumpkin field.mp4
ghost forest.mp4   slow 2         # half speed (slow 3 = one-third speed)
candles.mp4        trim 2-8       # only seconds 2-8
moon clouds.mp4    slow 1.5  repeat 2
smoke.mp4          reverse        # plays backwards
```

Clips play in the order listed (unlisted clips are left out; names can be
partial). New clips added to the folder later are spotted on the next run,
which offers to start a new plan for a new video (the old plan is kept, and
the new video gets a new name, so a finished video is never overwritten) or
to add them to the current plan. Before rendering it shows the full plan, the length and any names
it couldn't find. Slow motion uses RIFE, a free AI tool on the graphics card
(downloaded on first use into `tools\`); upscaling uses a fast standard method
unless the plan says `upscale: ai` (Real-ESRGAN: sharper, but slow at 4K).
ffmpeg's methods are the fallback if an AI step fails. Each clip is processed once,
however often the sequence repeats, and kept in a `_work` folder, so changing
the order, crossfade or music later re-renders in minutes. Prepared clips are
flash-checked.

## Clip Stitcher (long videos from short clips and images)

AI video generators make clips of 5-20 seconds. The stitcher turns a
folder of them into one long video — 3 hours is fine:

- **Windows:** double-click **`stitch_clips.bat`** and drag your folder in.
- **Command line:** `python stitcher/stitch.py "my clips" --duration 3h --audio music.mp3`

What it does:
- Video clips are scaled to fill the frame (sound removed); still images
  become slow cinematic shots — a gentle push-in or pull-back that drifts
  across the picture, different every time the image appears.
- Shots are shuffled and looped (never the same one twice in a row) until
  the target length is reached, joined with smooth crossfades
  (`--crossfade 2`), and the length comes out exact.
- `--slow 2` plays clips at half speed with motion-interpolated in-between
  frames: dreamier, and you need half as many clips. Rendering is much
  slower with it on.
- Writes a `_shots.txt` list of when each shot starts.
- Crash-safe: the video is built from small pieces (each clip's middle and
  each crossfade), so after a crash run `stitch_clips.bat` again (or
  `--resume`). Memory use doesn't grow with the length of the video.

The more distinct clips you give it, the less each one repeats — the
stitcher prints how many times each source will appear.

## If a render gets interrupted (power loss, crash, disk full)

Videos longer than 10 minutes render in **crash-safe parts**: every ~10
minutes of finished video is saved permanently as it goes. If the machine
shuts off mid-render, nothing already finished is lost:

- **Windows:** just run `make_video.bat` again — it notices the unfinished
  video and asks *"Finish this interrupted video? [Y/n]"*. Press Enter.
- **Command line:** `python3 generate.py --resume` (or `--resume-info` to
  see what's pending).

The resumed render re-does only the part that was cut off and everything
after it, then joins all parts into the final MP4 — identical to what an
uninterrupted render would have produced. `--part-length 0` disables
part rendering if you ever want a single-pass render.

## Breathing-guide YouTube Shorts from a long video

Drag a finished long video onto **`make_shorts.bat`** (Enter = 10 Shorts).
It makes vertical 1080x1920 Shorts under 3 minutes, alternating **4-7-8
breathing** (9 rounds, 2:51) and **box breathing** (11 rounds, 2:56), with a
breathing guide in the meditatewithfractals.com style laid over the footage:
a circle that grows as you breathe in, holds, and shrinks as you breathe out,
with INHALE / HOLD / EXHALE inside it (the video's title says which technique
it is). Each Short ends at the end of a round. Music: the video's own sound,
or drag in a song (every Short uses it from the start) or a folder of songs
(the Shorts take them in turn); faded in and out either way. The tool finds how long the
video's repeating clip sequence is and spreads the Shorts across it; if the
sequence is too short for all of them, overlapping Shorts use different
parts of the frame (left / centre / right). Saved in
`output\<video>_shorts\`; run it again after a stop and finished Shorts
are kept.

The text is pre-rendered (Inter, SIL Open Font License) into
`shorts_assets/breath_text.npz` by `shorts_assets/build_breath_assets.py`.

## Picking a frame by hand

Double-click **`frame_picker.bat`** (it opens `frame_picker.html` in Chrome
or Edge), then drag a finished video into the page. Scrub, step frame by
frame (arrow keys; Shift+arrow = 1 s; PgUp/PgDn = 10 s; Space = play), and
save the frame you like: **full-size JPG** (4K for a 4K video), **PNG**
(lossless) or a **1280x720 thumbnail** kept under YouTube's 2 MB limit.
Files go to your Downloads folder, named with the time and frame number.
The video stays on your computer; nothing is uploaded.

## Thumbnails from a finished video

Drag a finished video onto **`make_thumbnails.bat`**. It looks at a frame
every 5 seconds through the first 40 minutes, keeps the most colourful,
sharpest moments (crossfades and dark frames score low), at least a minute
apart, and saves each as a 4K JPG plus a 1280x720 YouTube thumbnail (under
2 MB), with a numbered overview sheet, in a `<video>_thumbnails` folder next
to the video.

## Adding music to a finished video

Rendered a video without music, or want a different track? Drag the video
onto **`add_music.bat`** (it then asks for the music file - or drag both onto
it together), or run `python3 add_music.py "output/portal_12345.mp4" music.mp3`.
It takes minutes even for 3 hours, because the picture is copied as-is, not
re-rendered. The music repeats back to back for the whole video and fades out
over the last 5 seconds (`--fade 0` to end without a fade); any sound already
in the video is replaced. Saved next to the video as `..._music.mp4`.

It also takes a **folder of songs**: each song crossfades into the next
(4 seconds; `--crossfade 6` for longer) and the whole playlist repeats for the
length of the video, crossfading from the last song back into the first. `--order "Song A;Song B"`
plays those first (partial names are fine), then the rest alphabetically.
**`add_halloween_music.bat`** does this for the Halloween video with the
`output\Halloween` songs in a set order.

## Flashing safety

The styles are built so nothing flickers rapidly, however long the video:
settings that would speed up over hours (and cause the late rapid flicker
older renders showed) are fixed for the whole video, and every style was
checked at the start and 2.5 hours in. `--flash-guard` adds an optional extra
safety net that smooths any rapid large-area flicker while rendering (it can
soften fast-moving glows, so it is off by default).

To check any video, drag it onto **`check_flashing.bat`** (or
`python3 flash_check.py video.mp4`). It reports PASS/FAIL and the moments
where anything flashes.

## Reversing a finished video

If a render came out flying the wrong way, you don't have to re-render it.
Drag the `.mp4` onto **`reverse_video.bat`** (or run
`python3 reverse_video.py "output/portal_12345.mp4"`). It writes a
`..._reversed.mp4` next to the original. It works on multi-hour files
because it reverses in small chunks rather than loading the whole video into
memory; the audio is reversed in sync (add `--mute` to drop it). If a 4K
reverse runs low on memory, add `--segment 4`.

## File sizes

Every render has an automatic **bitrate ceiling** scaled to its resolution
(about 10 Mbit/s at 1080p30, 18 at 1440p30, 40 at 4K30 — above YouTube's
recommended upload bitrates). This keeps even the noisiest scenes (fractal
foam is the worst) from producing runaway files. Worst-case sizes for 3
hours: ~13 GB at 1080p, ~24 GB at 1440p, ~54 GB at 4K; real files usually
land at 40–70% of the cap.

Before rendering, the tool prints the worst-case size and your free disk
space, and stops (or asks first) if the video might not fit.

- Smaller files: `--crf 23`, or a lower cap like `--maxrate 8`.
- Maximum quality regardless of size: `--maxrate 0` removes the ceiling
  (not recommended for fractal_zoom).
- If a render ever dies with "No space left on device", delete the partial
  `.mp4` it left behind — it is unplayable — then free space and re-run
  with the same seed.

## Useful options

| option | what it does |
| --- | --- |
| `--seed 12345` | reproduce the exact same video again |
| `--scenes vortex` | one style only — a single continuous evolving flight |
| `--scenes neon_tunnel,wormhole` | restrict to a few styles (`--list-scenes` to see all) |
| `--clips` | force the clip/crossfade montage even for a single style |
| `--crossfade 0` | hard cuts between clips instead of 1s crossfades |
| `--speed-scale 0.5` | slow every scene down (0.5 = half speed, 2 = double) |
| `--fps 60` | smoother motion (doubles render time); `make_video.bat` uses 24 |
| `--still 95` | render a single PNG frame at t=95s to preview a seed quickly |
| `--codec h264_nvenc` | GPU encoding on NVIDIA — recommended for 4K |

## Performance notes

- Rendering is GPU-bound; encoding is CPU-bound. On a typical desktop GPU,
  1080p renders far faster than realtime, so a 3-hour video takes well under
  3 hours.
- The time estimate in the progress line is accurate after the first minute.

## A note on content

All visuals are generated from mathematics at render time — there is no
third-party footage, so the output is yours. Pair it with music you have the
rights to.
