@echo off
setlocal EnableExtensions
rem ===========================================================================
rem build-release.bat -- build the branded Nuclide engine binaries (release).
rem
rem Split out of the former build.bat (see also setup.bat /
rem build-debug.bat / newproject.bat). Builds, in order, the client engine and the dedicated
rem server for one OS, both as m-rel/sv-rel, by running the "engine"/
rem "dedicated" steps in Tools/build.sh in an MSYS2/Git Bash shell (the
rem Makefile needs a POSIX shell; cmd/PowerShell alone cannot run it -- see
rem AGENTS.md). Each step copies its output to the repo root as
rem <Name>_x64[.exe] / <Name>_x86[.exe] (dedicated: <Name>DS_...), with
rem <Name> from <game>\PROJECT (Tools/get-name.sh).
rem
rem Usage (any order):
rem   bat\build-release.bat                        engine + dedicated, win64, base\
rem   bat\build-release.bat [engine^|dedicated]      only that binary (default: both)
rem   bat\build-release.bat [win64^|win32^|linux64^|linux32]
rem                                          target OS (default: win64)
rem   bat\build-release.bat [<game>]               game dir at repo root (default:
rem                                          base), e.g. bat\build-release.bat win32
rem                                          wastes, or GAME=wastes
rem The matching "release" token is accepted and ignored, for symmetry with
rem the former build.bat forms; the opposite ("debug") token is an error so
rem a debug build cannot be produced by accident under this name -- use
rem build-debug.bat for that. Both types land on the same root filenames,
rem so a release build replaces the debug binaries.
rem
rem win32 needs mingw-w64-i686-gcc (bat\setup.bat win32 installs it); linux*
rem need a Linux host or the matching *-linux-gnu-gcc cross compiler.
rem
rem Environment:
rem   MSYS2_ROOT             MSYS2 install dir (searched: it, then C:\msys64)
rem   NUCLIDE_BATCH_NOPAUSE  set to 1 to never pause (scripts/CI)
rem
rem The build steps live in Tools/build.sh (passed NUCLIDE_* env vars): cmd
rem caps a command line at 8191 chars, which the inline shell logic exceeded,
rem and batch quoting mangles the nested quotes it needs. Release builds
rem need no DEBUG_LDFLAGS override (m-rel links with the still-supported
rem --dynamicbase). The root Makefile install step expects
rem release/^<game^> paths a win64 build never produces, so Tools/build.sh
rem calls the engine Makefile directly and copies the outputs itself.
rem Run bat\setup.bat first on a fresh machine. For cleaning, see
rem bat\clean-engine.bat (plain cmd, no shell needed).
rem ===========================================================================

set "OS=win64"
set "BUILDTYPE=release"
set "GAME=base"
set "GAME_SET="
set "SCOPE=all"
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
rem target/OS tokens are classified wherever they appear
if /I "%ARG%"=="engine" goto arg_scope
if /I "%ARG%"=="dedicated" goto arg_scope
if /I "%ARG%"=="all" goto arg_scope
if /I "%ARG%"=="win64" goto arg_os
if /I "%ARG%"=="win32" goto arg_os
if /I "%ARG%"=="linux64" goto arg_os
if /I "%ARG%"=="linux32" goto arg_os
if /I "%ARG%"=="release" goto arg_next
if /I "%ARG%"=="debug" goto arg_wrong_type
rem cmd splits batch args on "=", so GAME^=wastes arrives as two args; rejoin it
if /I "%ARG%"=="GAME" goto arg_game_split
if /I "%ARG%"=="--game" goto arg_game_split
if /I "%ARG:~0,5%"=="GAME=" goto arg_game_eq
rem anything else is the positional game dir
if defined GAME_SET goto arg_extra
set "GAME=%~1"
set "GAME_SET=1"
goto arg_next
:arg_scope
set "SCOPE=%~1"
goto arg_next
:arg_os
set "OS=%~1"
goto arg_next
:arg_wrong_type
echo build-release.bat: "debug" is not this script's build type - use build-debug.bat for a debug build
echo usage: build-release.bat [engine^|dedicated^|all] [win64^|win32^|linux64^|linux32] [release] [GAME]
set "RC=2"
goto finish
:arg_game_split
if "%~2"=="" goto arg_next
set "GAME=%~2"
set "GAME_SET=1"
shift
goto arg_next
:arg_game_eq
set "GAME=%ARG:~5%"
set "GAME_SET=1"
goto arg_next
:arg_extra
echo build-release.bat: unexpected extra argument "%~1"
echo usage: build-release.bat [engine^|dedicated^|all] [win64^|win32^|linux64^|linux32] [release] [GAME]
set "RC=2"
goto finish
:arg_next
shift
goto arg_loop
:arg_done
if "%GAME%"=="" set "GAME=base"

