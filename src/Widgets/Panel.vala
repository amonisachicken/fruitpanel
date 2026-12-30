/*
 * Copyright 2011-2020 elementary, Inc. (https://elementary.io)
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public
 * License as published by the Free Software Foundation; either
 * version 2 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 * General Public License for more details.
 *
 * You should have received a copy of the GNU General Public
 * License along with this program; if not, write to the
 * Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
 * Boston, MA 02110-1301 USA.
 */

public class Wingpanel.Widgets.Panel : Granite.Bin {
    private static Settings panel_settings = new Settings ("io.elementary.desktop.wingpanel");

    public Services.PopoverManager popover_manager { get; construct; }

    private Services.IndicatorLayout layout;
    private IndicatorBar right_menubar;
    private IndicatorBar left_menubar;
    private IndicatorBar center_menubar;

    private Gtk.CenterBox box;
    private Gtk.CssProvider? style_provider = null;

    private Gtk.GestureClick gesture_controller;
    private Gtk.EventControllerScroll scroll_controller;
    private double current_scroll_delta = 0;

    public Panel (Services.PopoverManager popover_manager) {
        Object (popover_manager : popover_manager);
    }

    class construct {
        set_css_name ("panel");
    }

    construct {
        height_request = 30;
        hexpand = true;
        vexpand = true;
        valign = START;

        layout = Services.IndicatorLayout.load ();

        left_menubar = new IndicatorBar (layout) {
            halign = START
        };

        center_menubar = new IndicatorBar (layout);

        right_menubar = new IndicatorBar (layout) {
            halign = END
        };

        box = new Gtk.CenterBox ();
        box.set_start_widget (left_menubar);
        box.set_center_widget (center_menubar);
        box.set_end_widget (right_menubar);

        child = box;

        unowned IndicatorManager indicator_manager = IndicatorManager.get_default ();
        indicator_manager.indicator_added.connect (add_indicator);
        indicator_manager.indicator_removed.connect (remove_indicator);

        indicator_manager.get_indicators ().@foreach ((indicator) => {
            add_indicator (indicator);

            return true;
        });

        Services.BackgroundManager.get_default ().background_state_changed.connect (update_background);

        gesture_controller = new Gtk.GestureClick ();
        add_controller (gesture_controller);
        gesture_controller.pressed.connect ((n_press, x, y) => {
            begin_drag (x, y);
            gesture_controller.set_state (CLAIMED);
            gesture_controller.reset ();
        });

        scroll_controller = new Gtk.EventControllerScroll (BOTH_AXES);
        add_controller (scroll_controller);
        scroll_controller.scroll_end.connect (() => current_scroll_delta = 0);
        scroll_controller.scroll.connect ((dx, dy) => {
            if (!panel_settings.get_boolean ("scroll-to-switch-workspaces")) {
                return Gdk.EVENT_PROPAGATE;
            }

            if (current_scroll_delta == 0) {
                Services.WMDBus.switch_workspace.begin (dx < 0 || dy < 0);
            }

            current_scroll_delta += dx + dy;

            if (current_scroll_delta.abs () > 1) { // Balance between reactive and ignoring misinput
                current_scroll_delta = 0;
            }
        });
    }

    private void begin_drag (double x, double y) {
        popover_manager.close ();

        var background_manager = Services.BackgroundManager.get_default ();
        background_manager.begin_grab_focused_window ((int) x, (int) y);
    }

    public void cycle (bool forward) {
        var current = popover_manager.current_indicator;
        if (current == null) {
            return;
        }

        var entries = get_visible_entries ();
        if (entries.size == 0) {
            return;
        }

        var current_index = -1;
        for (var i = 0; i < entries.size; i++) {
            if (entries[i] == current) {
                current_index = i;
                break;
            }
        }

        if (current_index == -1) {
            return;
        }

        var next_index = forward ?
            (current_index + 1) % entries.size :
            (current_index - 1 + entries.size) % entries.size;

        popover_manager.current_indicator = entries[next_index];
    }

    private Gee.ArrayList<IndicatorEntry> get_visible_entries () {
        var entries = new Gee.ArrayList<IndicatorEntry> ();

        append_bar_entries (left_menubar, entries);
        append_bar_entries (center_menubar, entries);
        append_bar_entries (right_menubar, entries);

        return entries;
    }

    private static void append_bar_entries (Gtk.Widget bar, Gee.ArrayList<IndicatorEntry> entries) {
        Gtk.Widget? child = bar.get_first_child ();

        while (child != null) {
            if (child is IndicatorEntry) {
                entries.add ((IndicatorEntry) child);
            }

            child = child.get_next_sibling ();
        }
    }

    private void add_indicator (Indicator indicator) {
        var indicator_entry = new IndicatorEntry (indicator, popover_manager);
        var placement = layout.resolve (indicator.code_name);
        IndicatorBar bar;

        if (placement.slot == Services.IndicatorLayout.Slot.LEFT) {
            indicator_entry.set_transition_type (Gtk.RevealerTransitionType.SLIDE_RIGHT);
            bar = left_menubar;
        } else if (placement.slot == Services.IndicatorLayout.Slot.CENTER) {
            indicator_entry.set_transition_type (Gtk.RevealerTransitionType.SLIDE_DOWN);
            bar = center_menubar;
        } else {
            indicator_entry.set_transition_type (Gtk.RevealerTransitionType.SLIDE_LEFT);
            bar = right_menubar;
        }

        bar.insert_sorted (indicator_entry);
    }

    private void remove_indicator (Indicator indicator) {
        left_menubar.remove_indicator (indicator);
        center_menubar.remove_indicator (indicator);
        right_menubar.remove_indicator (indicator);
    }

    private void update_background (Services.BackgroundState state, uint animation_duration) {
        if (style_provider == null) {
            style_provider = new Gtk.CssProvider ();
            Gtk.StyleContext.add_provider_for_display (
                Gdk.Display.get_default (),
                style_provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            );
        }

        string css = """
            panel {
                transition: all %ums cubic-bezier(0.4, 0, 0.2, 1);
            }
        """.printf (animation_duration);

        style_provider.load_from_string (css);

        switch (state) {
            case Services.BackgroundState.DARK :
                css_classes = {"color-light"};
                break;
            case Services.BackgroundState.LIGHT:
                css_classes = {"color-dark"};
                break;
            case Services.BackgroundState.MAXIMIZED:
                css_classes = {"maximized"};
                break;
            case Services.BackgroundState.TRANSLUCENT_DARK:
                css_classes = {
                    "color-light",
                    "translucent"
                };
                break;
            case Services.BackgroundState.TRANSLUCENT_LIGHT:
                css_classes = {
                    "color-dark",
                    "translucent"
                };
                break;
        }
    }
}
