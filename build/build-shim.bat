@echo off
rem ============================================================
rem  build-shim.bat - build bin\ShuiHuDDraw.dll (the layer)
rem  Keep this file PURE ASCII (cmd parses GBK trail bytes).
rem ============================================================
setlocal
set "ROOT=%~dp0.."
set "GCC=%ROOT%\..\..\tools\mingw\mingw32\bin\gcc.exe"
set "TMP=%ROOT%\out\tmp"
set "TEMP=%TMP%"

if not exist "%TMP%" mkdir "%TMP%"

if not exist "%GCC%" (
  echo [FAIL] gcc not found: %GCC%
  exit /b 2
)

echo [1/2] compiling src\shim.c ...
"%GCC%" -O2 -Wall -shared -static-libgcc -o "%ROOT%\bin\ShuiHuDDraw.dll" "%ROOT%\src\shim.c" -Wl,--kill-at -luser32 -lgdi32 -lwinmm -lm
if errorlevel 1 (
  echo [FAIL] compile error
  exit /b 1
)

echo [2/2] done: %ROOT%\bin\ShuiHuDDraw.dll
exit /b 0