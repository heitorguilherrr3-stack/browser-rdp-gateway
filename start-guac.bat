@echo off
setlocal

cd /d "%~dp0"

echo ============================================
echo  Guacamole Browser RDP - Starting up
echo ============================================
echo.

REM --- Is the Docker daemon already responding? ---
docker info >nul 2>&1
if %errorlevel%==0 goto daemon_ready

echo Docker is not running. Starting Docker Desktop...

REM Try the standard install locations
if exist "%ProgramFiles%\Docker\Docker\Docker Desktop.exe" (
    start "" "%ProgramFiles%\Docker\Docker\Docker Desktop.exe"
) else if exist "%LocalAppData%\Docker\Docker Desktop.exe" (
    start "" "%LocalAppData%\Docker\Docker Desktop.exe"
) else (
    echo.
    echo ERROR: Could not find Docker Desktop.exe
    echo Start Docker Desktop manually, then run this file again.
    echo.
    pause
    exit /b 1
)

echo Waiting for Docker to be ready (this can take a minute)...
set /a tries=0

:wait_loop
timeout /t 3 /nobreak >nul
docker info >nul 2>&1
if %errorlevel%==0 goto daemon_ready
set /a tries+=1
REM 60 tries x 3s = 3 minutes max
if %tries% GEQ 60 (
    echo.
    echo ERROR: Docker did not become ready in 3 minutes.
    echo Open Docker Desktop and check for errors, then try again.
    echo.
    pause
    exit /b 1
)
echo   ... still waiting (%tries%/60)
goto wait_loop

:daemon_ready
echo Docker is ready.
echo.

echo Starting the Guacamole stack...
docker compose up -d
if %errorlevel% NEQ 0 (
    echo.
    echo ERROR: docker compose failed. See the message above.
    echo.
    pause
    exit /b 1
)

echo.
echo Waiting for Guacamole to finish starting...
timeout /t 20 /nobreak >nul

echo.
echo ============================================
echo  Ready: http://localhost:8080/guacamole
echo ============================================
echo.

start "" "http://localhost:8080/guacamole"

echo Containers running:
docker compose ps
echo.
echo Leave Docker Desktop running to keep this available.
echo To stop everything, run: stop-guac.bat
echo.
pause
