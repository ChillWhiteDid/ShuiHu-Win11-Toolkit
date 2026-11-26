@echo off
rem ============================================================
rem  build-probe.bat - build probe\probe.exe with MinGW i686
rem  Keep this file PURE ASCII (cmd parses GBK trail bytes).
rem  TMP/TEMP are redirected into out\tmp because the default
rem  %TEMP% is not writable for gcc in this environment.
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

echo [1/2] compiling probe.c ...
"%GCC%" -O2 -Wall -o "%ROOT%\probe\probe.exe" "%ROOT%\probe\probe.c" -lole32 -luser32 -lgdi32
if errorlevel 1 (
  echo [FAIL] compile error
  exit /b 1
)

echo [2/2] done: %ROOT%\probe\probe.exe
exit /b 0