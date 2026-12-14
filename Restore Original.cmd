@echo off
setlocal
cd /d "%~dp0" || exit /b 1
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0CouchPair.ps1" -Mode Restore
set "result=%ERRORLEVEL%"
if not "%result%"=="0" pause
exit /b %result%
