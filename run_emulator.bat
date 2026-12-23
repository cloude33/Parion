@echo off
chcp 65001 >nul
title Parion - Emulator + Flutter Run

set "ANDROID_SDK=C:\Users\BULUT\AppData\Local\Android\Sdk"
set "AVD_NAME=Pixel_9_Pro"
set "ADB=%ANDROID_SDK%\platform-tools\adb.exe"
set "EMULATOR=%ANDROID_SDK%\emulator\emulator.exe"

echo.
echo === Parion - Starting Android Emulator ===
echo.

REM Skip launch if the emulator is already running on port 5554.
"%ADB%" -s emulator-5554 get-state >nul 2>&1
if not errorlevel 1 (
    echo Emulator is already running.
    goto WAIT_BOOT
)

REM Start emulator in its own window on a fixed port.
start "Parion Emulator" "%EMULATOR%" -avd %AVD_NAME% -port 5554

echo Waiting for ADB connection...
:WAIT_ADB
"%ADB%" -s emulator-5554 get-state >nul 2>&1
if errorlevel 1 (
    timeout /t 2 /nobreak >nul
    goto WAIT_ADB
)

echo Waiting for Android to finish booting...
:WAIT_BOOT
set "BOOT="
for /f "delims=" %%i in ('"%ADB%" -s emulator-5554 shell getprop sys.boot_completed 2^>nul') do set "BOOT=%%i"
if not "%BOOT%"=="1" (
    timeout /t 2 /nobreak >nul
    goto WAIT_BOOT
)

echo.
echo Emulator is ready. Starting Flutter app...
echo.

cd /d F:\KODLAMA\Parion
flutter run -d emulator-5554

pause
