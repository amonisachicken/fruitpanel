# Packaging

`PKGBUILD` builds package `fruitpanel` from the local checkout at
`packaging/../` (branch `main`). It deliberately installs the `wingpanel`
files at the same paths (plus the default indicator layout config) and keeps
the same library ABI.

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

## Development source

The `source` line points at the local git repository by default:

```bash
source=("fruitpanel::git+file://${startdir}/..#branch=main")
```

makepkg clones the committed `main` branch, so **commit source changes before
building a package**. For a published package or AUR upload, change this to the
published repository URL or a tagged release tarball.

## Installation caution

Installing this package replaces the distribution `wingpanel` package because
both own the same binary, libraries, schema and Gala plugin paths. Do not test
on a working session unless you are prepared to restore the official package.
Use a disposable Pantheon session/container for installation tests.

## Updating the Arch baseline

When CachyOS/Arch updates wingpanel, compare the newer Arch PKGBUILD's
`prepare()` step with [docs/baseline.md](../docs/baseline.md), then rebase the
fork's `main` onto the new baseline before applying fruitpanel changes.
