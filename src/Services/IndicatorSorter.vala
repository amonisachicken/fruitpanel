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

/**
 * Indicator sorter class.
 *
 * Ordering comes from the configured IndicatorLayout: first the panel slot,
 * then the rule position, then the lower-case code_name as a deterministic
 * tie-breaker for entries that share a wildcard rule.
 */
public class Wingpanel.Services.IndicatorSorter : Object {
    private IndicatorLayout layout;

    public IndicatorSorter (IndicatorLayout layout) {
        this.layout = layout;
    }

    public int compare_func (Wingpanel.Widgets.IndicatorEntry? a, Wingpanel.Widgets.IndicatorEntry? b) {
        if (a == null) {
            return (b == null) ? 0 : -1;
        }

        if (b == null) {
            return 1;
        }

        var a_placement = layout.resolve (a.base_indicator.code_name);
        var b_placement = layout.resolve (b.base_indicator.code_name);

        int order = ((int) a_placement.slot) - ((int) b_placement.slot);

        if (order == 0) {
            order = a_placement.position - b_placement.position;
        }

        if (order == 0) {
            order = compare_entries_by_name (a, b);
        }

        return order.clamp (-1, 1);
    }

    private static int compare_entries_by_name (Wingpanel.Widgets.IndicatorEntry a, Wingpanel.Widgets.IndicatorEntry b) {
        return strcmp (a.base_indicator.code_name.down (), b.base_indicator.code_name.down ());
    }
}
