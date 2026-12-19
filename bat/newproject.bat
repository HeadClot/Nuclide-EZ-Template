@echo off
setlocal EnableExtensions
rem ===========================================================================
rem newproject.bat -- scaffold a new game project, interactively.
rem
rem No arguments: run it and answer two prompts (this restores the former
rem "build.bat newproject" interactive flow as its own launcher, next to
rem setup.bat / build-debug.bat / build-release.bat):
rem
rem   New project folder name:            folder to create at the repo root,
rem                                       e.g. wastes (plain name only: no
rem                                       path separators, spaces or wildcards)
rem   Project display name [<folder>]:    branding written to PROJECT etc.;
rem                                       blank = use the folder name. May
rem                                       contain spaces, e.g. Mass Melee --
rem                                       the derived engine binary name
rem                                       strips them (MassMelee_x64.exe).
rem
rem It finds MSYS2 or Git Bash and runs the "newproject" steps in
rem Tools/build.sh there (the Makefile needs a POSIX shell; cmd/PowerShell
rem alone cannot run it -- see AGENTS.md). The scaffold copies src/,
rem scripts/, decls/, engine.h, liblist.gam, PLUGINS, quake.rc,
rem settings.scr and the default configs from base\ (content dirs created
rem empty), renames the branding to the display name (PROJECT, liblist.gam
rem title/gamedir, engine.h GAME_BASEGAMES, default_<folder>.cfg), refuses
rem to overwrite an existing path, then verifies the scaffold builds. A
rem failed verification build exits non-zero and leaves the scaffold in
rem place for debugging.
rem
rem Environment:
rem   MSYS2_ROOT             MSYS2 install dir (searched: it, then C:\msys64)
rem   NUCLIDE_BATCH_NOPAUSE  set to 1 to never pause (scripts/CI)
rem
rem Run bat\setup.bat first on a fresh machine (it also fetches fteqcc, which
rem the verification build needs). Next after scaffolding: bat\build-debug.bat
rem / bat\build-release.bat for the branded engine, and "make game" in a POSIX
rem shell for the game logic.
rem ===========================================================================

set "RC=0"
rem capture the script dir before any shift (shift moves %0 too, after
rem which %~dp0 would be derived from the first argument, i.e. the
rem caller's cwd, not this script's dir -- see clean.bat). These
rem launchers live in bat\ under the repo root, so resolve the parent of
rem the script dir: every path below is relative to the repo root.
set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "SCRIPT_DIR=%%~fI\"

rem this launcher is prompts-only: refuse arguments instead of guessing
if not "%~1"=="" goto bad_args

cd /d "%SCRIPT_DIR%"
set "NUCLIDE_ROOT_WIN=%SCRIPT_DIR%"
set "NUCLIDE_TARGET=newproject"
set "NUCLIDE_OS=win64"
set "NUCLIDE_BUILDTYPE=debug"
set "NUCLIDE_LAUNCHER=newproject.bat"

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

rem --- prompts (the whole point of this launcher: no arguments) ---
echo newproject.bat: scaffolding a new game project from base\ (no arguments - answer the prompts)
set "GAME="
set /p "GAME=New project folder name: "
if "%GAME%"=="" goto bad_folder
if "%GAME%"=="." goto bad_folder
if "%GAME%"==".." goto bad_folder
if not "%GAME: =%"=="%GAME%" goto bad_folder
if not "%GAME::=%"=="%GAME%" goto bad_folder
echo(%GAME% | findstr /L /C:"\" /C:"/" /C:"*" /C:"?" /C:".." >nul && goto bad_folder

set "PROJECTNAME="
set /p "PROJECTNAME=Project display name [%GAME%] (blank = use folder name): "
if "%PROJECTNAME%"=="" set "PROJECTNAME=%GAME%"

set "NUCLIDE_GAME=%GAME%"
set "NUCLIDE_PROJECTNAME=%PROJECTNAME%"
echo newproject.bat: dir=%GAME% name=%PROJECTNAME% using %BASH_KIND% bash (%BASH_EXE%)
"%BASH_EXE%" %BASH_FLAGS% "%BASH_PREFIX%exec sh ""$(cygpath -u ""$NUCLIDE_ROOT_WIN"")Tools/build.sh"""
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" goto finish
echo newproject.bat: OK - project "%GAME%" (%PROJECTNAME%) ready
echo newproject.bat: next: bat\build-debug.bat win64 %GAME%  /  bat\build-release.bat win64 %GAME%
goto finish

:bad_args
echo newproject.bat: takes no arguments - run it with none and answer the prompts
echo usage: newproject.bat
set "RC=2"
goto finish
:bad_folder
echo newproject.bat: invalid folder name "%GAME%" (want a plain folder name at the repo root: no path separators, spaces, wildcards or parent refs)
set "RC=2"
goto finish
:no_bash_msg
echo newproject.bat: no MSYS2 or Git Bash found.
echo Install one of:
echo   MSYS2        https://www.msys2.org   (default C:\msys64, or set MSYS2_ROOT)
echo   Git for Windows https://git-scm.com  (provides Git Bash; still needs GNU make, e.g. scoop install mingw)
echo Make sure GNU make is available inside that shell, then re-run bat\newproject.bat. Run bat\setup.bat first on a fresh machine.
set "RC=1"
goto finish

:finish
if defined NUCLIDE_BATCH_NOPAUSE goto the_end
if not "%~1"=="" goto the_end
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
