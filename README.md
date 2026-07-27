# IgniteX Wine runtime source and build recipe

This repository publishes the complete build recipe and the IgniteX-specific
Wine patch used by the `ignitex-wine11-msync-11.0-cp28` runtime distributed
with IgniteX Beta 2.0.

It does not contain Apple Game Porting Toolkit, D3DMetal, game files, Steam,
or proprietary IgniteX application source code.

## Exact source lineage

- Wine version: `11.0`
- Upstream WineHQ commit:
  `db11d0fe6a169c457e23d007e20404643d067aa8`
- Official WineHQ source:
  `https://dl.winehq.org/wine/source/11.0/wine-11.0.tar.xz`
- Official WineHQ source SHA-256:
  `c07a6857933c1fc60dff5448d79f39c92481c1e9db5aa628db9d0358446e0701`
- Complete downstream LGPL source package used for the build:
  `https://media.codeweavers.com/pub/crossover/source/crossover-sources-26.2.0.tar.gz`
- Downstream source package SHA-256:
  `3846ae094dd49c073467bb2b5e6e17d5bacaebcfab4b6dd2af3f132c64cad6cf`
- IgniteX patch:
  `patches/0001-ignitex-user-d3dmetal-per-process-route.patch`
- IgniteX patch SHA-256:
  `3784dc927b4246263303221ff6fdea0fadd128ef9268b2992a0a36dbe07bc254`

The complete downstream source package is an LGPL source release containing
Wine 11.0 at the WineHQ commit above plus its published macOS changes. The
IgniteX patch is applied on top by `build-cp28.sh`.

## Build environment used for the shipped runtime

- macOS 26.5.1 (`25F80`)
- Xcode 16.4 (`16F6`)
- macOS SDK 15.5
- Apple clang 17.0.0 (`clang-1700.0.13.5`)
- Apple Silicon host, x86_64 build executed through Rosetta 2
- Homebrew `bison`, `mingw-w64`, and `pkg-config`

## Rebuild

Install Xcode 16.4, Rosetta 2, and the required Homebrew tools, then run:

```bash
arch -x86_64 /bin/bash ./build-cp28.sh
```

The script downloads and verifies every external source, applies the public
patch, builds the exact x86_64 dependency set, and installs Wine into the
configured output directory. It never downloads or packages GPTK/D3DMetal.

The default work paths intentionally match the original audited build. They
can be changed with `WORK_ROOT`, `DEPS_PREFIX`, and `INSTALL_PREFIX`.

## License

Wine is licensed under LGPL-2.1-or-later. The source package contains the
corresponding license texts. Other built dependencies retain their respective
upstream licenses. See `THIRD-PARTY-NOTICES.md`.

