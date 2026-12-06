@echo off
setlocal
title colibri: overnight install of 4 abliterated models [F:]
set "PS1=%~dp0colibri-night-install.ps1"
if not exist "%PS1%" (
  echo Launcher: companion script not found next to this file:
  echo   %PS1%
  echo Keep colibri-night-install.cmd and colibri-night-install.ps1 in one folder.
  pause
  exit /b 1
)
echo Installing 4 abliterated models (~82 GB). The window must stay open.
echo Log is written to the Desktop. Ctrl+C stops it safely; rerun to resume.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
set "RC=%ERRORLEVEL%"
echo.
echo Finished with exit code %RC%.
echo %CMDCMDLINE% | find /i "/c" >nul && pause
exit /b %RC%