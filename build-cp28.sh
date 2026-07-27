#!/bin/bash
# Reproducible source/build recipe for ignitex-wine11-msync-11.0-cp28.
set -euo pipefail

if [ "$(uname -m)" != "x86_64" ]; then
    echo "error: run this recipe through Rosetta: arch -x86_64 /bin/bash $0" >&2
    exit 1
fi

ROOT="$(cd "$(dirname "$0")" && pwd)"
WORK_ROOT="${WORK_ROOT:-/private/tmp/ignitex-cp28-public-build}"
DEPS_PREFIX="${DEPS_PREFIX:-/private/tmp/ignitex-wine11-deps-x86_64}"
INSTALL_PREFIX="${INSTALL_PREFIX:-/private/tmp/ignitex-wine11-msync-11.0-cp28-stage}"
DOWNLOADS="$WORK_ROOT/downloads"
SOURCES="$WORK_ROOT/sources"
BUILDS="$WORK_ROOT/builds"
JOBS="${JOBS:-14}"

CX_SOURCE_URL="https://media.codeweavers.com/pub/crossover/source/crossover-sources-26.2.0.tar.gz"
CX_SOURCE_SHA256="3846ae094dd49c073467bb2b5e6e17d5bacaebcfab4b6dd2af3f132c64cad6cf"
WINEHQ_SOURCE_URL="https://dl.winehq.org/wine/source/11.0/wine-11.0.tar.xz"
WINEHQ_SOURCE_SHA256="c07a6857933c1fc60dff5448d79f39c92481c1e9db5aa628db9d0358446e0701"
FREETYPE_URL="https://download.savannah.gnu.org/releases/freetype/freetype-2.13.3.tar.xz"
FREETYPE_SHA256="0550350666d427c74daeb85d5ac7bb353acba5f76956395995311a9c6f063289"
NETTLE_URL="https://ftp.gnu.org/gnu/nettle/nettle-3.10.tar.gz"
NETTLE_SHA256="b4c518adb174e484cb4acea54118f02380c7133771e7e9beb98a0787194ee47c"
GNUTLS_URL="https://www.gnupg.org/ftp/gcrypt/gnutls/v3.8/gnutls-3.8.3.tar.xz"
GNUTLS_SHA256="f74fc5954b27d4ec6dfbb11dea987888b5b124289a3703afcada0ee520f4173e"
PATCH="$ROOT/patches/0001-ignitex-user-d3dmetal-per-process-route.patch"
PATCH_SHA256="3784dc927b4246263303221ff6fdea0fadd128ef9268b2992a0a36dbe07bc254"

require_command() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "error: required command is missing: $1" >&2
        exit 1
    }
}

sha256() {
    shasum -a 256 "$1" | awk '{print $1}'
}

fetch() {
    local url="$1"
    local expected="$2"
    local output="$3"
    if [ ! -f "$output" ]; then
        curl -L --fail --retry 3 -o "$output" "$url"
    fi
    local actual
    actual="$(sha256 "$output")"
    if [ "$actual" != "$expected" ]; then
        echo "error: source hash mismatch: $output" >&2
        echo "expected: $expected" >&2
        echo "actual:   $actual" >&2
        exit 1
    fi
}

for command in curl shasum tar patch make clang clang++ install_name_tool rsync; do
    require_command "$command"
done

if [ "$(sha256 "$PATCH")" != "$PATCH_SHA256" ]; then
    echo "error: IgniteX patch hash mismatch" >&2
    exit 1
fi

mkdir -p "$DOWNLOADS" "$SOURCES" "$BUILDS" "$DEPS_PREFIX" "$INSTALL_PREFIX"

