# Regression testing

## Unit tests

```sh
meson setup build --prefix=/usr --libdir=lib --buildtype=release
meson compile -C build
meson test -C build --print-errorlogs
```

Coverage includes the shipped default, exact-vs-wildcard precedence, hidden
rules, case-insensitive matching, fallback placement, duplicate/invalid
configuration handling, environment overrides, path lookup and reload signal
semantics.

## Headless Xvfb smoke tests

The panel was started with `WINGPANEL_CONFIG` pointing at a temporary layout
inside `xvfb-run` and an isolated `dbus-run-session`. With the packaged
default, `app-launcher` rendered at the left edge, `datetime` in the center,
and the other indicators on the right. The following live edits were verified
without restarting the process:

- moving `datetime` from center to left;
- adding `app-launcher` to `[hidden]` and then removing it again;
- reordering indicators inside the right slot;
- removing the layout file and letting the panel fall back to its default.

This environment has no Gala/session manager, so it is useful for layout and
lifecycle checks, not a full desktop regression.

## Full Pantheon session

A disposable container was created from
`localhost/cachyos-pantheon-rdp:latest` (CachyOS, Gala 8.6.2, 1600x900
headless Wayland + RDP) and the fruitpanel package was installed over
`wingpanel`. The package replaced the official package and retained working
reverse dependencies.

Via an RDP connection from a separate Xvfb display, the full session showed:

- packaged default: `app-launcher` at the left edge, `datetime` at the center,
  right-side indicators at the right;
- writing `/home/pantheon/.config/wingpanel/indicators.conf` with
  `app-launcher;datetime` on the left moved `datetime` left without restarting
  the panel; the panel PID stayed the same;
- adding `app-launcher` to `[hidden]` removed it from the running panel;
- deleting the user config restored the packaged default (the panel band was
  pixel-identical to the initial capture);
- clicking the clock opened its popover and invoking the `panel.cycle` D-Bus
  action completed without crashing the panel.

## Greeter mode

A separate headless Gala instance was started with
`GALA_SESSION_TYPE=greeter` and its own D-Bus session/runtime directory. Gala
launched `io.elementary.wingpanel -g`; the panel log showed it loading
`/usr/share/wingpanel/indicators.conf` and registering the greeter-appropriate
indicators (for example `bluetooth` and `keyboard`, while `datetime` returned
"hidden on this server").

The test container has no LightDM daemon socket. `io.elementary.greeter`
therefore reported that it could not connect to LightDM; the greeter panel
itself started and loaded the configured layout. Full LightDM authentication
was not exercised in this container and remains a deployment-environment check.

## Known non-fruitpanel noise

The container logs contain pre-existing Pantheon environment warnings
(missing theme resources, IBus/portal messages, Gala background rectangle
warnings, and LightDM not running). None prevented the panel from loading the
layout, showing indicators, moving them live, or running the greeter-mode
panel.
