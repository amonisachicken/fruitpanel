/*
 * Copyright 2026 fruitpanel contributors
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

/**
 * Configuration-driven indicator placement and ordering.
 *
 * The configuration is a key file with [left], [center] and [right]
 * sections. Each section has an ordered "order" string list. Exact names
 * take precedence over wildcard patterns; patterns are matched in section
 * order (left, center, right) and then in list order. Indicators that match
 * neither an exact name nor a pattern fall back to the end of the right
 * slot, sorted by code_name.
 */
public class Wingpanel.Services.IndicatorLayout : Object {
    public enum Slot {
        LEFT,
        CENTER,
        RIGHT
    }

    public struct Placement {
        public Slot slot;
        public int position;
    }

    private class Rule : Object {
        public string lower_pattern;
        public Slot slot;
        public int position;
        public bool is_pattern;

        public Rule (string pattern, Slot slot, int position) {
            this.lower_pattern = pattern.down ();
            this.slot = slot;
            this.position = position;
            this.is_pattern = pattern.contains ("*") || pattern.contains ("?");
        }
    }

    private Gee.ArrayList<Rule> pattern_rules = new Gee.ArrayList<Rule> ();
    private Gee.HashMap<string, Rule> exact_rules = new Gee.HashMap<string, Rule> ();
    private int right_entry_count = 0;

    public string? source_path { get; private set; }

    public IndicatorLayout () {
    }

    public static IndicatorLayout load () {
        var layout = new IndicatorLayout ();
        layout.load_search_paths ();
        return layout;
    }

    /**
     * Parse layout data directly. This is useful for tests and for callers
     * that want to validate a configuration before replacing the active one.
     *
     * @return false if the key file is syntactically valid but defines no
     *         indicators. Errors from the key parser are thrown.
     */
    public bool load_from_data (string data) throws GLib.KeyFileError {
        var key_file = new GLib.KeyFile ();
        key_file.load_from_data (data, data.length, GLib.KeyFileFlags.NONE);
        return parse_key_file (key_file);
    }

    public Placement resolve (string code_name) {
        var lower = code_name.down ();

        var exact = exact_rules.get (lower);
        if (exact != null) {
            return Placement () {
                slot = exact.slot,
                position = exact.position
            };
        }

        foreach (var rule in pattern_rules) {
            if (GLib.PatternSpec.match_simple (rule.lower_pattern, lower)) {
                return Placement () {
                    slot = rule.slot,
                    position = rule.position
                };
            }
        }

        return Placement () {
            slot = Slot.RIGHT,
            position = right_entry_count
        };
    }

    private void load_search_paths () {
        foreach (var path in get_search_paths ()) {
            if (!GLib.FileUtils.test (path, GLib.FileTest.IS_REGULAR)) {
                continue;
            }

            try {
                var key_file = new GLib.KeyFile ();
                key_file.load_from_file (path, GLib.KeyFileFlags.NONE);

                if (parse_key_file (key_file)) {
                    source_path = path;
                    debug ("Loaded indicator layout from %s", path);
                    return;
                }

                warning ("Indicator layout file %s does not define any indicators", path);
            } catch (Error error) {
                warning ("Unable to load indicator layout file %s: %s", path, error.message);
            }
        }

        debug ("No usable indicator layout file found; all indicators will be placed on the right");
    }

    private bool parse_key_file (GLib.KeyFile key_file) throws GLib.KeyFileError {
        var new_pattern_rules = new Gee.ArrayList<Rule> ();
        var new_exact_rules = new Gee.HashMap<string, Rule> ();
        var new_right_entry_count = 0;
        var found_any = false;

        foreach (var group in key_file.get_groups ()) {
            if (!is_known_section (group)) {
                warning ("Ignoring unknown indicator layout section [%s]", group);
            }
        }

        foreach (var slot in new Slot[] { Slot.LEFT, Slot.CENTER, Slot.RIGHT }) {
            var section = section_name (slot);
            if (!key_file.has_group (section)) {
                continue;
            }

            if (!key_file.has_key (section, "order")) {
                warning ("Indicator layout section [%s] has no \"order\" key", section);
                continue;
            }

            var entries = key_file.get_string_list (section, "order");
            var position = 0;

            foreach (var raw in entries) {
                var name = raw.strip ();
                if (name == "") {
                    continue;
                }

                var rule = new Rule (name, slot, position);

                if (rule.is_pattern) {
                    new_pattern_rules.add (rule);
                } else {
                    var key = rule.lower_pattern;
                    if (new_exact_rules.has_key (key)) {
                        warning ("Indicator \"%s\" appears more than once in the layout; ignoring a later occurrence", name);
                    } else {
                        new_exact_rules.set (key, rule);
                    }
                }

                position++;
                found_any = true;
            }

            if (slot == Slot.RIGHT) {
                new_right_entry_count = position;
            }
        }

        if (!found_any) {
            return false;
        }

        pattern_rules = new_pattern_rules;
        exact_rules = new_exact_rules;
        right_entry_count = new_right_entry_count;
        return true;
    }

    private static Gee.List<string> get_search_paths () {
        var paths = new Gee.ArrayList<string> ();

        add_env_path (paths, "FRUITPANEL_CONFIG");
        add_env_path (paths, "WINGPANEL_CONFIG");

        paths.add (GLib.Path.build_filename (
            GLib.Environment.get_user_config_dir (),
            "wingpanel",
            "indicators.conf"
        ));
        paths.add ("/etc/xdg/wingpanel/indicators.conf");
        paths.add ("/usr/share/wingpanel/indicators.conf");

        return paths;
    }

    private static void add_env_path (Gee.List<string> paths, string variable) {
        var path = GLib.Environment.get_variable (variable);
        if (path == null) {
            return;
        }

        path = path.strip ();
        if (path != "") {
            paths.add (path);
        }
    }

    private static bool is_known_section (string group) {
        return group == "left" || group == "center" || group == "right";
    }

    private static string section_name (Slot slot) {
        switch (slot) {
            case Slot.LEFT:
                return "left";
            case Slot.CENTER:
                return "center";
            case Slot.RIGHT:
                return "right";
            default:
                assert_not_reached ();
        }
    }
}
