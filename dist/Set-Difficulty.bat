@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0set-difficulty.ps1" %*
if errorlevel 1 pause
