@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Telepites-PDF.ps1"
if errorlevel 1 (
  echo Installation failed. Extract the entire ZIP first.
  pause
  exit /b 1
)
pause
