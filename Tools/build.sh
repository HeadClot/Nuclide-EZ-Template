#!/bin/sh
# Shared helper for bat\setup.bat / bat\build-debug.bat / bat\build-release.bat /
# bat\newproject.bat: Nuclide build steps for Windows shells (MSYS2/Git Bash).
# The .bat launchers pass NUCLIDE_ROOT_WIN / NUCLIDE_GAME / NUCLIDE_TARGET /
# NUCLIDE_OS / NUCLIDE_BUILDTYPE / NUCLIDE_LAUNCHER via the environment.
# Kept in a file because cmd.exe caps a command line at 8191 chars and
# batch quoting mangles the nested quotes this logic needs; the .bat files
# stay thin launchers that only locate a shell and set the variables above
# (targets setup/engine/dedicated/newproject; the older game/... targets
# below are now only reachable by invoking this file directly with
# NUCLIDE_TARGET).
#
ROOT=$(cygpath -u "$NUCLIDE_ROOT_WIN");
GAME=$NUCLIDE_GAME;
TARGET=$(echo $NUCLIDE_TARGET | tr A-Z a-z);
OS=$NUCLIDE_OS;
BUILDTYPE=$NUCLIDE_BUILDTYPE;
PROJECTNAME=$NUCLIDE_PROJECTNAME;
LAUNCHER=$NUCLIDE_LAUNCHER;
if [ -z "$LAUNCHER" ]; then LAUNCHER=Tools/build.sh; fi;
cd "$ROOT" || { echo "$LAUNCHER: cannot enter repo root";
exit 1;
};
case $(uname -s) in MINGW*|MSYS*|CYGWIN*) ;;
*) echo "$LAUNCHER: not a MinGW/MSYS/Cygwin shell - install MSYS2 or Git for Windows";
exit 1;;
esac;
command -v make >/dev/null 2>&1 || { echo "$LAUNCHER: GNU make not found in this shell";
echo 'MSYS2: pacman -S mingw-w64-x86_64-make    MinGW: scoop install mingw';
exit 1;
};
QCC_REL=;
if [ -f fteqcc.exe ];
then QCC_REL=../../../fteqcc.exe;
elif [ -f fteqcc ];
then QCC_REL=../../../fteqcc;
fi;
if [ -z "$QCC_REL" ] && [ "$TARGET" != fteqcc ] && [ "$TARGET" != clean ] && [ "$TARGET" != docs ] && [ "$TARGET" != setup ];
then echo "$LAUNCHER: fteqcc not found at repo root";
echo 'Get the Win64 zip from https://www.fteqcc.org and copy fteqcc64.exe to fteqcc.exe (plus an extensionless copy named fteqcc), or run bat\setup.bat';
exit 1;
fi;
case $TARGET in game) [ -d "$GAME/src" ] || { echo "$LAUNCHER: game src dir not found:" "$GAME/src";
exit 1;
};
cp src/cvar_defaults.cfg "$GAME/default_cvar.cfg" || exit 1;
if [ -f "$GAME/DEPENDS" ];
then DEP=$(head -n 1 "$GAME/DEPENDS");
echo "$LAUNCHER: building dependency game" $DEP 'first';
cp src/cvar_defaults.cfg "$DEP/default_cvar.cfg" && make -C "$DEP/src" MAKE=make QCC=$QCC_REL || exit 1;
fi;
make -C "$GAME/src" MAKE=make QCC=$QCC_REL;;
client|server|menu|hud|rules|maps) [ -d "$GAME/src/$TARGET" ] || { echo "$LAUNCHER: module dir not found:" "$GAME/src/$TARGET";
exit 1;
};
make -C "$GAME/src/$TARGET" MAKE=make QCC=$QCC_REL;;
fteqcc) make fteqcc FTE_TARGET=win64 MAKE=make || exit 1;
for cand in ThirdParty/fteqw/engine/release/fteqcc64.exe ThirdParty/fteqw/engine/release/fteqcc.exe ThirdParty/fteqw/engine/release/fteqcc;
do if [ -f "$cand" ];
then cp "$cand" fteqcc.exe && cp "$cand" fteqcc && break;
fi;
done;
[ -f fteqcc.exe ] || { echo "$LAUNCHER: fteqcc build left no binary - needs a MinGW64 C compiler (MSYS2: pacman -S mingw-w64-x86_64-gcc)";
exit 1;
};;
engine|dedicated) OS=$(echo $OS | tr A-Z a-z);
TYPE=$(echo $BUILDTYPE | tr A-Z a-z);
case $OS in win64) FT=win64;
ARCH=x86_64;
CCX=gcc;
CXX=g++;
PKG=pkg-config;
BSFX=64;
DSFX=sv64;
OSFX=_x64;
EXE=.exe;
command -v gcc >/dev/null || { echo "$LAUNCHER: win64 needs MinGW64 gcc - MSYS2: pacman -S mingw-w64-x86_64-gcc mingw-w64-x86_64-pkg-config";
exit 1;
};;
win32) FT=win32;
PATH=/mingw32/bin:$PATH;
ARCH=i686;
CCX=i686-w64-mingw32-gcc;
CXX=i686-w64-mingw32-g++;
PKG=i686-w64-mingw32-pkg-config;
BSFX=;
DSFX=sv;
OSFX=_x86;
EXE=.exe;
command -v $CCX >/dev/null || { echo "$LAUNCHER: win32 needs a 32-bit MinGW gcc - MSYS2: pacman -S mingw-w64-i686-gcc mingw-w64-i686-pkgconf";
exit 1;
};
command -v $PKG >/dev/null || PKG=pkg-config;;
linux64) FT=linux64;
ARCH=x86_64;
CCX=x86_64-linux-gnu-gcc;
CXX=x86_64-linux-gnu-g++;
PKG=x86_64-linux-gnu-pkg-config;
BSFX=64;
DSFX=-sv64;
OSFX=_x64;
EXE=;
command -v $CCX >/dev/null || { echo "$LAUNCHER: linux64 needs a Linux host or x86_64-linux-gnu-gcc cross compiler (none found); on Linux use make engine-lin64";
exit 1;
};;
linux32) FT=linux32;
ARCH=i686;
CCX=i686-linux-gnu-gcc;
CXX=i686-linux-gnu-g++;
PKG=i686-linux-gnu-pkg-config;
BSFX=32;
DSFX=-sv32;
OSFX=_x86;
EXE=;
command -v $CCX >/dev/null || { echo "$LAUNCHER: linux32 needs a Linux host or i686-linux-gnu-gcc cross compiler (none found); on Linux use make engine-lin32";
exit 1;
};;
*) echo "$LAUNCHER: unknown OS:" $OS '(want win64|win32|linux64|linux32)';
exit 2;;
esac;
case $TYPE in debug) TSFX=dbg;
OUT_DIR=debug;
EXTRA=;
case $OS in win*) EXTRA=DEBUG_LDFLAGS=-Wl,--disable-dynamicbase;;
esac;;
release) TSFX=rel;
OUT_DIR=release;
EXTRA=;;
*) echo "$LAUNCHER: unknown build type:" $TYPE '(want debug|release)';
exit 2;;
esac;
if [ "$TARGET" = dedicated ];
then BTGT=sv-$TSFX;
else BTGT=m-$TSFX;
fi;
echo "$LAUNCHER:" $TARGET $OS $TYPE 'with' $CCX;
cp "$GAME/engine.h" ThirdParty/fteqw/engine/common/config_$GAME.h || exit 1;
make -C ThirdParty/fteqw/engine makelibs FTE_TARGET=$FT ARCH=$ARCH CC=$CCX CXX=$CXX PKGCONFIG=$PKG MAKE=make || exit 1;
make -C ThirdParty/fteqw/engine -j8 $BTGT FTE_CONFIG=$GAME FTE_TARGET=$FT ARCH=$ARCH CC=$CCX CXX=$CXX PKGCONFIG=$PKG MAKE=make $EXTRA || exit 1;
NAME=$(./Tools/get-name.sh $GAME);
if [ "$TARGET" = dedicated ];
then SRC=ThirdParty/fteqw/engine/$OUT_DIR/$GAME$DSFX$EXE;
DST=$NAME"DS"$OSFX$EXE;
else SRC=ThirdParty/fteqw/engine/$OUT_DIR/$GAME$BSFX$EXE;
DST=$NAME$OSFX$EXE;
fi;
cp "$SRC" "$DST" || { echo "$LAUNCHER: binary not found at" $SRC;
exit 1;
};
echo "$LAUNCHER:" $TARGET '->' $DST;;
setup) OS=$(echo $OS | tr A-Z a-z);
echo "$LAUNCHER: setting up Nuclide build prerequisites...";
case $(uname -s) in MSYS*|MINGW*) if command -v pacman >/dev/null;
then PKGS='git unzip mingw-w64-x86_64-gcc mingw-w64-x86_64-pkg-config';
if [ "$OS" = win32 ];
then PKGS=$PKGS mingw-w64-i686-gcc mingw-w64-i686-pkgconf;
PATH=/mingw32/bin:$PATH;
fi;
echo "$LAUNCHER: pacman packages:" $PKGS;
pacman -S --noconfirm --needed $PKGS || { echo "$LAUNCHER: pacman install failed - syncing and upgrading MSYS2 (partial upgrades are unsupported)...";
pacman -Sy --noconfirm || exit 1;
pacman -Syu --noconfirm || { echo "$LAUNCHER: MSYS2 upgrade incomplete - please re-run bat\setup.bat";
exit 1;
};
pacman -S --noconfirm --needed $PKGS || { echo "$LAUNCHER: pacman failed";
exit 1;
};
};
else echo "$LAUNCHER: pacman not found - skipping toolchain install";
fi;;
*) echo "$LAUNCHER: no pacman in this shell (Git Bash?) - skipping toolchain install; MSYS2 recommended: https://www.msys2.org";;
esac;
command -v git >/dev/null || { echo "$LAUNCHER: git not found - install Git for Windows";
exit 1;
};
if [ ! -d ThirdParty/fteqw/.git ];
then echo "$LAUNCHER: cloning FTEQW (shallow)...";
git clone --depth 1 https://github.com/fte-team/fteqw ThirdParty/fteqw || exit 1;
else echo "$LAUNCHER: updating FTEQW...";
git -C ThirdParty/fteqw pull --ff-only || echo "$LAUNCHER: WARNING: git pull failed (local changes?) - continuing with existing checkout";
fi;
if [ ! -f fteqcc.exe ];
then echo "$LAUNCHER: fetching fteqcc...";
ZIPURL=$(curl -fsSL https://www.fteqcc.org | grep -o 'https://fastdl.idtech.space/bin/fteqcc-win-x86_64-[0-9-]*\.zip' | head -n 1);
if [ -n "$ZIPURL" ];
then curl -fL $ZIPURL -o /tmp/fteqcc-dl.zip && rm -rf /tmp/fteqcc-dl && mkdir -p /tmp/fteqcc-dl && unzip -o -q /tmp/fteqcc-dl.zip -d /tmp/fteqcc-dl && cp $(find /tmp/fteqcc-dl -name fteqcc64.exe | head -n 1) fteqcc.exe;
fi;
if [ ! -f fteqcc.exe ];
then echo "$LAUNCHER: download failed - building fteqcc from source...";
make -j8 fteqcc FTE_TARGET=win64 MAKE=make || exit 1;
cp ThirdParty/fteqw/engine/release/fteqcc64.exe fteqcc.exe || cp ThirdParty/fteqw/engine/release/fteqcc.exe fteqcc.exe || exit 1;
fi;
fi;
[ -f fteqcc ] || cp fteqcc.exe fteqcc;
case $OS in win64) make -C ThirdParty/fteqw/engine makelibs FTE_TARGET=win64 ARCH=x86_64 CC=gcc CXX=g++ PKGCONFIG=pkg-config MAKE=make || exit 1;;
win32) PATH=/mingw32/bin:$PATH;
make -C ThirdParty/fteqw/engine makelibs FTE_TARGET=win32 ARCH=i686 CC=i686-w64-mingw32-gcc CXX=i686-w64-mingw32-g++ PKGCONFIG=i686-w64-mingw32-pkg-config MAKE=make || exit 1;;
linux64|linux32) echo "$LAUNCHER: skipping makelibs for" $OS '- run setup + engine builds on a Linux host';;
*) echo "$LAUNCHER: unknown OS:" $OS '(want win64|win32|linux64|linux32)';
exit 2;;
esac;
echo "$LAUNCHER: setup complete - next: bat\build-debug.bat / bat\build-release.bat";;
newproject|new|project|init)
if [ -z "$GAME" ] || [ "$GAME" = base ]; then
echo "$LAUNCHER: usage: newproject <dir> [Name]  (dir = new folder at repo root; or run bat\newproject.bat with no arguments and answer the prompts)";
exit 2;
fi;
case $GAME in
*/*) echo "$LAUNCHER: <dir> must be a plain folder name, not a path:" $GAME;
exit 2;;
esac;
if [ -e "$GAME" ]; then
echo "$LAUNCHER:" $GAME 'already exists - refusing to overwrite';
exit 1;
fi;
PNAME=$PROJECTNAME;
if [ -z "$PNAME" ]; then PNAME=$GAME; fi;
LOWER=$(echo $GAME | tr A-Z a-z);
echo "$LAUNCHER: scaffolding Nuclide project" $GAME '(name:' $PNAME ') from base/...';
mkdir -p "$GAME" || exit 1;
cp -r base/src base/scripts base/decls "$GAME/" || exit 1;
for d in cfg data env fonts gfx glsl lights logos maps mapsrc models modelsrc music overviews particles progs resource sound sprites textures; do mkdir -p "$GAME/$d"; done;
cp base/PROJECT base/PLUGINS base/engine.h base/liblist.gam base/quake.rc base/settings.scr base/default_controls.cfg base/default_video.cfg "$GAME/" || exit 1;
cp base/default_mayhem.cfg "$GAME/default_$LOWER.cfg" || exit 1;
printf %s "$PNAME" > "$GAME/PROJECT";
sed -i "s/\"base\"/\"$GAME\"/" "$GAME/engine.h";
sed -i "s|// Mayhem liblist.gam file|// $PNAME liblist.gam file|; s|game \"Nuclide II: Mayhem\"|game \"$PNAME\"|; s|title \"Mayhem\"|title \"$PNAME\"|; s|gamedir \"base\"|gamedir \"$GAME\"|" "$GAME/liblist.gam";
sed -i "s|default_mayhem.cfg|default_$LOWER.cfg|" "$GAME/quake.rc";
cat > "$GAME/README.md" <<EOF
# $PNAME

Scaffolded from the \`base/\` template game by the Nuclide newproject scaffold (Tools/build.sh).

## Next steps

- Build the game logic: \`make game GAME=$GAME\`
- Build a branded engine: \`bat\\build-debug.bat win64 $GAME\` or \`bat\\build-release.bat win64 $GAME\`
- Rename the remaining branding to taste: \`engine.h\`
  (\`FULLENGINENAME\`, \`GAME_SHORTNAME\`, \`GAME_DEFAULTPORT\`),
  \`scripts/surfaceproperties_mayhem.txt\`, \`default_$LOWER.cfg\`.
- Content directories (\`maps/\`, \`models/\`, \`textures/\`, ...) start
  empty - copy or add your own assets (see \`base/\` for examples).
- Declared plugins live in \`PLUGINS\` (currently: ode).
EOF
cp src/cvar_defaults.cfg "$GAME/default_cvar.cfg" || exit 1;
echo "$LAUNCHER: verifying scaffold builds...";
make -C "$GAME/src" MAKE=make QCC=$QCC_REL || { echo "$LAUNCHER: scaffold created but verification build FAILED - see above"; exit 1; };
echo "$LAUNCHER: project" $GAME 'ready - build it with: make game GAME='$GAME;;
defs) Tools/make_mapdef.sh $GAME;;
docs) command -v doxygen >/dev/null 2>&1 || PATH=$PATH:/c/Program\ Files/doxygen/bin;
make docs MAKE=make;;
clean) make clean-game GAME=$GAME MAKE=make;;
*) echo "$LAUNCHER: unknown target:" $TARGET;
echo 'usage: bat\setup.bat [win64|win32|linux64|linux32] | bat\build-debug.bat [engine|dedicated|all] [win64|win32|linux64|linux32] [debug] [GAME] | bat\build-release.bat [engine|dedicated|all] [win64|win32|linux64|linux32] [release] [GAME] | bat\newproject.bat (no arguments - prompts)';
exit 2;;
esac;
RC=$?;
if [ $RC -eq 0 ];
then echo;
echo "$LAUNCHER: OK -" $TARGET 'for game' $GAME;
else echo;
echo "$LAUNCHER: FAILED -" $TARGET 'for game' $GAME '(exit' $RC ')';
fi;
exit $RC
