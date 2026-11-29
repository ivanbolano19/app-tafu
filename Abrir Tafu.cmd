@echo off
setlocal
cd /d "%~dp0"
if exist "%ProgramFiles%\nodejs\node.exe" set "PATH=%ProgramFiles%\nodejs;%PATH%"
where node.exe >nul 2>&1
if errorlevel 1 (
  echo Tafu requiere Node.js 22.12 o superior.
  goto fail
)
node -e "const [a,b]=process.versions.node.split('.').map(Number); process.exit(a>22||a===22&&b>=12?0:1)"
if errorlevel 1 (
  echo Actualiza Node.js para abrir Tafu.
  goto fail
)
if not defined PORT set "PORT=4180"
if "%~1"=="--local" (
  set "HOST=127.0.0.1"
  set "TAFU_LAN=0"
) else (
  if not defined HOST set "HOST=0.0.0.0"
  set "TAFU_LAN=1"
)
set "TAFU_OPEN_URL=http://127.0.0.1:%PORT%"
set "ONNXRUNTIME_NODE_INSTALL_CUDA=skip"
node scripts\launcher.mjs %*
if errorlevel 1 goto fail
exit /b 0
:fail
echo.
echo No se pudo iniciar Tafu. Revisa el mensaje anterior.
if not "%TAFU_NO_PAUSE%"=="1" pause
exit /b 1
