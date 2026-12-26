@echo off
REM Tell Windows to run PortalMachine's Python on the fast graphics card
REM instead of the slower chip built into the processor. Same as adding
REM python.exe under Settings, System, Display, Graphics and choosing
REM High performance. Needed once. No admin rights, and it only affects Python.

cd /d "%~dp0"
set "PY=python"
if exist python_cmd.txt set /p PY=<python_cmd.txt
set "KEY=HKCU\Software\Microsoft\DirectX\UserGpuPreferences"

%PY% -c "import sys" >nul 2>nul
if errorlevel 1 goto :nopython

for /f "usebackq delims=" %%P in (`%PY% -c "import sys; print('\n'.join(sorted({sys.executable, getattr(sys, '_base_executable', sys.executable)})))"`) do (
    reg add "%KEY%" /v "%%P" /t REG_SZ /d "GpuPreference=2;" /f >nul
    echo Set to high performance: %%P
)

echo.
echo Checking which graphics chip Python uses now...
%PY% -c "import moderngl; print('  ' + moderngl.create_context(standalone=True).info['GL_RENDERER'])"
echo.
echo If that line names your NVIDIA card, you are all set.
echo If not: open NVIDIA Control Panel, Manage 3D settings, Program Settings,
echo add the python.exe shown above, and choose High-performance NVIDIA processor.
pause
exit /b 0

:nopython
echo Python was not found. Run setup.bat first.
pause
exit /b 1
