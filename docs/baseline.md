# Baseline provenance and verification

This document records the Phase 0 baseline. Phase 1 adds
`/usr/share/wingpanel/indicators.conf` and bumps the package release; see
[configuration.md](configuration.md).

## Source basis

- Upstream tag: `8.0.4`
- Upstream commit: `cb055fd0749034965f05c17d40fff80a9e5b9c25`
- Distribution: CachyOS `wingpanel 8.0.4-5.1`, built from Arch Linux
  `wingpanel 8.0.4-5` packaging.

Arch Linux packaging reference:
<https://gitlab.archlinux.org/archlinux/packaging/packages/wingpanel>

The Arch package applies these upstream commits on top of the `8.0.4` tag:

| Upstream commit | Subject |
| --- | --- |
| `cd4852e3a28fa5b14dc2ea88810a4754d7e1d226` | Add Mutter 49 support (#658) |
| `1958f5d586bc947212c8822e47f22492d41e56d3` | Port to GTK4 (#579) |
| `8bc5eeb8f97c436494f744211046992d83a5e0b4` | Update vapi for Mutter50 (#679) |
| `8926c60ac819b12b45cca52ee59b63f7158ee403` | Require Mutter 46 (#739) |

Then it applies `wingpanel-mutter51.patch` (the four commits ending in
`0a7cdd3` in this fork).

## Verified environment

- Host: CachyOS (x86_64_v3), Pantheon session
- GTK 4.24.2, Granite 7.8.1, Gala 8.6.2, libmutter 51.2, Vala 0.56.19,
  Meson 1.12.1

## Build and ABI check

The fork's baseline built successfully:

```sh
meson setup build --prefix=/usr --libdir=lib --buildtype=release
meson compile -C build
```

Compared against the installed CachyOS package:

- built library SONAME: `libwingpanel-9.so.8` (same as installed)
- exported symbols of `libwingpanel-9.so.8.0.4`: identical to installed
  (24 symbols)
- exported symbols of `build/src/io.elementary.wingpanel`: identical to
  `/usr/bin/io.elementary.wingpanel`
- installed indicator plugins, for example `libdatetime.so`, link against
  `libwingpanel-9.so.8`; keeping that ABI and SONAME preserves plugin
  compatibility

The build artifacts themselves are intentionally not committed.

## Package verification

`makepkg -f` in `packaging/` produces `fruitpanel 8.0.4-6` (without installing
it). Its file set matches the installed `wingpanel` package exactly: 636
entries after removing package metadata files. The generated `.PKGINFO`
contains:

- `provides = wingpanel`
- `provides = libwingpanel-9.so=8-64`
- `conflict = wingpanel`
- `replaces = wingpanel`

This was verified on 2026-12-30 on the CachyOS host.

A disposable container created from `localhost/cachyos-pantheon-rdp:latest`
(wingpanel 8.0.4-5) was also used to test installation with
`yes | pacman -U fruitpanel-8.0.4-6-x86_64.pkg.tar.zst`. The transaction
removed `wingpanel`, installed `fruitpanel`, and left reverse dependencies
satisfied (`pacman -T wingpanel` and
`pacman -T "libwingpanel-9.so=8-64"` both returned success). This test did not
start a desktop session. A Phase 1 Xvfb smoke test later confirmed that the
config-driven placement works at runtime; full Pantheon session testing is
deferred to Phase 3. Installation into a real session should still be done in
a disposable environment because the package replaces the official
`wingpanel`.

## Inherited issues to keep in mind

- Upstream `src/Widgets/IndicatorBar.vala` removes entries from a
  `Gee.ArrayList` while iterating in `remove_indicator()`. The local
  `wingpanel-indicator-salayatana` project documents this as a crash trigger
  on wingpanel 8.0.4. This was fixed in Phase 1 by collecting removals before
  mutating the list.
- Upstream `IndicatorManager` documents a FIXME: reloading an indicator module
  in place does not update the already-registered indicator. Not part of the
  layout phase, but relevant if hot-reloading plugins is considered later.