fetch "$CX_SOURCE_URL" "$CX_SOURCE_SHA256" "$DOWNLOADS/crossover-sources-26.2.0.tar.gz"
fetch "$WINEHQ_SOURCE_URL" "$WINEHQ_SOURCE_SHA256" "$DOWNLOADS/wine-11.0.tar.xz"
fetch "$FREETYPE_URL" "$FREETYPE_SHA256" "$DOWNLOADS/freetype-2.13.3.tar.xz"
fetch "$NETTLE_URL" "$NETTLE_SHA256" "$DOWNLOADS/nettle-3.10.tar.gz"
fetch "$GNUTLS_URL" "$GNUTLS_SHA256" "$DOWNLOADS/gnutls-3.8.3.tar.xz"

if [ ! -d "$SOURCES/downstream/sources/wine" ]; then
    mkdir -p "$SOURCES/downstream"
    tar -xzf "$DOWNLOADS/crossover-sources-26.2.0.tar.gz" -C "$SOURCES/downstream"
fi

WINE_SOURCE="$SOURCES/downstream/sources/wine"
GMP_SOURCE="$SOURCES/downstream/sources/gnutls/gmp"
test "$(sed -n 's/^Wine version //p' "$WINE_SOURCE/VERSION")" = "11.0"

if [ ! -f "$WINE_SOURCE/.ignitex-cp28-patch-applied" ]; then
    patch -d "$WINE_SOURCE" -p1 < "$PATCH"
    touch "$WINE_SOURCE/.ignitex-cp28-patch-applied"
fi

COMMON_ENV=(
    "CC=clang -arch x86_64"
    "CXX=clang++ -arch x86_64"
    "CPPFLAGS=-I$DEPS_PREFIX/include"
    "LDFLAGS=-L$DEPS_PREFIX/lib -Wl,-rpath,$DEPS_PREFIX/lib"
    "PKG_CONFIG=/opt/homebrew/bin/pkg-config"
    "PKG_CONFIG_LIBDIR=$DEPS_PREFIX/lib/pkgconfig"
    "PKG_CONFIG_PATH=$DEPS_PREFIX/lib/pkgconfig"
)

build_gmp() {
    local build="$BUILDS/gmp"
    if [ ! -f "$DEPS_PREFIX/lib/libgmp.dylib" ]; then
        mkdir -p "$build"
        (
            cd "$build"
            env "${COMMON_ENV[@]}" "$GMP_SOURCE/configure" \
                --prefix="$DEPS_PREFIX" \
                --build=x86_64-apple-darwin \
                --host=x86_64-apple-darwin \
                --enable-shared \
                --disable-static \
                --disable-assembly
            make -j"$JOBS"
            make install
        )
    fi
}

build_freetype() {
    local source="$SOURCES/freetype-2.13.3"
    local build="$BUILDS/freetype"
    if [ ! -d "$source" ]; then
        tar -xJf "$DOWNLOADS/freetype-2.13.3.tar.xz" -C "$SOURCES"
    fi
    if [ ! -f "$DEPS_PREFIX/lib/libfreetype.dylib" ]; then
        mkdir -p "$build"
        (
            cd "$build"
            env "${COMMON_ENV[@]}" "$source/configure" \
                --prefix="$DEPS_PREFIX" \
                --build=x86_64-apple-darwin \
                --host=x86_64-apple-darwin \
                --enable-shared \
                --disable-static \
                --without-bzip2 \
                --without-png \
                --without-harfbuzz \
                --without-brotli
            make -j"$JOBS"
            make install
        )
    fi
}

build_nettle() {
    local source="$SOURCES/nettle-3.10"
    local build="$BUILDS/nettle"
    if [ ! -d "$source" ]; then
        tar -xzf "$DOWNLOADS/nettle-3.10.tar.gz" -C "$SOURCES"
    fi
    if [ ! -f "$DEPS_PREFIX/lib/libnettle.dylib" ]; then
        mkdir -p "$build"
        (
            cd "$build"
            env "${COMMON_ENV[@]}" "$source/configure" \
                --prefix="$DEPS_PREFIX" \
                --build=x86_64-apple-darwin \
                --host=x86_64-apple-darwin \
                --enable-shared \
                --disable-static \
                --disable-openssl \
                --disable-documentation \
                --disable-assembler
            make -j"$JOBS"
            make install
        )
    fi
}

