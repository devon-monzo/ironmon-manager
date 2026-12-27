@echo off
rem Double-click: active tracker profile. Drag a ROM onto this file to load that ROM.
if "%~1"=="" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Ironmon.ps1"
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Ironmon.ps1" -Rom "%~f1"
)
