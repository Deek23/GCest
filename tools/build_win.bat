@echo off
rem ======================================================================
rem  GCest Windows binary package builder
rem
rem  usage: tools\build_win.bat [R_HOME] [RTOOLS_HOME]
rem
rem    R_HOME       R installation folder (e.g. C:\bin\tools\R).
rem                 Default: %GCEST_R_HOME%, otherwise Rscript.exe on PATH.
rem    RTOOLS_HOME  Rtools folder (e.g. D:\bin\rtools). Optional; only needed
rem                 when R cannot find Rtools by itself (RTOOLS4x_HOME).
rem
rem  Output: dist\R-<x.y>\GCest_<version>.zip  (+ build.log)
rem  Steps : environment check -> R CMD INSTALL --build -> install the zip
rem          into an empty library and run all curves -> clean up src\
rem
rem  NOTE: keep this file ASCII only (cmd.exe parses it with the console
rem        code page).
rem ======================================================================
setlocal EnableExtensions EnableDelayedExpansion

set "TOOLS=%~dp0"
for %%i in ("%TOOLS%..") do set "PKGDIR=%%~fi"

rem ---------- R ----------
set "RHOME=%~1"
if not defined RHOME set "RHOME=%GCEST_R_HOME%"
if not defined RHOME (
  for /f "delims=" %%p in ('where Rscript.exe 2^>nul') do if not defined RSFOUND set "RSFOUND=%%p"
  if not defined RSFOUND (
    echo [ERROR] R not found. Pass R_HOME as the 1st argument or set GCEST_R_HOME.
    goto :fail
  )
  rem Rscript.exe is either <R_HOME>\bin or <R_HOME>\bin\x64
  for %%d in ("!RSFOUND!") do set "RSDIR=%%~dpd"
  for %%d in ("!RSDIR!..") do set "RHOME=%%~fd"
  if not exist "!RHOME!\bin\R.exe" for %%d in ("!RSDIR!..\..") do set "RHOME=%%~fd"
)
for %%d in ("%RHOME%") do set "RHOME=%%~fd"
set "RSCRIPT=%RHOME%\bin\Rscript.exe"
set "REXE=%RHOME%\bin\R.exe"
if not exist "%REXE%" (
  echo [ERROR] "%REXE%" not found.
  goto :fail
)

rem ---------- Rtools (optional) ----------
if not "%~2"=="" (
  if not exist "%~2\usr\bin\make.exe" (
    echo [ERROR] "%~2\usr\bin\make.exe" not found.
    goto :fail
  )
  set "PATH=%~2\x86_64-w64-mingw32.static.posix\bin;%~2\usr\bin;!PATH!"
)

rem ---------- environment check ----------
for %%v in (PKGNAME PKGVER RVER RFULL MAKE GXX MISSING) do set "%%v="
for /f "usebackq tokens=1,* delims==" %%a in (`""%RSCRIPT%" --no-init-file "%TOOLS%build_helper.R" "%PKGDIR%""`) do set "%%a=%%b"
if not defined RVER (
  echo [ERROR] failed to run "%RSCRIPT%".
  goto :fail
)
echo ====================================================================
echo  package : %PKGNAME% %PKGVER%
echo  R       : %RFULL%  [%RHOME%]
echo  make    : %MAKE%
echo  g++     : %GXX%
echo ====================================================================
if not defined MAKE (
  echo [ERROR] make not found. Install Rtools for R %RVER% or pass RTOOLS_HOME.
  goto :fail
)
if not defined GXX (
  echo [ERROR] g++ not found. Install Rtools for R %RVER% or pass RTOOLS_HOME.
  goto :fail
)
if defined MISSING (
  echo [ERROR] required R packages are not installed: %MISSING%
  goto :fail
)
if not exist "%PKGDIR%\src\backend\win\lib\libceres.a" (
  echo [ERROR] src\backend\win\lib\libceres.a not found.
  echo         Run tools\build_ceres_win.bat, or see README for the download steps.
  goto :fail
)
if not exist "%PKGDIR%\src\backend\win\include\eigen3\Eigen\Core" (
  echo [ERROR] Eigen headers not found in src\backend\win\include\eigen3.
  echo         Run tools\build_ceres_win.bat, or see README for the download steps.
  goto :fail
)

rem ---------- build ----------
set "OUTDIR=%PKGDIR%\dist\R-%RVER%"
set "ZIP=%OUTDIR%\%PKGNAME%_%PKGVER%.zip"
set "LOG=%OUTDIR%\build.log"
set "BUILDLIB=%TEMP%\gcest_build_lib_%RANDOM%%RANDOM%"
if not exist "%OUTDIR%" mkdir "%OUTDIR%"
if exist "%ZIP%" del /q "%ZIP%"
mkdir "%BUILDLIB%"

echo [1/3] building %PKGNAME%_%PKGVER%.zip ... (log: %LOG%)
pushd "%OUTDIR%"
"%REXE%" CMD INSTALL --build --preclean --clean --no-multiarch -l "%BUILDLIB%" "%PKGDIR%" > "%LOG%" 2>&1
set "RC=%ERRORLEVEL%"
popd
rmdir /s /q "%BUILDLIB%" 2>nul
call :cleanup
if not "%RC%"=="0" (
  echo [ERROR] build failed. Last lines of the log:
  "%RSCRIPT%" --no-init-file -e "x <- readLines(commandArgs(TRUE)[1], warn = FALSE); writeLines(tail(x, 30))" "%LOG%"
  goto :fail
)
if not exist "%ZIP%" (
  echo [ERROR] "%ZIP%" was not created.
  goto :fail
)
findstr /i /c:"warning" "%LOG%" >nul && (
  echo [WARN] the build log contains warnings:
  findstr /i /c:"warning" "%LOG%"
)

rem ---------- verify ----------
echo [2/3] verifying the zip ...
"%RSCRIPT%" --no-init-file "%TOOLS%verify_build.R" "%ZIP%" "%PKGDIR%"
if errorlevel 1 (
  echo [ERROR] verification failed.
  goto :fail
)

echo [3/3] done.
echo   %ZIP%
endlocal
exit /b 0

rem ---------- error exit (single exit point keeps the exit code reliable) ----------
:fail
endlocal
exit /b 1

rem ---------- remove build intermediates from src\ ----------
:cleanup
del /q "%PKGDIR%\src\*.o" "%PKGDIR%\src\*.dll" "%PKGDIR%\src\backend\src\*.o" 2>nul
exit /b 0
