@echo off
rem ======================================================================
rem  Build ceres-solver (static, miniglog, no LGPL code) with Rtools and
rem  install it together with the Eigen headers into src\backend\win.
rem
rem  usage: tools\build_ceres_win.bat [RTOOLS_HOME] [WORK_DIR]
rem
rem    RTOOLS_HOME  Rtools folder. Default: %RTOOLS45_HOME%, then C:\rtools45
rem    WORK_DIR     temporary build folder. Default: %TEMP%\gcest_ceres_build
rem
rem  Result:
rem    src\backend\win\include\ceres   ceres-solver headers
rem    src\backend\win\include\eigen3  Eigen headers
rem    src\backend\win\lib\libceres.a  static library
rem    dist\ceres-<ver>-win-x86_64-gcc<ver>.zip
rem        release asset (ceres headers + libceres.a + licenses)
rem
rem  Ceres is configured with EIGENSPARSE=OFF and -DEIGEN_MPL2_ONLY, so the
rem  LGPL parts of Eigen (SimplicialCholesky, AMD ordering) are not built in.
rem  GCest only uses the DENSE_QR solver.
rem  "-include cstdint" works around a missing #include in ceres 2.2.0
rem  (internal/ceres/file.cc) that breaks the build with GCC >= 13.
rem
rem  NOTE: keep this file ASCII only.
rem ======================================================================
setlocal EnableExtensions EnableDelayedExpansion

set "CERES_VER=2.2.0"
set "CERES_URL=https://github.com/ceres-solver/ceres-solver/archive/refs/tags/%CERES_VER%.tar.gz"
set "CERES_SHA256=12efacfadbfdc1bbfa203c236e96f4d3c210bed96994288b3ff0c8e7c6f350d4"
set "EIGEN_VER=3.4.0"
set "EIGEN_URL=https://gitlab.com/libeigen/eigen/-/archive/%EIGEN_VER%/eigen-%EIGEN_VER%.tar.gz"
set "EIGEN_SHA256=8586084f71f9bde545ee7fa6d00288b264a2b7ac3607b974e54d13e7162c1c72"

set "TOOLS=%~dp0"
for %%i in ("%TOOLS%..") do set "PKGDIR=%%~fi"
set "WINDEP=%PKGDIR%\src\backend\win"
set "TAR=%SystemRoot%\System32\tar.exe"

rem ---------- Rtools ----------
set "RTOOLS=%~1"
if not defined RTOOLS set "RTOOLS=%RTOOLS45_HOME%"
if not defined RTOOLS set "RTOOLS=C:\rtools45"
if not exist "%RTOOLS%\usr\bin\make.exe" (
  echo [ERROR] Rtools not found: "%RTOOLS%". Pass RTOOLS_HOME as the 1st argument.
  goto :fail
)
set "PATH=%RTOOLS%\x86_64-w64-mingw32.static.posix\bin;%RTOOLS%\usr\bin;%PATH%"
for /f "delims=" %%v in ('g++ -dumpfullversion') do set "GCCVER=%%v"
echo [info] Rtools: %RTOOLS%  (gcc %GCCVER%)

rem ---------- work dir ----------
set "WORK=%~2"
if not defined WORK set "WORK=%TEMP%\gcest_ceres_build"
if exist "%WORK%" rmdir /s /q "%WORK%"
mkdir "%WORK%" || goto :fail
set "PREFIX=%WORK%\install"
set "PREFIX_FWD=%PREFIX:\=/%"

rem ---------- download and verify ----------
call :fetch "%CERES_URL%" "%WORK%\ceres.tar.gz" %CERES_SHA256% || goto :fail
call :fetch "%EIGEN_URL%" "%WORK%\eigen.tar.gz" %EIGEN_SHA256% || goto :fail
"%TAR%" -xzf "%WORK%\ceres.tar.gz" -C "%WORK%" || goto :fail
"%TAR%" -xzf "%WORK%\eigen.tar.gz" -C "%WORK%" || goto :fail

rem ---------- Eigen (header only; install to get Eigen3Config.cmake) ----------
echo [1/4] installing Eigen %EIGEN_VER% headers ...
cmake -S "%WORK%\eigen-%EIGEN_VER%" -B "%WORK%\eigen-build" -G "MSYS Makefiles" ^
  -DCMAKE_INSTALL_PREFIX="%PREFIX_FWD%" -DBUILD_TESTING=OFF -DEIGEN_BUILD_DOC=OFF ^
  -DEIGEN_BUILD_PKGCONFIG=OFF > "%WORK%\eigen-configure.log" 2>&1 || (type "%WORK%\eigen-configure.log" & goto :fail)
cmake --build "%WORK%\eigen-build" --target install > "%WORK%\eigen-install.log" 2>&1 || (type "%WORK%\eigen-install.log" & goto :fail)

rem ---------- Ceres ----------
echo [2/4] building ceres-solver %CERES_VER% (this takes a while) ...
cmake -S "%WORK%\ceres-solver-%CERES_VER%" -B "%WORK%\ceres-build" -G "MSYS Makefiles" ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DCMAKE_INSTALL_PREFIX="%PREFIX_FWD%" ^
  -DEigen3_DIR="%PREFIX_FWD%/share/eigen3/cmake" ^
  -DCMAKE_CXX_FLAGS="-DEIGEN_MPL2_ONLY -include cstdint" ^
  -DBUILD_SHARED_LIBS=OFF ^
  -DMINIGLOG=ON -DGFLAGS=OFF ^
  -DSUITESPARSE=OFF -DEIGENSPARSE=OFF -DLAPACK=OFF -DUSE_CUDA=OFF ^
  -DSCHUR_SPECIALIZATIONS=OFF ^
  -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF ^
  -DBUILD_DOCUMENTATION=OFF -DPROVIDE_UNINSTALL_TARGET=OFF ^
  > "%WORK%\ceres-configure.log" 2>&1 || (type "%WORK%\ceres-configure.log" & goto :fail)
