# fruitpanel 8.0.4-9

This is the Phase 3 release of fruitpanel, a Pantheon-compatible fork of
wingpanel 8.0.4 with a configuration-driven indicator layout.

## Highlights

- Indicator placement, ordering and visibility come from a key file; the
  panel binary no longer contains `code_name`-specific layout rules.
- Default configuration reproduces the legacy wingpanel 8.0.4 order:
  `app-launcher` on the left, `datetime` in the center, the known indicator
  sequence on the right.
- User configuration changes are watched and applied live (about 200 ms
  debounce), including moving entries between regions, reordering within a
  region, hiding and showing indicators.
- `[hidden]` rules let indicators be hidden without removing `.so` files or
  unloading plugins.
- The `libwingpanel-9.so.8` plugin ABI, SONAME, desktop entry, application ID,
  Gala integration and `-g` greeter mode are unchanged.
- Indicator removal while iterating the bar list was fixed.

## Configuration

See [docs/configuration.md](docs/configuration.md). The packaged default is
installed at `/usr/share/wingpanel/indicators.conf`; user override path is
`~/.config/wingpanel/indicators.conf`.

## Package

`packaging/PKGBUILD` builds package `fruitpanel`. It installs the wingpanel
paths plus the default layout config and declares:

- `provides=('wingpanel' 'libwingpanel-9.so')`
- `conflicts=('wingpanel')`
- `replaces=('wingpanel')`

The source entry is pinned to the `fruitpanel-8.0.4-9` git tag. Build with:

```sh
cd packaging
makepkg -f
```

The package replaces the distribution `wingpanel` package. Test installation
in a disposable container before using it in a working session.

## Verification

- `meson test -C build --print-errorlogs`: passing.
- Full Pantheon session in a disposable CachyOS container: default layout,
  live relocation, live hide/show, restoring by config deletion, panel popover
  click and cycle action checked.
- Greeter-mode panel launched by a separate headless Gala greeter instance and
  loaded the configured layout. LightDM login/authentication itself was not
  available in the test container.
- Built `libwingpanel-9.so.8` SONAME and exported symbol set match the
  distribution package.

Details and caveats are in [docs/testing.md](docs/testing.md).

## Known limitations

- `[hidden]` hides the panel entry; it does not unload the indicator plugin or
  stop its background work.
- A malformed or empty layout file is skipped and the next candidate file is
  used; if no candidate is usable, indicators fall back to the right side.
- The package still uses the distribution `wingpanel` binary/plugin paths and
  therefore conflicts with the official package. CachyOS/Arch updates can
  overwrite it unless the fork package is pinned or published from a local
  repository.
- The repository is published at
  <https://github.com/amonisachicken/fruitpanel>. The PKGBUILD source entry
  still points at the local clone (`packaging/../`); for AUR or other public
  builds, switch it to the published repository URL or a release tarball.
