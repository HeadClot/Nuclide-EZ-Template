@echo off
setlocal EnableExtensions
rem ===========================================================================
rem clean-engine.bat -- remove branded Nuclide engine binaries on Windows.
rem
rem This is the engine half of cleaning (the Makefile's clean-engine),
rem split from game logic, which clean.bat removes instead. It deletes
rem the binaries build-debug.bat/build-release.bat copy to the repo root:
rem <Name>_x64[.exe] / <Name>_x86[.exe] (dedicated: <Name>DS_...).
rem
rem Unlike build-debug.bat/build-release.bat/setup.bat this needs no
rem MSYS2/Git Bash, GNU make or gcc: deleting files is plain cmd, so it
rem works from cmd/PowerShell and CI even on a machine that cannot build.
rem
rem Usage (mirrors bat\build-debug.bat/bat\build-release.bat's forms):
rem   bat\clean-engine.bat                  all variants for base\: client and
rem                                     dedicated, _x64 and _x86, with and
rem                                     without .exe
rem   bat\clean-engine.bat ^<game^>            all variants for ^<game^>\
rem   bat\clean-engine.bat engine^|dedicated [win64^|win32^|linux64^|linux32]
rem                                     [debug^|release] [^<game^>]  (any
rem                                     order, like the build launchers)
rem   bat\clean-engine.bat GAME=wastes      Makefile-style selection (also
rem                                     GAME wastes and --game wastes;
rem                                     cmd splits on "=", rejoined below)
rem
rem Narrowing mirrors what build-debug.bat/build-release.bat build:
rem engine = client only, dedicated = DS only; win64/linux64 = _x64,
rem win32/linux32 = _x86; win* builds carry .exe, linux* builds are
rem extensionless. The debug/release token is accepted for symmetry
rem with the build launchers but ignored: both build types land on the
rem same root filename.
rem <Name> is the first line of <game>\PROJECT with spaces and dashes
rem stripped (Tools/get-name.sh), falling back to the game dir name.
rem
rem NOT touched: stock engine binaries dropped at the root (fteqw[.exe]
rem etc. - they are not branded <Name>_...), fteqcc[.exe], game logic
rem (clean.bat), and the build intermediates under
rem ThirdParty\fteqw\engine\debug|release. To clean those intermediates
rem run "make -C ThirdParty/fteqw/engine clean" in a POSIX shell (the
rem Makefile's clean-engine target does that plus the root binaries).
rem
rem Exit 0 when done (idempotent - nothing present is fine), 1 if the
rem game dir does not exist or a file could not be deleted (the engine
rem is probably running), 2 on a usage error.
rem
rem Environment:
rem   NUCLIDE_BATCH_NOPAUSE  set to 1 to never pause (scripts/CI)
rem ===========================================================================

set "TARGET="
set "OS="
set "GAME=base"
set "GAME_SET="
set "REMOVED=0"
set "FAILED=0"
set "RC=0"
rem capture the script dir before the arg loop shifts %0 (shift moves %0
rem too, after which %~dp0 would be derived from the first argument).
rem These launchers live in bat\ under the repo root, so resolve the
rem parent of the script dir: every path below is relative to the root.
set "ROOT_WIN=%~dp0"
for %%I in ("%ROOT_WIN%..") do set "ROOT_WIN=%%~fI\"
if not "%~1"=="" set "HAD_ARGS=1"

:arg_loop
if "%~1"=="" goto arg_done
set "ARG=%~1"
rem target/OS tokens are classified wherever they appear
if /I "%ARG%"=="engine" goto arg_target
if /I "%ARG%"=="dedicated" goto arg_target
if /I "%ARG%"=="all" goto arg_target
if /I "%ARG%"=="win64" goto arg_os
if /I "%ARG%"=="win32" goto arg_os
if /I "%ARG%"=="linux64" goto arg_os
if /I "%ARG%"=="linux32" goto arg_os
rem accepted (build-launcher symmetry) but not used: see header
if /I "%ARG%"=="debug" goto arg_next
if /I "%ARG%"=="release" goto arg_next
rem cmd splits batch args on "=", so GAME^=wastes arrives as two args
if /I "%ARG%"=="GAME" goto arg_game_split
if /I "%ARG%"=="--game" goto arg_game_split
if /I "%ARG:~0,5%"=="GAME=" goto arg_game_eq
rem anything else is the positional game dir
if defined GAME_SET goto arg_extra
set "GAME=%~1"
set "GAME_SET=1"
goto arg_next
:arg_target
set "TARGET=%~1"
goto arg_next
:arg_os
set "OS=%~1"
goto arg_next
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
echo clean-engine.bat: unexpected extra argument "%~1"
echo usage: clean-engine.bat [engine^|dedicated^|all] [win64^|win32^|linux64^|linux32] [debug^|release] [GAME]
set "RC=2"
goto finish
:arg_next
shift
goto arg_loop
:arg_done
if "%GAME%"=="" set "GAME=base"
if not defined TARGET set "TARGET=all"

cd /d "%ROOT_WIN%"

rem --- validate the game dir and derive the branded <Name> ----------------
rem (both become the prefix of every path deleted below, so refuse
rem anything that could escape the repo root - separators, wildcards)
if "%GAME%"=="." goto bad_game
if "%GAME%"==".." goto bad_game
echo(%GAME% | findstr /L /C:"\" /C:"/" /C:"*" /C:"?" /C:".." >nul && goto bad_game
if not exist "%GAME%\" goto no_game

set "NAME=%GAME%"
if exist "%GAME%\PROJECT" set /p "NAME="<"%GAME%\PROJECT"
if "%NAME%"=="" set "NAME=%GAME%"
set "NAME=%NAME: =%"
set "NAME=%NAME:-=%"
if "%NAME%"=="" set "NAME=%GAME%"
if "%NAME%"=="." goto bad_name
if "%NAME%"==".." goto bad_name
echo(%NAME% | findstr /L /C:"\" /C:"/" /C:"*" /C:"?" /C:".." >nul && goto bad_name

rem --- resolve the OS narrowing to the build launchers' suffix + extension ---
set "ARCHSUFFIX="
set "EXT="
if /I "%OS%"=="win64" set "ARCHSUFFIX=_x64"
if /I "%OS%"=="win64" set "EXT=.exe"
if /I "%OS%"=="win32" set "ARCHSUFFIX=_x86"
if /I "%OS%"=="win32" set "EXT=.exe"
if /I "%OS%"=="linux64" set "ARCHSUFFIX=_x64"
if /I "%OS%"=="linux32" set "ARCHSUFFIX=_x86"

if defined OS (set "SCOPE=%TARGET% %OS%") else (set "SCOPE=%TARGET% (all OS variants)")
echo clean-engine.bat: cleaning branded engine binaries for game "%GAME%" (name "%NAME%", %SCOPE%)

if /I not "%TARGET%"=="dedicated" call :clean_client
if /I not "%TARGET%"=="engine" call :clean_dedicated

if "%FAILED%"=="0" goto clean_ok
set "RC=1"
echo clean-engine.bat: FAILED - %FAILED% file(s) could not be deleted (is the engine running?)
goto finish
:clean_ok
if "%REMOVED%"=="0" echo clean-engine.bat: nothing to clean for game "%GAME%"
echo clean-engine.bat: OK - removed %REMOVED% file(s) for game "%GAME%"
echo clean-engine.bat: game logic is removed by bat\clean.bat
goto finish

:bad_game
echo clean-engine.bat: invalid game dir "%GAME%" (want a plain folder name at the repo root)
set "RC=2"
goto finish
:no_game
echo clean-engine.bat: game dir not found: "%GAME%\"
set "RC=1"
goto finish
:bad_name
echo clean-engine.bat: invalid branded name "%NAME%" from "%GAME%\PROJECT"
set "RC=2"
goto finish

:clean_client
if defined OS (
    call :del_one "%NAME%%ARCHSUFFIX%%EXT%"
    exit /b 0
)
call :del_one "%NAME%_x64.exe"
call :del_one "%NAME%_x64"
call :del_one "%NAME%_x86.exe"
call :del_one "%NAME%_x86"
exit /b 0
:clean_dedicated
if defined OS (
    call :del_one "%NAME%DS%ARCHSUFFIX%%EXT%"
    exit /b 0
)
call :del_one "%NAME%DS_x64.exe"
call :del_one "%NAME%DS_x64"
call :del_one "%NAME%DS_x86.exe"
call :del_one "%NAME%DS_x86"
exit /b 0

:del_one
if not exist "%~1" exit /b 0
echo   removing %~1
del /f /q "%~1" >nul 2>&1
if exist "%~1" (
    echo clean-engine.bat: WARNING - could not delete "%~1"
    set /a FAILED+=1
) else (
    set /a REMOVED+=1
)
exit /b 0

:finish
if defined NUCLIDE_BATCH_NOPAUSE goto the_end
if defined HAD_ARGS goto the_end
pause
:the_end
exit /b %RC%