cmake --build "%WORK%\ceres-build" --target install -j %NUMBER_OF_PROCESSORS% > "%WORK%\ceres-build.log" 2>&1 || (
  echo [ERROR] ceres build failed. See "%WORK%\ceres-build.log"
  goto :fail
)
findstr /r /c:"^#define CERES_USE_EIGEN_SPARSE" "%PREFIX%\include\ceres\internal\config.h" >nul && (
  echo [ERROR] CERES_USE_EIGEN_SPARSE is still defined.
  goto :fail
)

rem ---------- install into src\backend\win ----------
echo [3/4] installing into %WINDEP% ...
for %%d in ("%WINDEP%\include\ceres" "%WINDEP%\include\eigen3" "%WINDEP%\lib") do if exist "%%~d" rmdir /s /q "%%~d"
robocopy "%PREFIX%\include\ceres" "%WINDEP%\include\ceres" /E /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 goto :fail
robocopy "%PREFIX%\include\eigen3" "%WINDEP%\include\eigen3" /E /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 goto :fail
mkdir "%WINDEP%\lib"
copy /y "%PREFIX%\lib\libceres.a" "%WINDEP%\lib\" >nul || goto :fail

rem ---------- release asset ----------
echo [4/4] creating release asset ...
set "ASSET=ceres-%CERES_VER%-win-x86_64-gcc%GCCVER%"
set "STAGE=%WORK%\asset\%ASSET%"
robocopy "%PREFIX%\include\ceres" "%STAGE%\include\ceres" /E /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 goto :fail
mkdir "%STAGE%\lib"
copy /y "%PREFIX%\lib\libceres.a" "%STAGE%\lib\" >nul || goto :fail
copy /y "%WORK%\ceres-solver-%CERES_VER%\LICENSE" "%STAGE%\LICENSE-ceres-solver.txt" >nul || goto :fail
copy /y "%WORK%\eigen-%EIGEN_VER%\COPYING.MPL2" "%STAGE%\LICENSE-Eigen-MPL2.txt" >nul || goto :fail
(
  echo ceres-solver %CERES_VER% static library for GCest ^(Windows, Rtools^)
  echo ======================================================================
  echo.
  echo Contents
  echo   include\ceres\   ceres-solver %CERES_VER% headers
  echo   lib\libceres.a  static library ^(x86_64-w64-mingw32, gcc %GCCVER%^)
  echo.
  echo Usage
  echo   Extract and copy include\ceres and lib\libceres.a into
  echo   src\backend\win\include\ceres and src\backend\win\lib of GCest.
  echo   Eigen %EIGEN_VER% headers are required separately ^(see GCest README^).
  echo.
  echo Build configuration ^(tools\build_ceres_win.bat in GCest^)
  echo   MINIGLOG=ON GFLAGS=OFF SUITESPARSE=OFF EIGENSPARSE=OFF LAPACK=OFF
  echo   USE_CUDA=OFF SCHUR_SPECIALIZATIONS=OFF BUILD_SHARED_LIBS=OFF
  echo   CMAKE_CXX_FLAGS="-DEIGEN_MPL2_ONLY -include cstdint"
  echo.
  echo Third-party software and licenses
  echo   ceres-solver %CERES_VER%  Copyright Google Inc.
  echo     License: BSD-3-Clause ^(with some files under Apache-2.0^),
  echo              see LICENSE-ceres-solver.txt
  echo     Source : %CERES_URL%
  echo              sha256 %CERES_SHA256%
  echo   Eigen %EIGEN_VER%  ^(template code compiled into libceres.a^)
  echo     License: MPL-2.0, see LICENSE-Eigen-MPL2.txt.
  echo              Built with EIGEN_MPL2_ONLY: no LGPL-licensed Eigen code.
  echo     Source : %EIGEN_URL%
  echo              sha256 %EIGEN_SHA256%
) > "%STAGE%\NOTICE.txt"
if not exist "%PKGDIR%\dist" mkdir "%PKGDIR%\dist"
if exist "%PKGDIR%\dist\%ASSET%.zip" del /q "%PKGDIR%\dist\%ASSET%.zip"
"%TAR%" -a -c -f "%PKGDIR%\dist\%ASSET%.zip" -C "%WORK%\asset" "%ASSET%" || goto :fail

echo done.
echo   %WINDEP%\lib\libceres.a
echo   %PKGDIR%\dist\%ASSET%.zip
echo   (work dir %WORK% can be deleted)
endlocal
exit /b 0

rem ---------- download a file and check its SHA256 ----------
:fetch
echo [get] %~1
curl -fsSL -o "%~2" "%~1" || (echo [ERROR] download failed: %~1 & exit /b 1)
set "HASH="
for /f "skip=1 delims=" %%h in ('certutil -hashfile "%~2" SHA256') do if not defined HASH set "HASH=%%h"
set "HASH=!HASH: =!"
if /i not "!HASH!"=="%~3" (
  echo [ERROR] SHA256 mismatch for %~2
  echo         expected %~3
  echo         actual   !HASH!
  exit /b 1
)
exit /b 0

:fail
endlocal
exit /b 1
