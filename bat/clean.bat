@echo off
setlocal EnableExtensions
rem ===========================================================================
rem clean.bat -- remove compiled Nuclide game logic on Windows.
rem
rem This is the game-logic half of cleaning (the Makefile's clean-game),
rem split from branded engines, which clean-engine.bat removes instead.
rem It supersedes the former "build.bat clean" target: that ran
rem "make clean-game", which only deletes progs.dat/csprogs.dat/menu.dat,
rem missing hud.dat, the rules progs in <game>\progs\ and the map progs
rem in <game>\maps\.
rem
rem Unlike setup.bat/build-debug.bat/build-release.bat this needs no
rem MSYS2/Git Bash, GNU make or fteqcc: deleting files is plain cmd, so it
rem works from cmd/PowerShell and CI even on a machine that cannot build.
rem
rem Usage (module tokens classified wherever they appear):
rem   bat\clean.bat                          all modules for base\   (default)
rem   bat\clean.bat ^<game^>                   all modules for ^<game^>\, e.g. wastes
rem   bat\clean.bat ^<module^> [^<game^>]       module: game client server menu hud
rem                                        rules maps (alias: mapc)
rem   bat\clean.bat GAME=wastes              Makefile-style selection (also
rem                                        GAME wastes and --game wastes;
rem                                        cmd splits on "=", rejoined below)
rem
rem Removes, per module (only what the Makefile's game target compiles):
rem   client  csprogs.dat/.lno (+ csqccore.txt)
rem   server  progs.dat/.lno   (+ ssqccore.txt)
rem   menu    menu.dat/.lno    (+ menucore.txt)
rem   hud     hud.dat/.lno
rem   rules   <game>\progs\*.dat/.lno
rem   maps    <game>\maps\*.dat/.lno   (compiled map progs only;
rem                                      .bsp/.mdl and other content stay)
rem "game" (the default) is all of the above. Branded engine binaries
rem at the repo root (<Name>_x64[.exe] etc.) and fteqcc are NOT touched:
rem see bat\clean-engine.bat for the engines; delete fteqcc[.exe] by hand.
rem
rem Exit 0 when done (idempotent - nothing present is fine), 1 if the
rem game dir does not exist or a file could not be deleted (the engine
rem is probably running with it open), 2 on a usage error.
rem
rem Environment:
rem   NUCLIDE_BATCH_NOPAUSE  set to 1 to never pause (scripts/CI)
rem ===========================================================================

set "TARGET=game"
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
rem module tokens are classified wherever they appear
if /I "%ARG%"=="game" goto arg_target
if /I "%ARG%"=="client" goto arg_target
if /I "%ARG%"=="server" goto arg_target
if /I "%ARG%"=="menu" goto arg_target
if /I "%ARG%"=="hud" goto arg_target
if /I "%ARG%"=="rules" goto arg_target
if /I "%ARG%"=="maps" goto arg_target
if /I "%ARG%"=="mapc" goto arg_target_maps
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
:arg_target_maps
set "TARGET=maps"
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
echo clean.bat: unexpected extra argument "%~1"
echo usage: clean.bat [game^|client^|server^|menu^|hud^|rules^|maps] [GAME]
set "RC=2"
goto finish
:arg_next
shift
goto arg_loop
:arg_done
if "%GAME%"=="" set "GAME=base"

cd /d "%ROOT_WIN%"

rem --- validate the game dir: a plain folder name at the repo root --------
rem (it becomes the prefix of every path deleted below, so refuse anything
rem that could escape it - separators, wildcards, parent refs)
if "%GAME%"=="." goto bad_game
if "%GAME%"==".." goto bad_game
echo(%GAME% | findstr /L /C:"\" /C:"/" /C:"*" /C:"?" /C:".." >nul && goto bad_game
if not exist "%GAME%\" goto no_game

echo clean.bat: cleaning %TARGET% game logic for game "%GAME%"

if /I "%TARGET%"=="game" call :clean_all
if /I "%TARGET%"=="client" call :clean_client
if /I "%TARGET%"=="server" call :clean_server
if /I "%TARGET%"=="menu" call :clean_menu
if /I "%TARGET%"=="hud" call :clean_hud
if /I "%TARGET%"=="rules" call :clean_rules
if /I "%TARGET%"=="maps" call :clean_maps

if "%FAILED%"=="0" goto clean_ok
set "RC=1"
echo clean.bat: FAILED - %FAILED% file(s) could not be deleted (is the engine running?)
goto finish
:clean_ok
if "%REMOVED%"=="0" echo clean.bat: nothing to clean for game "%GAME%"
echo clean.bat: OK - removed %REMOVED% file(s) for game "%GAME%"
echo clean.bat: branded engine binaries are removed by bat\clean-engine.bat
goto finish

:bad_game
echo clean.bat: invalid game dir "%GAME%" (want a plain folder name at the repo root)
set "RC=2"
goto finish
:no_game
echo clean.bat: game dir not found: "%GAME%\"
set "RC=1"
goto finish

:clean_all
call :clean_client
call :clean_server
call :clean_menu
call :clean_hud
call :clean_rules
call :clean_maps
exit /b 0
:clean_client
call :del_one "%GAME%\csprogs.dat"
call :del_one "%GAME%\csprogs.lno"
call :del_one "%GAME%\csqccore.txt"
exit /b 0
:clean_server
call :del_one "%GAME%\progs.dat"
call :del_one "%GAME%\progs.lno"
call :del_one "%GAME%\ssqccore.txt"
exit /b 0
:clean_menu
call :del_one "%GAME%\menu.dat"
call :del_one "%GAME%\menu.lno"
call :del_one "%GAME%\menucore.txt"
exit /b 0
:clean_hud
call :del_one "%GAME%\hud.dat"
call :del_one "%GAME%\hud.lno"
exit /b 0
:clean_rules
call :del_pattern "%GAME%\progs" "*.dat"
call :del_pattern "%GAME%\progs" "*.lno"
exit /b 0
:clean_maps
call :del_pattern "%GAME%\maps" "*.dat"
call :del_pattern "%GAME%\maps" "*.lno"
exit /b 0

:del_pattern
for %%F in ("%~1\%~2") do call :del_one "%%F"
exit /b 0

:del_one
if not exist "%~1" exit /b 0
echo   removing %~1
del /f /q "%~1" >nul 2>&1
if exist "%~1" (
    echo clean.bat: WARNING - could not delete "%~1"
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
