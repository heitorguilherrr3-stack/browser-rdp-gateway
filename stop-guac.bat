@echo off
setlocal

cd /d "%~dp0"

echo Stopping the Guacamole stack...
docker compose down

echo.
echo Stopped. Your data is preserved in .\data
echo Run start-guac.bat to bring it back.
echo.
pause
