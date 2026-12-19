@echo off
setlocal EnableExtensions
rem ===========================================================================
rem setup.bat -- bootstrap everything needed to build Nuclide on Windows.
rem
rem Split out of the former build.bat (see also build-debug.bat /
rem build-release.bat / newproject.bat). Finds MSYS2 or Git Bash (installing
rem MSYS2 via winget when neither exists) and runs the "setup" steps in
rem Tools/build.sh there: MSYS2 packages (gcc/pkg-config per OS, via pacman),
rem ThirdParty/fteqw clone/update, fteqcc at the root, and engine makelibs
rem for the OS. Idempotent - safe to re-run.
rem
rem Usage:
rem   bat\setup.bat                bootstrap for win64 (default)
rem   bat\setup.bat [win64|win32|linux64|linux32]
rem                              makelibs/OS flavour to set up (win32 also
rem                              installs the mingw-w64-i686 toolchain;
rem                              linux* only record the choice - run setup
rem                              and builds on a Linux host for those)
rem
rem Nuclide's Makefile needs a POSIX shell (GNU make + sh), so this file finds
rem MSYS2 or Git Bash and runs the steps there. cmd/PowerShell alone cannot
rem run the Makefile (see AGENTS.md). The steps themselves live in
rem Tools/build.sh (passed NUCLIDE_* env vars): cmd caps a command line at
rem 8191 chars, which the inline shell logic exceeded, and batch quoting
rem mangles the nested quotes it needs.
rem
rem Environment:
rem   MSYS2_ROOT             MSYS2 install dir (searched: it, then C:\msys64)
rem   NUCLIDE_BATCH_NOPAUSE  set to 1 to never pause (scripts/CI)
rem
rem Next after setup: bat\build-debug.bat / bat\build-release.bat.
rem ===========================================================================

set "OS=win64"
set "GAME=base"
set "RC=0"
rem capture the script dir before the arg loop shifts %0 (shift moves %0
rem too, after which %~dp0 would be derived from the first argument, i.e.
rem the caller's cwd, not this script's dir -- see clean.bat). These
rem launchers live in bat\ under the repo root, so resolve the parent of
rem the script dir: every path below is relative to the repo root.
set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "SCRIPT_DIR=%%~fI\"
if not "%~1"=="" set "HAD_ARGS=1"

:arg_loop
if "%~1"=="" goto arg_done
set "ARG=%~1"
if /I "%ARG%"=="win64" goto arg_os
if /I "%ARG%"=="win32" goto arg_os
if /I "%ARG%"=="linux64" goto arg_os
if /I "%ARG%"=="linux32" goto arg_os
rem a build-type token is meaningless for setup; accept and ignore it
rem (build.bat accepted "[setup] [os] [debug|release]" in any order)
if /I "%ARG%"=="debug" goto arg_next
if /I "%ARG%"=="release" goto arg_next
rem cmd splits batch args on "=", so GAME^=wastes arrives as two args; the
rem game name is unused by setup, but accept the form for build.bat parity
if /I "%ARG%"=="GAME" goto arg_game_split
if /I "%ARG%"=="--game" goto arg_game_split
if /I "%ARG:~0,5%"=="GAME=" goto arg_next
echo setup.bat: unexpected argument "%~1"
echo usage: setup.bat [win64^|win32^|linux64^|linux32]
set "RC=2"
goto finish
:arg_os
set "OS=%~1"
goto arg_next
:arg_game_split
if "%~2"=="" goto arg_next
shift
goto arg_next
:arg_next
shift
goto arg_loop
:arg_done

cd /d "%SCRIPT_DIR%"
set "NUCLIDE_ROOT_WIN=%SCRIPT_DIR%"
set "NUCLIDE_GAME=%GAME%"
set "NUCLIDE_TARGET=setup"
set "NUCLIDE_OS=%OS%"
set "NUCLIDE_BUILDTYPE=debug"
set "NUCLIDE_PROJECTNAME="
set "NUCLIDE_LAUNCHER=setup.bat"

rem --- locate a MinGW/MSYS bash: MSYS2 first (space-free toolchain paths) ---
set "BASH_EXE="
set "BASH_KIND="
if defined MSYS2_ROOT call :try_bash msys2 "%MSYS2_ROOT%\usr\bin\bash.exe"
call :try_bash msys2 "C:\msys64\usr\bin\bash.exe"
call :try_bash msys2 "%USERPROFILE%\msys64\usr\bin\bash.exe"
call :try_bash git "%ProgramFiles%\Git\bin\bash.exe"
call :try_bash git "%ProgramFiles(x86)%\Git\bin\bash.exe"
call :try_bash git "%LOCALAPPDATA%\Programs\Git\bin\bash.exe"
call :try_bash git "%USERPROFILE%\scoop\apps\git\current\bin\bash.exe"
if not defined BASH_EXE (
    for /f "delims=" %%B in ('where bash 2^>nul') do (
        if not defined BASH_EXE (
            set "BASH_EXE=%%B"
            set "BASH_KIND=path"
        )
    )
)
if not defined BASH_EXE goto setup_try_winget

:have_bash
set "BASH_FLAGS=-c"
set "BASH_PREFIX="
if /I "%BASH_KIND%"=="msys2" (
    set "BASH_FLAGS=-lc"
    set "BASH_PREFIX=export MSYSTEM=MINGW64; export PATH=/mingw64/bin:/usr/bin:/bin:$HOME/bin; "
)

echo setup.bat: setup OS=%OS% using %BASH_KIND% bash (%BASH_EXE%)
"%BASH_EXE%" %BASH_FLAGS% "%BASH_PREFIX%exec sh ""$(cygpath -u ""$NUCLIDE_ROOT_WIN"")Tools/build.sh"""
set "RC=%ERRORLEVEL%"
if "%RC%"=="0" echo setup.bat: OK - next: bat\build-debug.bat / bat\build-release.bat
goto finish

:setup_try_winget
where winget >nul 2>&1
if errorlevel 1 goto no_bash_msg
echo setup.bat: no MSYS2 or Git Bash found - installing MSYS2 via winget...
winget install --id MSYS2.MSYS2 -e --accept-package-agreements --accept-source-agreements
if exist "C:\msys64\usr\bin\bash.exe" set "BASH_EXE=C:\msys64\usr\bin\bash.exe"
if not defined BASH_EXE if exist "%USERPROFILE%\msys64\usr\bin\bash.exe" set "BASH_EXE=%USERPROFILE%\msys64\usr\bin\bash.exe"
if not defined BASH_EXE goto no_bash_msg
set "BASH_KIND=msys2"
goto have_bash
:no_bash_msg
echo setup.bat: no MSYS2 or Git Bash found.
echo Install one of:
echo   MSYS2        https://www.msys2.org   (default C:\msys64, or set MSYS2_ROOT)
echo   Git for Windows https://git-scm.com  (provides Git Bash; still needs GNU make, e.g. scoop install mingw)
echo Make sure GNU make is available inside that shell, then re-run bat\setup.bat.
set "RC=1"
goto finish

:finish
if defined NUCLIDE_BATCH_NOPAUSE goto the_end
if defined HAD_ARGS goto the_end
pause
:the_end
exit /b %RC%

:try_bash
if defined BASH_EXE exit /b 0
if "%~2"=="" exit /b 0
if exist "%~2" (
    set "BASH_EXE=%~2"
    set "BASH_KIND=%~1"
)
exit /b 0
