@echo off
REM Alien Mangrove: a photoreal 20-second seamless loop. Double-click to render.
REM Needs Blender 4.5 LTS (free): https://www.blender.org/download/lts/
REM Prompts use labels + goto, not if-blocks: inside ( ... ) a variable set
REM by set /p is read before the prompt runs.

cd /d "%~dp0..\.."
set "SCENE=weekly\2026-12-10_mangrove\mangrove.py"
set "DRIVER=weekly\common\render_driver.py"

set "PY=python"
if exist python_cmd.txt set /p PY=<python_cmd.txt

where ffmpeg >nul 2>nul
if errorlevel 1 (
    echo ffmpeg not found. Run setup.bat in the PortalMachine folder first.
    pause
    exit /b 1
)

%PY% %DRIVER% --resume-info >nul 2>nul
if errorlevel 1 goto :new_render
%PY% %DRIVER% --resume-info
set "RESUME="
set /p RESUME="Finish this interrupted render? [Y/n]: "
if /i "%RESUME%"=="n" goto :new_render
%PY% %DRIVER% --resume
goto :finished

:new_render
echo The scene is a 20-second seamless loop. A longer video repeats it with
echo no visible join, and only the 20 seconds are rendered.
set "DUR="
set /p DUR="Video length (examples: 20s, 10m, 3h) [press Enter for 20s]: "
if "%DUR%"=="" set DUR=20s

echo.
echo Resolution?
echo   1  4K fast   - rendered at 2880x1620 and upscaled to 4K; slightly softer,
echo                  about 45%% faster (recommended)
echo   2  4K sharp  - every 4K pixel rendered
echo   3  1080p     - quickest
set "RES="
set /p RES="Choose 1-3 [press Enter for 1]: "
set "RESARG=--resolution 3840x2160 --render-scale 0.75"
if "%RES%"=="2" set "RESARG=--resolution 3840x2160"
if "%RES%"=="3" set "RESARG=--resolution 1920x1080"

echo.
set "FPS="
set /p FPS="Frames per second: 24 or 60 (60 takes 2.5x longer) [press Enter for 24]: "
if "%FPS%"=="" set FPS=24

echo.
set "MUSIC="
set /p MUSIC="Music file to loop underneath (drag the file here, or Enter for silent): "
if defined MUSIC set "MUSIC=%MUSIC:"=%"

REM seed 1 = the same forest as the approved preview
set "ARGS=--scene %SCENE% --seed 1 --fps %FPS% --duration %DUR% --loop 20s --samples 32 %RESARG%"
if "%MUSIC%"=="" goto :silent
%PY% %DRIVER% %ARGS% --audio "%MUSIC%"
goto :finished
:silent
%PY% %DRIVER% %ARGS%

:finished
if errorlevel 1 (
    echo.
    echo Something went wrong - see the message above.
) else (
    echo.
    echo Done! Opening the output folder...
    start output
)
pause
