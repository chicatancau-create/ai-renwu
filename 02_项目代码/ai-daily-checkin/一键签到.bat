chcp 65001 >nul
@echo off
setlocal
cd /d "%~dp0"

set "PY=D:\PyCharm\Python\python.exe"
if not exist "%PY%" set "PY=python"
set PYTHONIOENCODING=utf-8

"%PY%" "%~dp0checkin.py" %*
set "RC=%ERRORLEVEL%"

echo.
if "%RC%"=="0" (echo OK) else (echo FAILED - see the log above)
echo.
pause
exit /b %RC%
