@echo off
setlocal
cd /d "%~dp0"
call flutter pub get
if errorlevel 1 exit /b 1
call flutter run --debug -t lib/main.dart %*
exit /b %ERRORLEVEL%
