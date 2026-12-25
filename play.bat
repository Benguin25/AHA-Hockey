@echo off
rem Double-click to play. Tuning changes save into the tuning folder.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\play.ps1"
if errorlevel 1 pause
