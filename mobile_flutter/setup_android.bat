@echo off
setlocal
cd /d "%~dp0"
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter SDK was not found in PATH. Install Flutter and restart this terminal.
  pause
  exit /b 1
)
call flutter pub get
if errorlevel 1 goto :failed
call flutter analyze
if errorlevel 1 goto :failed
call flutter test
if errorlevel 1 goto :failed
echo.
echo Setup complete. Open this mobile_flutter folder in Android Studio.
echo Select an Android emulator and run lib/main.dart.
pause
exit /b 0
:failed
echo.
echo Setup or verification failed. Read the error above before running the app.
pause
exit /b 1
