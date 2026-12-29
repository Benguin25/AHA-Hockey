@echo off
rem Double-click to make the file for your friends: build\AHAHockey.exe, always the newest version.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build.ps1"
pause
