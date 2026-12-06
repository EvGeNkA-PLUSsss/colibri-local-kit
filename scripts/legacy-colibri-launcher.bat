@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
title colibri - выбор модели
where coli >nul 2>&1 || set "PATH=%USERPROFILE%\bin;%PATH%"
where coli >nul 2>&1
if errorlevel 1 (
  echo colibri не найден: нет "%USERPROFILE%\bin\coli.cmd" и его нет в PATH.
  pause
  exit /b 1
)
set "M1=F:\colibri-models\huihui-qwen36-35b-model"
set "M2=F:\colibri-models\flint-v11-abl-model"
set "M3=F:\colibri-models\kat-coder-abl-model"
set "M4=F:\colibri-models\inkling-mini-abl-model"
set "M5=F:\colibri-models\qwen38-27b-abl-model"
set "M6=F:\colibri-models\bonsai-9b"
set "D1=F:\colibri-models\huihui-qwen36-35b"
set "D2=F:\colibri-models\flint-v11-abl"
set "D3=F:\colibri-models\kat-coder-abl"
set "D4=F:\colibri-models\inkling-mini-abl"
set "D5=F:\colibri-models\qwen38-27b-abl"
set "D6="
set "CURFILE=%TEMP%\colibri-current.txt"

:menu
cls
echo.
echo  colibri - выбери модель цифрой и нажми Enter
echo  ===========================================================
set "CUR="
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p=Join-Path $env:LOCALAPPDATA 'colibri\setup.json'; if (Test-Path $p) { $j=Get-Content $p -Raw | ConvertFrom-Json; Write-Output ($j.model.name + '  [' + $j.model_dir + ']') }" > "%CURFILE%" 2>nul
if exist "%CURFILE%" for /f "usebackq delims=" %%L in ("%CURFILE%") do set "CUR=%%L"
if defined CUR echo  Сейчас настроена: !CUR!
echo.
echo №  ^| НАЗВАНИЕ                     ^| СКОРОСТЬ    ^| ЗАДАЧИ                 ^| ПРИМЕРЫ
echo ---+------------------------------+-------------+------------------------+--------
echo 1  ^| Huihui Qwen3.6-35B-A3B abl.  ^| 45-55 tok/s ^| чат, thinking, tools   ^| объясни, спланируй
if not exist "%M1%\gguf.json" echo    ^(нет^)
echo 2  ^| Flint-v1.1 abliterated 40B   ^| 50-60 tok/s ^| ризонинг, код, агенты  ^| реши задачу, план
if not exist "%M2%\gguf.json" echo    ^(нет^)
echo 3  ^| KAT-Coder-V2.5 abl. 35B      ^| ~45 tok/s   ^| код, tool-calls        ^| функция, рефакторинг
if not exist "%M3%\gguf.json" echo    ^(нет^)
echo 4  ^| Inkling-2-Mini abl. 26B      ^| 25-30 tok/s ^| картинки, инструменты  ^| что на скриншоте
if not exist "%M4%\gguf.json" echo    ^(нет^)
echo 5  ^| Qwen3.8-27B abliterated      ^| 6-8 tok/s   ^| сложные вопросы        ^| разбор, эссе, объяснение
if not exist "%M5%\gguf.json" echo    ^(нет^)
echo 6  ^| Ternary-Bonsai-2-9B          ^| ~50 tok/s   ^| быстрые мелочи         ^| перевод, короткий ответ
if not exist "%M6%\gguf.json" echo    ^(нет^)
echo.
echo  ===========================================================
echo   7 = остановить сервер                        0 = выход
echo.
set "CH="
set "MDIR="
set "MDLDIR="
set "MCTX="
set "MNAME="
set /p "CH=Номер модели: "
if not defined CH exit /b 0
if "%CH%"=="0" exit /b 0
if "%CH%"=="7" goto stopserver
if "%CH%"=="1" ( set "MDIR=%M1%" & set "MDLDIR=%D1%" & set "MCTX=131072" & set "MNAME=Huihui Qwen3.6-35B-A3B abliterated" )
if "%CH%"=="2" ( set "MDIR=%M2%" & set "MDLDIR=%D2%" & set "MCTX=131072" & set "MNAME=Flint-v1.1 abliterated 40B" )
if "%CH%"=="3" ( set "MDIR=%M3%" & set "MDLDIR=%D3%" & set "MCTX=131072" & set "MNAME=KAT-Coder-V2.5 abliterated 35B" )
if "%CH%"=="4" ( set "MDIR=%M4%" & set "MDLDIR=%D4%" & set "MCTX=65536" & set "MNAME=Inkling-2-Mini abliterated 26B vision" )
if "%CH%"=="5" ( set "MDIR=%M5%" & set "MDLDIR=%D5%" & set "MCTX=32768" & set "MNAME=Qwen3.8-27B abliterated dense" )
if "%CH%"=="6" ( set "MDIR=%M6%" & set "MDLDIR=%D6%" & set "MCTX=65536" & set "MNAME=Ternary-Bonsai-2-9B" )
if not defined MDIR (
  echo Неизвестный номер: "%CH%"
  timeout /t 2 >nul
  goto menu
)
if not exist "%MDIR%\gguf.json" (
  echo.
  if defined MDLDIR if exist "%MDLDIR%\.cache" echo Модель качается или уже скачана, но ещё не импортирована.
  if defined MDLDIR if not exist "%MDLDIR%\.cache" echo Модель ещё не скачана.
  if not defined MDLDIR echo Модель ещё не скачана.
  echo Запусти colibri-night-install.cmd - он докачает и импортирует. Потом вернись в это меню.
  pause
  goto menu
)
echo.
echo Останавливаю сервер...
call coli stop
echo.
echo Настраиваю движок: %MNAME%, контекст %MCTX% ...
call coli setup --model-dir "%MDIR%" --yes --no-start --no-browser --ctx %MCTX%
if errorlevel 1 (
  echo.
  echo Не удалось настроить движок - смотри сообщения выше.
  pause
  goto menu
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p=Join-Path $env:LOCALAPPDATA 'colibri\setup.json'; $j=Get-Content $p -Raw | ConvertFrom-Json; $j.model.name='%MNAME%'; [IO.File]::WriteAllText($p, ($j | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))" >nul 2>&1
echo.
echo Запускаю: %MNAME%
call coli start
echo.
echo Сервер остановлен.
pause
goto menu

:stopserver
echo.
echo Останавливаю сервер...
call coli stop
pause
goto menu