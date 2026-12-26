@echo off
setlocal
title Luma Bay Play
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\run_city.ps1" -Release -PlayIsland -Fullscreen -Resolution 2560x1440
if errorlevel 1 pause