cd /d "%SCRIPT_DIR%"
set "NUCLIDE_ROOT_WIN=%SCRIPT_DIR%"
set "NUCLIDE_GAME=%GAME%"
set "NUCLIDE_OS=%OS%"
set "NUCLIDE_BUILDTYPE=%BUILDTYPE%"
set "NUCLIDE_PROJECTNAME="
set "NUCLIDE_LAUNCHER=build-release.bat"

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
if not defined BASH_EXE goto no_bash_msg

:have_bash
set "BASH_FLAGS=-c"
set "BASH_PREFIX="
if /I "%BASH_KIND%"=="msys2" (
    set "BASH_FLAGS=-lc"
    set "BASH_PREFIX=export MSYSTEM=MINGW64; export PATH=/mingw64/bin:/usr/bin:/bin:$HOME/bin; "
)

echo build-release.bat: %SCOPE% OS=%OS% type=%BUILDTYPE% for game "%GAME%" using %BASH_KIND% bash (%BASH_EXE%)
if /I not "%SCOPE%"=="dedicated" call :run_target engine
if "%RC%"=="0" if /I not "%SCOPE%"=="engine" call :run_target dedicated
if not "%RC%"=="0" goto finish

rem echo the expected root outputs (<Name> from <game>\PROJECT, like
rem Tools/get-name.sh; only a summary -- Tools/build.sh did the copying)
set "NAME=%GAME%"
if exist "%GAME%\PROJECT" set /p "NAME="<"%GAME%\PROJECT"
if "%NAME%"=="" set "NAME=%GAME%"
set "NAME=%NAME: =%"
set "NAME=%NAME:-=%"
if "%NAME%"=="" set "NAME=%GAME%"
set "ARCHSUFFIX=_x64"
set "EXT=.exe"
if /I "%OS%"=="win32" set "ARCHSUFFIX=_x86"
if /I "%OS%"=="linux64" set "EXT="
if /I "%OS%"=="linux32" set "ARCHSUFFIX=_x86"
if /I "%OS%"=="linux32" set "EXT="
if /I not "%SCOPE%"=="dedicated" echo build-release.bat: engine -^> %NAME%%ARCHSUFFIX%%EXT%
if /I not "%SCOPE%"=="engine" echo build-release.bat: dedicated -^> %NAME%DS%ARCHSUFFIX%%EXT%
echo build-release.bat: OK - %SCOPE% %OS% %BUILDTYPE% for game "%GAME%"
goto finish

:run_target
set "NUCLIDE_TARGET=%~1"
echo build-release.bat: %~1 OS=%OS% type=%BUILDTYPE%
"%BASH_EXE%" %BASH_FLAGS% "%BASH_PREFIX%exec sh ""$(cygpath -u ""$NUCLIDE_ROOT_WIN"")Tools/build.sh"""
set "RC=%ERRORLEVEL%"
exit /b %RC%

:no_bash_msg
echo build-release.bat: no MSYS2 or Git Bash found.
echo Install one of:
echo   MSYS2        https://www.msys2.org   (default C:\msys64, or set MSYS2_ROOT)
echo   Git for Windows https://git-scm.com  (provides Git Bash; still needs GNU make, e.g. scoop install mingw)
echo Make sure GNU make is available inside that shell, then re-run bat\build-release.bat. Run bat\setup.bat first on a fresh machine.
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
