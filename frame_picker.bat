@echo off
REM Frame Picker: step through a finished video frame by frame and save the
REM frame you like at full resolution (4K for a 4K video). Opens in your web
REM browser; the video stays on your computer, nothing is uploaded.
cd /d "%~dp0"
if exist "%ProgramFiles%\Google\Chrome\Application\chrome.exe" (
    start "" "%ProgramFiles%\Google\Chrome\Application\chrome.exe" "%~dp0frame_picker.html"
) else if exist "%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe" (
    start "" "%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe" "%~dp0frame_picker.html"
) else (
    start "" "%~dp0frame_picker.html"
)
