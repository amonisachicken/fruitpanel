/*
 * Copyright 2026 fruitpanel contributors
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public
 * License as published by the Free Software Foundation; either
 * version 2 of the License, or (at your option) any later version.
 */

using Wingpanel.Services;

private int failures = 0;
private int changed_count = 0;

private void check (bool condition, string message) {
    if (!condition) {
        stderr.printf ("FAIL: %s\n", message);
        failures++;
    }
}

private void expect_placement (
    IndicatorLayout layout,
    string code_name,
    IndicatorLayout.Slot expected_slot,
    int expected_position
) {
    var actual = layout.resolve (code_name);

    if (actual.slot != expected_slot || actual.position != expected_position) {
        stderr.printf (
            "FAIL: %s: expected slot %d position %d, got slot %d position %d\n",
            code_name,
            (int) expected_slot,
            expected_position,
            (int) actual.slot,
            actual.position
        );
        failures++;
    }
}

private IndicatorLayout load_config (string data) {
    var layout = new IndicatorLayout ();

    try {
        check (layout.load_from_data (data), "valid configuration should load");
    } catch (Error error) {
        check (false, "valid configuration should parse: %s".printf (error.message));
    }

    return layout;
}

int main (string[] args) {
    if (args.length < 2) {
        stderr.printf ("usage: %s path/to/indicators.conf\n", args[0]);
        return 2;
    }

    string default_data;
    try {
        FileUtils.get_contents (args[1], out default_data);
    } catch (Error error) {
        stderr.printf ("FAIL: cannot read %s: %s\n", args[1], error.message);
        return 2;
    }

    // The shipped default preserves the legacy wingpanel 8.0.4 ordering.
    var default_layout = load_config (default_data);

    expect_placement (default_layout, "app-launcher", IndicatorLayout.Slot.LEFT, 0);
    expect_placement (default_layout, "datetime", IndicatorLayout.Slot.CENTER, 0);
    expect_placement (default_layout, "ayatana-example", IndicatorLayout.Slot.RIGHT, 0);
    expect_placement (default_layout, "unknown-example", IndicatorLayout.Slot.RIGHT, 1);
    expect_placement (default_layout, "salayatana-root", IndicatorLayout.Slot.RIGHT, 1);
    expect_placement (default_layout, "a11y", IndicatorLayout.Slot.RIGHT, 2);
    expect_placement (default_layout, "nightlight", IndicatorLayout.Slot.RIGHT, 3);
    expect_placement (default_layout, "network", IndicatorLayout.Slot.RIGHT, 7);
    expect_placement (default_layout, "quick-settings", IndicatorLayout.Slot.RIGHT, 13);
    expect_placement (default_layout, "session", IndicatorLayout.Slot.RIGHT, 14);

    // Exact names beat wildcards even when the wildcard is listed first.
    var exact_beats_wildcard = load_config (
        "[right]\n" +
        "order=*;a11y\n"
    );
    expect_placement (exact_beats_wildcard, "a11y", IndicatorLayout.Slot.RIGHT, 1);
    expect_placement (exact_beats_wildcard, "other", IndicatorLayout.Slot.RIGHT, 0);

    // Wildcard rules are evaluated in list order.
    var wildcard_order = load_config (
        "[right]\n" +
        "order=ayatana-*;salayatana-*;*;sound\n"
    );
    expect_placement (wildcard_order, "ayatana-one", IndicatorLayout.Slot.RIGHT, 0);
    expect_placement (wildcard_order, "salayatana-one", IndicatorLayout.Slot.RIGHT, 1);
    expect_placement (wildcard_order, "custom", IndicatorLayout.Slot.RIGHT, 2);
    expect_placement (wildcard_order, "sound", IndicatorLayout.Slot.RIGHT, 3);

    // Unmatched indicators fall back to the end of the right slot.
    var fallback = load_config (
        "[right]\n" +
        "order=sound;*\n"
    );
    expect_placement (fallback, "custom", IndicatorLayout.Slot.RIGHT, 1);

    var no_wildcard = load_config (
        "[right]\n" +
        "order=sound\n"
    );
    expect_placement (no_wildcard, "custom", IndicatorLayout.Slot.RIGHT, 1);

    // Names are matched case-insensitively; whitespace around entries is ignored.
    var case_insensitive = load_config (
        "[left]\n" +
        "order= Sound ; Test-App \n" +
        "[right]\n" +
        "order=*\n"
    );
    expect_placement (case_insensitive, "SOUND", IndicatorLayout.Slot.LEFT, 0);
    expect_placement (case_insensitive, "test-app", IndicatorLayout.Slot.LEFT, 1);
    expect_placement (case_insensitive, "something", IndicatorLayout.Slot.RIGHT, 0);

    // Hidden rules take precedence over placement rules, including exact names.
    var hidden = load_config (
        "[hidden]\n" +
        "order=foo;ayatana-*\n" +
        "[left]\n" +
        "order=app-launcher;foo\n" +
        "[right]\n" +
        "order=*\n"
    );
    expect_placement (hidden, "foo", IndicatorLayout.Slot.HIDDEN, 0);
    expect_placement (hidden, "ayatana-one", IndicatorLayout.Slot.HIDDEN, 1);
    expect_placement (hidden, "app-launcher", IndicatorLayout.Slot.LEFT, 0);
    expect_placement (hidden, "unlisted", IndicatorLayout.Slot.RIGHT, 0);

    // Placement exact names still beat hidden wildcards by design.
    var exact_vs_hidden_wildcard = load_config (
        "[hidden]\n" +
        "order=*\n" +
        "[right]\n" +
        "order=sound\n"
    );
    expect_placement (exact_vs_hidden_wildcard, "sound", IndicatorLayout.Slot.RIGHT, 0);
    expect_placement (exact_vs_hidden_wildcard, "other", IndicatorLayout.Slot.HIDDEN, 0);

    // A valid file without any rules is not accepted as the active layout.
    var empty_layout = new IndicatorLayout ();
    var empty_loaded = true;
    try {
        empty_loaded = empty_layout.load_from_data ("[left]\n");
    } catch (Error error) {
        check (false, "empty layout should not throw: %s".printf (error.message));
    }
    check (!empty_loaded, "layout without any rules should not load");

    // Malformed data is reported to the caller so file lookup can continue.
    var malformed_layout = new IndicatorLayout ();
    var threw = false;
    try {
        malformed_layout.load_from_data ("[left\norder=x");
    } catch (Error error) {
        threw = true;
    }
    check (threw, "malformed layout data should throw");

    // Environment override and file lookup.
    string? old_fruitpanel_config = Environment.get_variable ("FRUITPANEL_CONFIG");
    string path = Path.build_filename (
        Environment.get_tmp_dir (),
        "fruitpanel-indicator-layout-test.conf"
    );

    try {
        FileUtils.set_contents (path, "[left]\norder=test-left\n");
        Environment.set_variable ("FRUITPANEL_CONFIG", path, true);

        var file_layout = IndicatorLayout.load ();
        check (file_layout.source_path == path, "environment config path should be used");
        expect_placement (file_layout, "test-left", IndicatorLayout.Slot.LEFT, 0);

        file_layout.changed.connect (() => {
            changed_count++;
        });

        FileUtils.set_contents (path, "[center]\norder=test-center\n");
        file_layout.reload ();
        check (changed_count == 1, "reload should emit changed once for new rules");
        expect_placement (file_layout, "test-left", IndicatorLayout.Slot.RIGHT, 0);
        expect_placement (file_layout, "test-center", IndicatorLayout.Slot.CENTER, 0);

        FileUtils.set_contents (path, "[center]\norder=test-center\n");
        file_layout.reload ();
        check (changed_count == 1, "reload should not emit changed for identical rules");
    } catch (Error error) {
        check (false, "file lookup test failed: %s".printf (error.message));
    }

    if (old_fruitpanel_config != null) {
        Environment.set_variable ("FRUITPANEL_CONFIG", old_fruitpanel_config, true);
    } else {
        Environment.unset_variable ("FRUITPANEL_CONFIG");
    }
    FileUtils.unlink (path);

    if (failures > 0) {
        stderr.printf ("%d test(s) failed\n", failures);
        return 1;
    }

    stdout.printf ("All indicator layout tests passed\n");
    return 0;
}
