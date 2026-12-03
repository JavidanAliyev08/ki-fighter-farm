@echo off
title KFF Sync
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"
pause
