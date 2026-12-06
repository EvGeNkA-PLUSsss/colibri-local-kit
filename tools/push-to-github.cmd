@echo off
chcp 65001 >nul
setlocal
set "URL=%~1"
if "%URL%"=="" set "URL=https://github.com/EvGeNkA-PLUSsss/colibri-local-kit.git"
cd /d "%~dp0.."
echo.
echo Публикация в %URL%
echo (при первом push Git Credential Manager откроет окно входа в GitHub)
echo.
git remote add origin "%URL%" 2>nul
git remote set-url origin "%URL%"
git push -u origin main
if errorlevel 1 (
  echo.
  echo Push не удался.
  echo 1^) Создай ПУСТОЙ репозиторий: https://github.com/new  ^(имя: colibri-local-kit, public, без README^)
  echo 2^) Запусти этот файл ещё раз. При запросе войди в GitHub.
  pause
  exit /b 1
)
echo.
echo Готово: %URL%
pause