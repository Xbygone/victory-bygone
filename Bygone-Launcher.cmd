@echo off
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0launcher\Bygone-Launcher.ps1"
if errorlevel 1 (
    echo.
    echo Bygone Launcher exited with an error. Press any key to close...
    pause >nul
)
