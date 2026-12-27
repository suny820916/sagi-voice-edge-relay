@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>&1
if errorlevel 1 (
  where python >nul 2>&1
  if errorlevel 1 (
    echo Python 3 is required. Existing GPT-SoVITS Python can be used.
    pause
    exit /b 1
  )
  set "PY=python"
) else (
  set "PY=py -3"
)
%PY% gateway.py --selftest
if errorlevel 1 goto fail
echo.
echo Listen to the generated WAV before enabling the new mobile voice.
echo Existing Bridge, SSH and n8n were NOT changed.
%PY% gateway.py --serve
if errorlevel 1 goto fail
exit /b 0
:fail
echo Route failed. Original voice and Bridge remain unchanged.
pause
exit /b 1
