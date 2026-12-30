# fruitpanel

`fruitpanel` is a Pantheon-compatible fork of
[elementary/wingpanel](https://github.com/elementary/wingpanel).

Repository: <https://github.com/amonisachicken/fruitpanel>

The goal is to make indicator **placement and ordering configuration-driven**
instead of compiling `code_name`-specific layout rules into the panel binary,
while remaining a drop-in replacement for the distribution's `wingpanel`
runtime and indicator plugins.

## Baseline

This fork starts from the exact packaging baseline used by CachyOS/Arch for
`wingpanel 8.0.4-5.1`:

- upstream tag `8.0.4` (`cb055fd0749034965f05c17d40fff80a9e5b9c25`)
- Arch Linux packaging patches: GTK4 port, Mutter 46/49/50/51 support
- the Arch `wingpanel-mutter51.patch` series

The upstream tag on its own is still GTK3. Do not build this fork from a bare
`8.0.4` checkout without the distribution patch commits.

See [docs/baseline.md](docs/baseline.md) for commit provenance and the ABI
verification results.

## Compatibility contract

To remain a drop-in replacement, fruitpanel keeps the following unchanged:

- application ID, desktop entry, binary name and Gala/session integration
  (`io.elementary.wingpanel`, `org.elementary.wingpanel`, `-g` greeter mode)
- `libwingpanel-9.so.8` ABI and SONAME, public headers and Vala metadata
- indicator plugin directory `/usr/lib/wingpanel-9` and plugin entry point
  `get_indicator`
- Gala plugin `libwingpanel-interface.so` and existing D-Bus interfaces

The planned layout work is confined to the executable's layout/sorting logic;
`libwingpanel-9` and third-party indicator plugins should not need rebuilding.

## Build

Dependencies are the distribution's wingpanel build dependencies (GTK4,
Granite 7, Gala, Mutter 51, libgee, Vala, Meson, Ninja, ...).

```sh
meson setup build --prefix=/usr --libdir=lib --buildtype=release
meson compile -C build
```

The current CachyOS host has been verified to build this tree successfully.

Unit tests for the layout parser and default ordering:

```sh
meson test -C build --print-errorlogs
```

## Configuration

Indicator placement is configured through a key file; see
[docs/configuration.md](docs/configuration.md) for the format, search order
and matching rules. The packaged default is installed at
`/usr/share/wingpanel/indicators.conf`.

## Package

A local-development PKGBUILD lives in `packaging/`:

```sh
cd packaging
makepkg -f
```

It builds package `fruitpanel`, installs the `wingpanel` files at the same
paths (plus the default indicator layout config), and declares
`provides=('wingpanel' 'libwingpanel-9.so')`, `conflicts=('wingpanel')`,
`replaces=('wingpanel')`.

The PKGBUILD currently reads source from this local git checkout
(`file://${startdir}/..#branch=main`). For a published package, replace that
source entry with the published repository URL or a release tarball.

## Status

- [x] Phase 0: fork baseline, reproducible build, local PKGBUILD, ABI check
- [x] Phase 1: configuration parsing, default layout file, initial placement,
      layout-driven cycle/transition
- [x] Phase 2: hot reload, optional hide/show, layout-change migration
- [x] Phase 3: Pantheon/greeter regression, packaging strategy, release
      (see [RELEASE.md](RELEASE.md) and [docs/testing.md](docs/testing.md))

## Upstream tracking

The git remote `upstream` points at `https://github.com/elementary/wingpanel.git`.
The fork's `main` is based on upstream `8.0.4` plus the Arch packaging patch
set, not on upstream's newer 9.0.0 line. Upstream 9.0.0 has incompatible plugin
ABI and has been deliberately excluded from this baseline.
