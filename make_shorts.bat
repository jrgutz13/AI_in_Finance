@echo off
REM Make breathing-guide YouTube Shorts (9:16, under 3 minutes) from a long
REM video: drag the video onto this file, or double-click and drag it in.
REM Half guide 4-7-8 breathing, half box breathing. Saved in
REM output\<video name>_shorts\. Run it again after a stop: finished Shorts
REM are kept. Prompts use labels + goto, not if-blocks.

cd /d "%~dp0"

set "PY=python"
if exist python_cmd.txt set /p PY=<python_cmd.txt

set "VID=%~1"
if not "%VID%"=="" goto :have_video
set /p VID="Drag the long VIDEO here, then press Enter: "
:have_video
set "VID=%VID:"=%"

set "N="
set /p N="How many Shorts? [press Enter for 10]: "
if "%N%"=="" set N=10

set "MUSIC="
set /p MUSIC="Music: drag a song (or a folder of songs) here, or press Enter to keep the video's own music: "
if defined MUSIC set "MUSIC=%MUSIC:"=%"

if "%MUSIC%"=="" goto :own_music
%PY% make_shorts.py "%VID%" --count %N% --music "%MUSIC%"
goto :check
:own_music
%PY% make_shorts.py "%VID%" --count %N%
:check
if errorlevel 1 goto :failed
for %%F in ("%VID%") do set "SHORTS=%~dp0output\%%~nF_shorts"
echo.
echo Done! Opening the Shorts folder...
start "" "%SHORTS%"
pause
exit /b 0

:failed
echo.
echo Something went wrong - see the message above.
pause
exit /b 1
