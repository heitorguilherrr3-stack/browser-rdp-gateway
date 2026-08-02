# Build the local Windows helper scripts

The `.bat` files are intentionally **not tracked** in this repository. They are local convenience wrappers around the documented Docker and Tailscale commands and are ignored by `.gitignore`.

Create any scripts you want in the repository root using the filenames below. Save them with **CRLF line endings**. The manual commands in [SETUP.md](SETUP.md) work without these scripts.

## `start-guac.bat`

```bat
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
```

## `stop-guac.bat`

```bat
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
```

## `setup-funnel.bat`

```bat
@echo off
setlocal enabledelayedexpansion

cd /d "%~dp0"

echo ============================================
echo  Step 6 - Expose Guacamole via Tailscale
echo ============================================
echo.

REM ---------- 1. Is Tailscale installed? ----------
where tailscale >nul 2>&1
if %errorlevel% NEQ 0 (
    echo Tailscale not found on PATH. Checking default install location...
    if exist "%ProgramFiles%\Tailscale\tailscale.exe" (
        set "PATH=%ProgramFiles%\Tailscale;%PATH%"
        echo Found it.
    ) else (
        echo.
        echo Tailscale is not installed. Installing via winget...
        echo.
        winget install --id Tailscale.Tailscale -e --accept-source-agreements --accept-package-agreements
        if !errorlevel! NEQ 0 (
            echo.
            echo ERROR: winget install failed.
            echo Install manually from https://tailscale.com/download/windows
            echo then run this file again.
            pause
            exit /b 1
        )
        set "PATH=%ProgramFiles%\Tailscale;%PATH%"
        echo.
        echo Installed. You may need to close and reopen this window if the
        echo next command fails.
        echo.
    )
)

echo.
echo Tailscale version:
tailscale version
echo.

REM ---------- 2. Is Guacamole actually up? ----------
echo Checking that Guacamole is running on port 8080...
docker ps --filter "name=guacamole" --format "{{.Names}} {{.Status}}" | findstr /i guacamole >nul 2>&1
if %errorlevel% NEQ 0 (
    echo.
    echo WARNING: The guacamole container does not appear to be running.
    echo Run start-guac.bat first, otherwise your public URL will 502.
    echo.
    choice /c YN /m "Continue anyway"
    if errorlevel 2 exit /b 1
) else (
    echo   OK - guacamole container is up.
)
echo.

REM ---------- 3. Logged in to Tailscale? ----------
echo Checking Tailscale login status...
tailscale status >nul 2>&1
if %errorlevel% NEQ 0 (
    echo.
    echo You are not logged in to Tailscale.
    echo A browser window will open for you to sign in.
    echo.
    pause
    tailscale up
    if !errorlevel! NEQ 0 (
        echo.
        echo ERROR: tailscale up failed. Sign in via the Tailscale tray icon,
        echo then run this file again.
        pause
        exit /b 1
    )
)

echo.
echo Current Tailscale status:
tailscale status
echo.

REM ---------- 4. Manual prerequisites ----------
echo ============================================
echo  MANUAL STEP - do this once in your browser
echo ============================================
echo.
echo Funnel will NOT work until these are enabled in the admin console:
echo.
echo   1. MagicDNS            https://login.tailscale.com/admin/dns
echo   2. HTTPS Certificates  (same page)
echo   3. Funnel must be allowed in your tailnet ACL policy.
echo      If Funnel errors below, Tailscale prints a link to enable it -
echo      open that link and approve, then re-run this file.
echo.
choice /c YN /m "Open the DNS admin page in your browser now"
if not errorlevel 2 start "" "https://login.tailscale.com/admin/dns"
echo.
echo Enable MagicDNS + HTTPS Certificates, then come back here.
pause
echo.

REM ---------- 5. Turn on Funnel ----------
echo Starting Funnel on port 8080...
echo.
tailscale funnel --bg 8080
if %errorlevel% NEQ 0 (
    echo.
    echo ERROR: Funnel failed to start.
    echo Most common causes:
    echo   - MagicDNS / HTTPS Certificates not enabled yet
    echo   - Funnel not permitted in your tailnet policy (follow the link above)
    echo.
    pause
    exit /b 1
)

echo.
echo ============================================
echo  Funnel is running
echo ============================================
echo.
tailscale funnel status
echo.
echo Your Guacamole URL is the address above with /guacamole on the end.
echo Example: https://yourpc.tailXXXX.ts.net/guacamole
echo.
echo This survives reboots (--bg). To turn it off: stop-funnel.bat
echo.
echo SECURITY REMINDER: this is now reachable from the public internet.
echo Make sure your Guacamole admin account has a strong password and TOTP.
echo.
pause
```

## `stop-funnel.bat`

```bat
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
```
