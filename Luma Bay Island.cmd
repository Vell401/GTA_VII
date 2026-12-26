@echo off
setlocal
title Luma Bay Island
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\run_city.ps1" -Release -Island -Fullscreen -Resolution 2560x1440
if errorlevel 1 pause
