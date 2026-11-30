# llvm-builds

The LLVM packages `ens` links against, built from source per platform and published as release
assets, so no machine builds LLVM itself and none pays a link-time LTO cost.

## What it builds

Two xmake packages per platform, with the configuration Ens declares, copied from Ens's `xmake.lua`
(`main` @ `95625f24`):

- `llvm` - the toolchain Ens compiles with, at the version `llvm_version` names: `23.1.4`, which the
  Windows images' standard library accepts
- `libllvm` - the libraries Ens merges into `ens-llvm`, at `libllvm_version`, with `lld = true`,
  `clang = false`, `target_x86 = true`, `target_aarch64 = true`, plus the macOS deployment target

The toolchain moves ahead of the libraries, so the two versions are separate inputs: a run can build a
compiler the standard library accepts while the libraries ens links stay where they are.

On Windows both packages are LLVM's own release archives for the target, repacked: LLVM builds those,
and the xmake-repo `llvm` package declines a Windows source build, so there is nothing here to
compile. That is why the Windows version can move without a release carrying it first.

`ens-repository/` is a copy of Ens's `scripts/repository`, which is where `libllvm`'s source build
lives. When Ens changes its LLVM version, its configs, or that build, mirror it here.

## Running it

The build runs in two phases, because a GitHub job is capped at six hours and building the toolchain
from source takes about two and a half. Each phase is a dispatch of `build` with the `packages` input.

1. **toolchain**: tick the Linux platforms (macOS and Windows toolchains are already in
   `llvm-23.1.4-r1`). Tag: `llvm-23.1.4-r1`, the one the `published` scheme of `llvm` names. The
   release is staged as a draft and the run adds to it.
2. Publish that tag. Its URLs are what the `published` scheme of the `llvm` package resolves, so the
   libraries cannot be built until it is public.
3. **libraries**: tick the platforms, set `packages` to `libraries` and the tag to an unused one. The
   job builds `libllvm` against the published toolchain, so it never compiles a toolchain.

Each ticked platform is its own job and they run in parallel; the release job publishes the archives
only when every ticked platform is present.

| input | runner |
|---|---|
| linux_x64 | ubuntu-22.04 |
| linux_arm64 | ubuntu-22.04-arm |
| macos_arm64 | macos-15 |
| windows_x64 | windows-2022 |
| windows_arm64 | windows-11-arm |

Each platform produces `llvm-<llvm_version>-<slug>-llvm.tar.xz` and
`llvm-<libllvm_version>-<slug>-libllvm.tar.xz`, so a release names the version of each package it
holds.

`SHA256SUMS.txt` carries the digests; Ens pins them by hash in its package definitions.

Published releases are immutable, so a build stages its assets as a draft and publishes them in one
go, and only when every selected platform is present. Give each build an unused tag (`llvm-23.1.4-r1`,
then `-r2` for a rebuild); a partial build leaves a draft behind instead of a release that can never
be completed. Several runs can add to one draft, but each writes `SHA256SUMS.txt` from its own assets
alone, so regenerate it over every asset in the draft before publishing.

## Bumping the LLVM version

Windows needs only the new version and hashes, since both packages take LLVM's own archives. Linux and
macOS build the toolchain here when no release carries the version, from the `source` scheme in
`ens-repository/packages/l/llvm`, which is xmake-repo's own definition of that package with the
versions this tree asks for added, so their bump needs the source URL and hash there and nothing
published first. Adding a version means adding it to that scheme for the platforms that take it.

## What the archives have to be

- The contents of the installed package prefix, not a build directory: `include/`, `lib/`,
  `lib/<triple>/`, `lib/clang/<major>/lib/<triple>/`, `bin/`.
- Native objects with `LLVM_ENABLE_LTO=OFF`, so linking them is a plain link.
- For Linux, built on ubuntu-22.04, so the objects stay inside the glibc floor Ens declares in
  `selfhost/bundled/symbols/linux-x64.symbols` (`glibc 2.34`). A newer glibc bakes in `arc4random`
  and the `__isoc23_strto*` family, which that floor does not carry and cannot.

## Notes

- No cache step on purpose: a build is a once-per-release cost, and a cache would only speed reruns.
- `windows-11-arm` and `ubuntu-22.04-arm` runners are free only on public repositories, which is why
  this repository is public.
- Linux needs `binutils-dev`: LLVM's gold plugin target compiles against its `plugin-api.h`.
