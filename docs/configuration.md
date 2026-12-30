# Indicator layout configuration

fruitpanel reads its indicator placement from a key file. The packaged
default is `/usr/share/wingpanel/indicators.conf`; it reproduces the legacy
wingpanel 8.0.4 order without any `code_name` checks in the panel code.
Editing the file is picked up by a running panel; no restart is required.

## File format

```ini
# ~/.config/wingpanel/indicators.conf

[left]
order=app-launcher

[center]
order=datetime

[right]
order=ayatana-*;*;a11y;nightlight;privacy;keyboard;sound;network;bluetooth;printer;sync;power;messages;quick-settings;session

# Optional: suppress indicators without restarting or removing their plugins.
[hidden]
# order=network;bluetooth
```

- Sections are `left`, `center`, `right` and `hidden`; the first three map to
  panel regions.
- `order` is a semicolon-separated list. Order inside the list is the
  left-to-right order inside that region.
- Resolution order:
  1. exact names: `hidden` first, then `left`, `center`, `right`;
  2. wildcard patterns: `hidden` first, then `left`, `center`, `right`;
  3. unmatched indicators fall back to the end of `right`, sorted by
     `code_name`.
- Wildcards use `*` and `?`. Patterns are evaluated in the order listed.
- Entries sharing one wildcard rule (for example `*`) are sorted by
  `code_name`, case-insensitively.
- Hidden rules only hide the panel entry. The indicator plugin is still
  loaded and may keep running in the background; its own `visible` property
  still applies when it is shown again. Hidden indicators are unregistered
  from the popover manager and an open popover is closed.
- Names are matched case-insensitively. Whitespace around entries is ignored.
- If an exact name appears more than once, the first occurrence wins and a
  warning is logged. Unknown sections are ignored with a warning.
- A file with no rules at all is not used; the next candidate is tried.
- Because exact names are resolved before patterns, a placement exact name
  can still override a `[hidden]` wildcard. To hide that specific indicator,
  list its exact name in `[hidden]`; hidden exact entries do override
  placement exact entries.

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
by `code_name` (safe fallback; the packaged default avoids this). If a
higher-priority file is missing or unusable, the next candidate is used.

## Live configuration changes

A running panel watches the directories containing the candidate
configuration files, falling back to the nearest existing ancestor when a
directory does not exist yet. Changes are debounced for about 200 ms, then
the layout is re-read and existing indicator entries are moved, re-sorted,
hidden or shown in place. An open popover is closed while the layout changes.

If a layout file is edited into an unusable state, the warning is logged and
the next candidate file is used.

The environment variables are evaluated when the panel starts; changing
`WINGPANEL_CONFIG` or `FRUITPANEL_CONFIG` for an already-running panel has no
effect until the panel restarts.

## Tests

The layout parser, hidden rules and reload semantics have a standalone unit
test:

```sh
meson setup build --prefix=/usr --libdir=lib --buildtype=release
meson compile -C build
meson test -C build --print-errorlogs
```

To test a candidate file without installing it, run the panel with
`WINGPANEL_CONFIG=/path/to/indicators.conf` (or `FRUITPANEL_CONFIG`).

Headless Xvfb smoke tests verified:

- the packaged default places `app-launcher` on the left, `datetime` in the
  center, and the remaining indicators on the right;
- a live edit moving `datetime` to the left updates the running panel;
- adding `app-launcher` to `[hidden]` removes it from the running panel;
- with no layout file at all, all indicators fall back to the right side.