build_gnutls() {
    local source="$SOURCES/gnutls-3.8.3"
    local build="$BUILDS/gnutls"
    if [ ! -d "$source" ]; then
        tar -xJf "$DOWNLOADS/gnutls-3.8.3.tar.xz" -C "$SOURCES"
    fi
    if [ ! -f "$DEPS_PREFIX/lib/libgnutls.dylib" ]; then
        mkdir -p "$build"
        (
            cd "$build"
            env "${COMMON_ENV[@]}" "$source/configure" \
                --prefix="$DEPS_PREFIX" \
                --build=x86_64-apple-darwin \
                --host=x86_64-apple-darwin \
                --enable-shared \
                --disable-static \
                --disable-doc \
                --disable-tools \
                --disable-cxx \
                --disable-tests \
                --disable-nls \
                --without-p11-kit \
                --without-tpm \
                --without-zlib \
                --without-brotli \
                --without-zstd \
                --with-included-libtasn1 \
                --with-included-unistring
            make -j"$JOBS"
            make install
        )
    fi
}

build_wine() {
    local build="$BUILDS/wine"
    mkdir -p "$build"
    (
        cd "$build"
        env \
            "PATH=/opt/homebrew/opt/bison/bin:/opt/homebrew/opt/mingw-w64/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
            "PKG_CONFIG=/opt/homebrew/bin/pkg-config" \
            "PKG_CONFIG_LIBDIR=$DEPS_PREFIX/lib/pkgconfig" \
            "PKG_CONFIG_PATH=$DEPS_PREFIX/lib/pkgconfig" \
            "DYLD_LIBRARY_PATH=$DEPS_PREFIX/lib" \
            "CC=clang -arch x86_64" \
            "CXX=clang++ -arch x86_64" \
            "CPPFLAGS=-I$DEPS_PREFIX/include" \
            "LDFLAGS=-L$DEPS_PREFIX/lib -Wl,-rpath,$DEPS_PREFIX/lib" \
            "$WINE_SOURCE/configure" \
                --prefix="$INSTALL_PREFIX" \
                --build=x86_64-apple-darwin \
                --enable-archs=i386,x86_64 \
                --disable-tests \
                --disable-winebth_sys \
                --without-alsa \
                --without-capi \
                --with-coreaudio \
                --without-cups \
                --without-dbus \
                --without-ffmpeg \
                --without-gettext \
                --without-gettextpo \
                --without-gphoto \
                --without-gssapi \
                --without-gstreamer \
                --without-inotify \
                --without-krb5 \
                --without-netapi \
                --with-opencl \
                --without-oss \
                --without-pcap \
                --without-pcsclite \
                --with-pthread \
                --without-pulse \
                --without-sane \
                --without-sdl \
                --without-udev \
                --without-usb \
                --without-v4l2 \
                --without-vulkan \
                --without-wayland \
                --without-x
        make -j"$JOBS"
        make install
    )

    rsync -a "$DEPS_PREFIX/lib/"*.dylib "$INSTALL_PREFIX/lib/"
    while IFS= read -r dylib; do
        install_name_tool -id "@rpath/$(basename "$dylib")" "$dylib"
        while IFS= read -r dependency; do
            case "$dependency" in
                "$DEPS_PREFIX"/lib/*.dylib)
                    install_name_tool -change "$dependency" \
                        "@loader_path/$(basename "$dependency")" "$dylib"
                    ;;
            esac
        done < <(otool -L "$dylib" | sed -n '2,$s/^[[:space:]]*\([^[:space:]]*\).*/\1/p')
        chmod 0755 "$dylib"
    done < <(find "$INSTALL_PREFIX/lib" -maxdepth 1 -type f -name '*.dylib' -print)
}

build_gmp
build_freetype
build_nettle
build_gnutls
build_wine

"$INSTALL_PREFIX/bin/wine" --version
echo "Runtime installed at: $INSTALL_PREFIX"
