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
