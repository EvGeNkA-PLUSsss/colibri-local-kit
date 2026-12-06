@echo off
chcp 65001 >nul
title colibri - CLI
where powershell >nul 2>&1
if errorlevel 1 (
  echo powershell not found
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0colibri-cli.ps1"
if errorlevel 1 pause
