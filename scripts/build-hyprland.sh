#!/usr/bin/env bash
# Build Hyprland (Lua config needs >= 0.55) and its libraries from source, for Ubuntu 26.04
# whose apt package is too old. Idempotent: re-running rebuilds the pinned versions.
#   PREFIX=/usr/local (default)   install prefix; sudo is used when it is not writable
#   SRC=~/.cache/hyprland-build   where the sources are cloned and built
# Build dependencies come from scripts/packages-ubuntu.tsv (apt, "build" rows).
set -euo pipefail

PREFIX="${PREFIX:-/usr/local}"
SRC="${SRC:-$HOME/.cache/hyprland-build}"
JOBS="${JOBS:-$(nproc)}"

# name  tag   (in dependency order; bump tags here to upgrade)
# wayland and wayland-protocols are built with meson from freedesktop: Ubuntu's wayland-protocols 1.47 is
# older than the 1.49 Hyprland needs, and 1.49's XML fails validation in Ubuntu's older wayland-scanner.
PROJECTS=(
  "wayland 1.26.0"
  "wayland-protocols 1.49"
  "hyprwayland-scanner v0.4.6"
  "hyprutils v0.14.5"
  "hyprland-protocols v0.8.0"
  "hyprlang v0.6.8"
  "hyprcursor v0.1.14"
  "hyprgraphics v0.8.0"
  "hyprwire v0.3.1"
  "aquamarine v0.16.0"
  "iniparser v4.3.2"
  "hyprtoolkit v0.8.0"
  "Hyprland v0.57.2"
  "hyprland-guiutils v0.2.2"
)

SUDO=""
mkdir -p "$PREFIX" 2>/dev/null || true
[ -w "$PREFIX" ] || SUDO="sudo"

export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig:$PREFIX/lib/x86_64-linux-gnu/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export PATH="$PREFIX/bin:$PATH"
export CMAKE_PREFIX_PATH="$PREFIX"
export LD_LIBRARY_PATH="$PREFIX/lib:$PREFIX/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

mkdir -p "$SRC"
for entry in "${PROJECTS[@]}"; do
  read -r name tag <<<"$entry"
  echo "=== $name $tag"
  dir="$SRC/$name"
  if [ -d "$dir/.git" ]; then
    git -C "$dir" fetch -q --depth 1 origin "refs/tags/$tag:refs/tags/$tag"
    git -C "$dir" checkout -q -f "$tag"
  else
    rm -rf "$dir"
    if [ "$name" = wayland ] || [ "$name" = wayland-protocols ]; then url="https://gitlab.freedesktop.org/wayland/$name.git"
    elif [ "$name" = iniparser ]; then url="https://github.com/ndevilla/iniparser.git"
    else url="https://github.com/hyprwm/$name.git"; fi
    git clone -q --depth 1 --branch "$tag" "$url" "$dir"
  fi
  if [ "$name" = wayland ] || [ "$name" = wayland-protocols ]; then
    meson setup --reconfigure "$dir/build" "$dir" --prefix "$PREFIX" --libdir lib --buildtype release \
          -Dtests=false $([ "$name" = wayland ] && echo -Ddocumentation=false)
    meson compile -C "$dir/build"
    $SUDO meson install -C "$dir/build"
    continue
  fi
  extra=()
  if [ "$name" = Hyprland ]; then
    extra=(-DBUILD_TESTING=OFF)
    # v0.57.2 calls C++23/26 library functions that GCC 15's libstdc++ lacks (also clang's, which uses it).
    # Each has one call site; replace it with the equivalent (drop these when the toolchain has them).
    sed -i 's|std::ranges::starts_with(str_view, prefixes)|std::ranges::equal(str_view \| std::views::take(std::ranges::size(prefixes)), prefixes)|' \
        "$dir/src/helpers/MiscFunctions.cpp"
    # same for std::string::subview (C++26), used once in a log message
    sed -i 's|request\.subview(i, 2)|std::string_view{request}.substr(i, 2)|' "$dir/src/ipc/s1/S1.cpp"
  fi
  # iniparser (needed by hyprtoolkit; Ubuntu's libiniparser-dev ships no pkg-config file)
  [ "$name" = iniparser ] && extra=(-DBUILD_TESTING=OFF -DBUILD_DOCS=OFF -DBUILD_EXAMPLES=OFF)
  # hyprland-guiutils (hyprland-dialog, -run, -welcome, ...; Hyprland calls these for its popups) installs
  # with its rpath stripped, so bake in the prefix or it cannot find libhyprtoolkit outside ld.so.conf paths
  [ "$name" = hyprland-guiutils ] && extra=(-DCMAKE_INSTALL_RPATH="$PREFIX/lib" -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON)
  cmake -S "$dir" -B "$dir/build" -G Ninja -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$PREFIX" "${extra[@]}"
  cmake --build "$dir/build" -j"$JOBS"
  $SUDO cmake --install "$dir/build"
done

[ "$PREFIX" = /usr/local ] && $SUDO ldconfig
echo "Hyprland installed in $PREFIX: $("$PREFIX/bin/Hyprland" --version | head -1)"
