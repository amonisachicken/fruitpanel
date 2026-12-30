# Indicator layout configuration

fruitpanel reads its indicator placement from a key file. The packaged
default is `/usr/share/wingpanel/indicators.conf`; it reproduces the legacy
wingpanel 8.0.4 order without any `code_name` checks in the panel code.

## File format

```ini
# ~/.config/wingpanel/indicators.conf

[left]
order=app-launcher

[center]
order=datetime

[right]
order=ayatana-*;*;a11y;nightlight;privacy;keyboard;sound;network;bluetooth;printer;sync;power;messages;quick-settings;session
```

- Sections are `left`, `center` and `right`; each maps to one panel region.
- `order` is a semicolon-separated list. Order inside the list is the
  left-to-right order inside that region.
- Exact names take precedence over wildcard rules. Wildcards use `*` and `?`
  and are evaluated in section order (`left`, `center`, `right`), then in list
  order.
- Entries sharing one wildcard rule (for example `*`) are sorted by
  `code_name`, case-insensitively.
- Indicators that match neither an exact name nor a wildcard are appended to
  the end of `right`.
- Names are matched case-insensitively. Whitespace around entries is ignored.
- If an exact name appears more than once, the first occurrence wins and a
  warning is logged. Unknown sections are ignored with a warning.
- A file with no rules at all is not used; the next candidate is tried.

The shipped default uses `*` as the "other third-party indicators" rule. In
that default, exact native names written after `*` still take their own
positions because exact matches beat wildcards.

## Search order

The first usable file wins:

1. `$FRUITPANEL_CONFIG`
2. `$WINGPANEL_CONFIG`
3. `$XDG_CONFIG_HOME/wingpanel/indicators.conf` (normally
   `~/.config/wingpanel/indicators.conf`)
4. `/etc/xdg/wingpanel/indicators.conf`
5. `/usr/share/wingpanel/indicators.conf`

If no usable file is found, all indicators are placed in `right` and sorted
by `code_name` (safe fallback; the packaged default avoids this).

## Current behavior

Phase 1 loads the layout once when the panel starts. Restart the panel or the
session after editing the file. File watching and live re-sorting are planned
for Phase 2.

Hide/show rules are not part of the Phase 1 format yet; the existing plugin
`visible` behavior is unchanged.

## Tests

The layout parser and default ordering have a standalone unit test:

```sh
meson setup build --prefix=/usr --libdir=lib --buildtype=release
meson compile -C build
meson test -C build --print-errorlogs
```

To test a candidate file without installing it, run the panel with
`WINGPANEL_CONFIG=/path/to/indicators.conf` (or `FRUITPANEL_CONFIG`).

A headless Xvfb smoke test verified the packaged default: `app-launcher`
rendered at the left edge, `datetime` at the center, and the remaining
indicators grouped on the right. With no layout file at all, all indicators
fell back to the right side as documented.
