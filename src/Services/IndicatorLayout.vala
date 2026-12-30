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
 * Configuration-driven indicator placement, ordering and visibility.
 *
 * The configuration is a key file with [left], [center], [right] and
 * [hidden] sections. Each section has an ordered "order" string list.
 * Resolution order is: exact names (hidden, left, center, right), then
 * wildcard patterns (hidden, left, center, right), then the end of the
 * right slot. Entries sharing a wildcard rule are sorted by code_name.
 */
public class Wingpanel.Services.IndicatorLayout : Object {
    public enum Slot {
        LEFT,
        CENTER,
        RIGHT,
        HIDDEN
    }

    public struct Placement {
        public Slot slot;
        public int position;
    }

    public signal void changed ();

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
    private string signature = "";

    private Gee.ArrayList<FileMonitor> monitors = new Gee.ArrayList<FileMonitor> ();
    private uint reload_source_id = 0;

    public string? source_path { get; private set; }

    public IndicatorLayout () {
    }

    public static IndicatorLayout load () {
        var layout = new IndicatorLayout ();
        layout.read_search_paths ();
        layout.setup_monitors ();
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

        var candidate = new IndicatorLayout ();
        if (!candidate.parse_key_file (key_file)) {
            return false;
        }

        copy_state_from (candidate);
        source_path = null;
        return true;
    }

    /**
     * Re-read the configuration from disk immediately. A changed signal is
     * emitted if the effective rules changed.
     */
    public void reload () {
        if (reload_source_id != 0) {
            GLib.Source.remove (reload_source_id);
            reload_source_id = 0;
        }

        reload_from_disk ();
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

    private void reload_from_disk () {
        var old_signature = signature;

        var candidate = new IndicatorLayout ();
        candidate.read_search_paths ();
        copy_state_from (candidate);
        setup_monitors ();

        if (signature != old_signature) {
            debug ("Indicator layout changed; applying new rules");
            changed ();
        }
    }

    private void read_search_paths () {
        pattern_rules = new Gee.ArrayList<Rule> ();
        exact_rules = new Gee.HashMap<string, Rule> ();
        right_entry_count = 0;
        signature = "";
        source_path = null;

        foreach (var path in get_search_paths ()) {
            if (!GLib.FileUtils.test (path, GLib.FileTest.IS_REGULAR)) {
                continue;
            }

            try {
                var key_file = new GLib.KeyFile ();
                key_file.load_from_file (path, GLib.KeyFileFlags.NONE);

                var candidate = new IndicatorLayout ();
                if (candidate.parse_key_file (key_file)) {
                    candidate.source_path = path;
                    copy_state_from (candidate);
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
        var new_signature = "";

        foreach (var group in key_file.get_groups ()) {
            if (!is_known_section (group)) {
                warning ("Ignoring unknown indicator layout section [%s]", group);
            }
        }

        foreach (var slot in new Slot[] { Slot.HIDDEN, Slot.LEFT, Slot.CENTER, Slot.RIGHT }) {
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

                new_signature += "%s:%d:%s;".printf (section, position, rule.lower_pattern);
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
        signature = new_signature;
        return true;
    }

    private void copy_state_from (IndicatorLayout other) {
        pattern_rules = other.pattern_rules;
        exact_rules = other.exact_rules;
        right_entry_count = other.right_entry_count;
        signature = other.signature;
        source_path = other.source_path;
    }

    private void setup_monitors () {
        foreach (var monitor in monitors) {
            monitor.cancel ();
        }
        monitors.clear ();

        var dirs = new Gee.HashSet<string> ();
        foreach (var path in get_search_paths ()) {
            var existing_dir = find_existing_dir (GLib.Path.get_dirname (path));
            if (existing_dir != null) {
                dirs.add (existing_dir);
            }
        }

        foreach (var dir in dirs) {
            try {
                var monitor = File.new_for_path (dir).monitor_directory (
                    FileMonitorFlags.WATCH_MOVES,
                    null
                );
                monitor.changed.connect (on_monitor_event);
                monitors.add (monitor);
            } catch (Error error) {
                warning ("Unable to monitor indicator layout directory %s: %s", dir, error.message);
            }
        }
    }

    private void on_monitor_event (File file, File? other_file, FileMonitorEvent event_type) {
        var path = file.get_path ();
        var other_path = other_file != null ? other_file.get_path () : null;

        if (!affects_layout (path) && !affects_layout (other_path)) {
            return;
        }

        schedule_reload ();
    }

    private void schedule_reload () {
        if (reload_source_id != 0) {
            GLib.Source.remove (reload_source_id);
        }

        reload_source_id = GLib.Timeout.add (200, () => {
            reload_source_id = 0;
            reload_from_disk ();
            return false;
        });
    }

    private static bool affects_layout (string? path) {
        if (path == null || path == "") {
            return false;
        }

        foreach (var candidate in get_search_paths ()) {
            if (candidate == path || candidate.has_prefix (path + "/")) {
                return true;
            }
        }

        return false;
    }

    private static string? find_existing_dir (string directory) {
        var current = directory;

        while (current != "" && !GLib.FileUtils.test (current, GLib.FileTest.IS_DIR)) {
            var parent = GLib.Path.get_dirname (current);
            if (parent == current) {
                return null;
            }
            current = parent;
        }

        return current != "" ? current : null;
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
        if (path == "") {
            return;
        }

        if (!GLib.Path.is_absolute (path)) {
            path = GLib.Path.build_filename (GLib.Environment.get_current_dir (), path);
        }

        paths.add (path);
    }

    private static bool is_known_section (string group) {
        return group == "hidden" || group == "left" || group == "center" || group == "right";
    }

    private static string section_name (Slot slot) {
        switch (slot) {
            case Slot.HIDDEN:
                return "hidden";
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
