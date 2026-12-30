# Packaging

`PKGBUILD` builds package `fruitpanel` from the local checkout at
`packaging/../`, pinned to the release tag matching `pkgver-pkgrel`. It
deliberately installs the `wingpanel` files at the same paths (plus the
default indicator layout config) and keeps the same library ABI.

## Build the package

```sh
cd packaging
makepkg -f
```

Requirements: a working Arch/CachyOS `base-devel` setup plus the dependencies
listed in the PKGBUILD.

The package is named `fruitpanel` but declares:

- `provides=('wingpanel' 'libwingpanel-9.so' ...)`
- `conflicts=('wingpanel')`
- `replaces=('wingpanel')`

This lets Pantheon packages that depend on `wingpanel` keep working after the
replacement. Arch makepkg should expand the shared-library provide to the
versioned soname form (`libwingpanel-9.so=8-64`).

## Source and release workflow

The `source` line is pinned to the release tag:

```bash
source=("fruitpanel::git+file://${startdir}/..#tag=fruitpanel-${pkgver}-${pkgrel}")
```

To build a release package:

1. update `pkgrel` if needed;
2. commit the tree and create the matching tag
   `fruitpanel-${pkgver}-${pkgrel}`;
3. run `makepkg -f`.

For local development before tagging, temporarily use `#branch=main` in the
source entry or create a temporary tag.

For a published package or AUR upload, change the source URL to the published
repository URL or a release tarball, then generate `.SRCINFO` with
`makepkg --printsrcinfo > .SRCINFO`.

## Installation caution

Installing this package replaces the distribution `wingpanel` package because
both own the same binary, libraries, schema and Gala plugin paths. Do not test
on a working session unless you are prepared to restore the official package.
Use a disposable Pantheon session/container for installation tests.

## Updating the Arch baseline

When CachyOS/Arch updates wingpanel, compare the newer Arch PKGBUILD's
`prepare()` step with [docs/baseline.md](../docs/baseline.md), then rebase the
fork's `main` onto the new baseline before applying fruitpanel changes.
