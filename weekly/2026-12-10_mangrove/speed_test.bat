@echo off
REM How fast does YOUR computer render the mangrove? Takes several minutes.
cd /d "%~dp0..\.."
set "PY=python"
if exist python_cmd.txt set /p PY=<python_cmd.txt
echo Testing 4K fast (2880x1620, upscaled) at 24 fps. The first two frames
echo include Blender warming up and are left out of the estimate.
echo.
%PY% weekly\common\render_driver.py --scene weekly\2026-12-10_mangrove\mangrove.py --seed 1 --fps 24 --resolution 3840x2160 --render-scale 0.75 --samples 32 --loop 20s --speed-test
echo.
echo The clip is 480 frames (20 seconds at 24 fps): multiply the seconds per
echo frame above by 480 for the whole clip. 4K sharp takes about 1.8x as long,
echo 60 fps 2.5x as long.
pause
