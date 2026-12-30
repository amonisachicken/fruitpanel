/*
 * Copyright (c) 2011-2015 Wingpanel Developers (http://launchpad.net/wingpanel)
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

public class Wingpanel.Widgets.IndicatorBar : Gtk.Box {
    private Gee.List<IndicatorEntry> sorted_items;
    private Services.IndicatorSorter sorter;

    public IndicatorBar (Services.IndicatorLayout layout) {
        sorter = new Services.IndicatorSorter (layout);
    }

    construct {
        sorted_items = new Gee.ArrayList<IndicatorEntry> ();
    }

    public void insert_sorted (IndicatorEntry item) {
        item.indicator_bar = this;

        if (!(item in sorted_items)) {
            sorted_items.add (item);
            sorted_items.sort (sorter.compare_func);
        }

        if (item.base_indicator.visible && !item.suppressed) {
            Gtk.Widget? previous = null;
            foreach (var i in sorted_items) {
                if (i == item) {
                    break;
                }

                if (i.base_indicator.visible && !i.suppressed) {
                    previous = i;
                }
            }

            if (item.get_parent () == this) {
                reorder_child_after (item, previous);
            } else {
                insert_child_after (item, previous);
            }
        }
    }

    public void resort () {
        sorted_items.sort (sorter.compare_func);

        Gtk.Widget? previous = null;
        foreach (var item in sorted_items) {
            if (!item.base_indicator.visible || item.suppressed) {
                if (item.get_parent () == this) {
                    remove (item);
                }

                continue;
            }

            if (item.get_parent () == this) {
                reorder_child_after (item, previous);
            } else {
                insert_child_after (item, previous);
            }

            previous = item;
        }
    }

    public void remove_entry (IndicatorEntry entry) {
        sorted_items.remove (entry);

        if (entry.get_parent () == this) {
            remove (entry);
        }

        entry.indicator_bar = null;
    }

    public void remove_indicator (Indicator indicator) {
        var to_remove = new Gee.ArrayList<IndicatorEntry> ();

        foreach (var entry in sorted_items) {
            if (entry.base_indicator.code_name == indicator.code_name) {
                to_remove.add (entry);
            }
        }

        foreach (var entry in to_remove) {
            remove_entry (entry);
        }
    }
}
