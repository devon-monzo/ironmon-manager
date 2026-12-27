@echo off
title Ironmon Manager
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Manager.ps1"
if errorlevel 1 pause
