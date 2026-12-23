@echo off
REM Make YouTube thumbnail options from a finished video: drag the video onto
REM this file (or double-click and drag it in when asked). It picks the most
REM colourful, sharpest moments and saves each as a 4K JPG and a 1280x720
REM thumbnail JPG, plus an overview sheet, in a folder next to the video.
REM Prompts use labels + goto, not if-blocks (set /p inside ( ... ) is read
REM before the prompt runs).

cd /d "%~dp0"

set "PY=python"
if exist python_cmd.txt set /p PY=<python_cmd.txt

set "VID=%~1"
if not "%VID%"=="" goto :have_video
set /p VID="Drag the VIDEO here, then press Enter: "
:have_video
set "VID=%VID:"=%"

set "N="
set /p N="How many options? [press Enter for 8]: "
if "%N%"=="" set N=8

%PY% make_thumbnails.py "%VID%" --count %N%
if errorlevel 1 goto :failed
for %%F in ("%VID%") do set "THUMBS=%%~dpnF_thumbnails"
echo.
echo Done! Opening the thumbnails folder...
start "" "%THUMBS%"
pause
exit /b 0

:failed
echo.
echo Something went wrong - see the message above.
pause
exit /b 1
