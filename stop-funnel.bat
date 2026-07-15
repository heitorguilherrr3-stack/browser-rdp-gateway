@echo off
setlocal

if exist "%ProgramFiles%\Tailscale\tailscale.exe" set "PATH=%ProgramFiles%\Tailscale;%PATH%"

echo Turning off Tailscale Funnel...
echo.

tailscale funnel --bg off
tailscale funnel status

echo.
echo Funnel stopped. Guacamole is no longer reachable from the internet.
echo (It still works locally at http://localhost:8080/guacamole)
echo.
echo To re-enable: setup-funnel.bat
echo.
pause
