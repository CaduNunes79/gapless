namespace G4 {

    public class SmartPlaylistDialog : Dialog {
        private Application _app;
        private SourceFunc? _callback = null;
        private SmartPlaylist? _playlist = null;
        
        private Gtk.Entry title_entry;
        private Gtk.DropDown match_combo;
        private Gtk.Box rules_container;
        private Gtk.CheckButton limit_check;
        private Gtk.SpinButton limit_spin;
        private Gtk.CheckButton live_check;

        private GenericArray<RuleRow> _row_widgets = new GenericArray<RuleRow> ();

        private class RuleRow : Gtk.Box {
            public Gtk.DropDown field_drop;
            public Gtk.DropDown op_drop;
            public Gtk.Entry val_entry;
            public Gtk.Button add_btn;
            public Gtk.Button rem_btn;
            private Gtk.StringList field_model;
            private Gtk.StringList op_model;

            public RuleRow () {
                Object (orientation: Gtk.Orientation.HORIZONTAL, spacing: 6);
                
                field_model = new Gtk.StringList (
                    new string[] { "Album", "Artist", "Title", "Album Artist", "Genre", "Year", "Loved" }
                );
                field_drop = new Gtk.DropDown (field_model, null);
                
                op_model = new Gtk.StringList (
                    new string[] { "is", "contains", "starts with", "ends with", "is not", "does not contain", "is greater than", "is less than" }
                );
                op_drop = new Gtk.DropDown (op_model, null);

                val_entry = new Gtk.Entry ();
                val_entry.hexpand = true;

                add_btn = new Gtk.Button.from_icon_name ("list-add-symbolic");
                rem_btn = new Gtk.Button.from_icon_name ("list-remove-symbolic");

                append (field_drop);
                append (op_drop);
                append (val_entry);
                append (rem_btn);
                append (add_btn);
            }

            public SmartPlaylistRule get_rule () {
                var field = SmartPlaylistField.from_string (get_dropdown_string (field_drop, field_model));
                var op = SmartPlaylistOperator.from_string (get_dropdown_string (op_drop, op_model));
                var val = val_entry.text;
                return new SmartPlaylistRule (field, op, val);
            }

            public void set_rule (SmartPlaylistRule rule) {
                print ("DEBUG set_rule: field='%s' op='%s' val='%s'\n",
                    rule.field.to_string (), rule.op.to_string (), rule.value);
                set_dropdown_string (field_drop, field_model, rule.field.to_string ());
                set_dropdown_string (op_drop, op_model, rule.op.to_string ());
                val_entry.text = rule.value;
                print ("DEBUG set_rule: after set, field_drop.selected=%u op_drop.selected=%u\n",
                    field_drop.selected, op_drop.selected);
            }

            private string get_dropdown_string (Gtk.DropDown drop, Gtk.StringList model) {
                if (drop.selected < model.get_n_items ())
                    return model.get_string (drop.selected) ?? "";
                return "";
            }

            private void set_dropdown_string (Gtk.DropDown drop, Gtk.StringList model, string text) {
                print ("DEBUG set_dropdown_string: looking for '%s' in model with %u items\n",
                    text, model.get_n_items ());
                for (uint i = 0; i < model.get_n_items (); i++) {
                    var item_text = model.get_string (i) ?? "";
                    print ("DEBUG set_dropdown_string: model[%u]='%s' vs '%s' match=%s\n",
                        i, item_text, text, (item_text == text).to_string ());
                    if (item_text == text) {
                        drop.selected = i;
                        print ("DEBUG set_dropdown_string: SET selected=%u\n", i);
                        break;
                    }
                }
            }
        }

        private SmartPlaylist? _editing_playlist = null;

        public SmartPlaylistDialog (Application app, SmartPlaylist? edit_playlist = null) {
            _app = app;
            _editing_playlist = edit_playlist;

            var content = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            this.child = content;

            var header = new Gtk.HeaderBar ();
            header.title_widget = new Gtk.Label (_("Smart Playlist"));
            header.add_css_class ("flat");
            content.append (header);

            var cancel_btn = new Gtk.Button.with_label (_("Cancel"));
            cancel_btn.clicked.connect (() => close_with_result (null));
            header.pack_start (cancel_btn);

            var save_btn = new Gtk.Button.with_label (_("OK"));
            save_btn.add_css_class ("suggested-action");
            save_btn.clicked.connect (on_save_clicked);
            header.pack_end (save_btn);

            var main_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
            main_box.margin_start = main_box.margin_end = main_box.margin_top = main_box.margin_bottom = 12;
            content.append (main_box);

            title_entry = new Gtk.Entry ();
            title_entry.placeholder_text = _("Playlist Name");
            title_entry.text = edit_playlist?.title ?? _("Untitled Playlist");
            main_box.append (title_entry);

            var match_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            match_box.append (new Gtk.Label (_("Match music for ")));
            
            var match_model = new Gtk.StringList (new string[] { _("all"), _("any") });
            match_combo = new Gtk.DropDown (match_model, null);
            match_box.append (match_combo);
            match_box.append (new Gtk.Label (_(" of the following rules:")));
            main_box.append (match_box);

            var scroll = new Gtk.ScrolledWindow ();
            scroll.vexpand = true;
            scroll.min_content_height = 150;
            scroll.has_frame = true;

            rules_container = new Gtk.Box (Gtk.Orientation.VERTICAL, 6);
            rules_container.margin_start = rules_container.margin_end = rules_container.margin_top = rules_container.margin_bottom = 6;
            scroll.child = rules_container;
            main_box.append (scroll);

            var limit_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            limit_check = new Gtk.CheckButton.with_label (_("Limit to "));
            limit_box.append (limit_check);
            
            limit_spin = new Gtk.SpinButton.with_range (0, 99999, 1);
            limit_spin.sensitive = false;
            limit_check.toggled.connect (() => limit_spin.sensitive = limit_check.active);
            limit_box.append (limit_spin);
            limit_box.append (new Gtk.Label (_(" items")));
            main_box.append (limit_box);

            live_check = new Gtk.CheckButton.with_label (_("Live updating"));
            main_box.append (live_check);

            if (_editing_playlist != null) {
                var edit = (!) _editing_playlist;
                match_combo.selected = edit.match_all ? 0 : 1;
                live_check.active = edit.live_updating;
                if (edit.limit_items > 0) {
                    limit_check.active = true;
                    limit_spin.value = edit.limit_items;
                }
                foreach (var rule in edit.rules) {
                    add_rule_row (rule);
                }
            }
            
            if (_row_widgets.length == 0) {
                add_rule_row (null);
            }
        }

        private int find_row_index (RuleRow row) {
            for (int i = 0; i < _row_widgets.length; i++) {
                if (_row_widgets[i] == row) return i;
            }
            return -1;
        }

        private void add_rule_row (SmartPlaylistRule? rule) {
            var row = new RuleRow ();
            if (rule != null) {
                row.set_rule ((!)rule);
            }
            weak RuleRow weak_row = row;
            row.add_btn.clicked.connect (() => {
                var idx = find_row_index (weak_row);
                add_rule_row_at (null, idx != -1 ? idx + 1 : -1);
            });
            row.rem_btn.clicked.connect (() => {
                if (_row_widgets.length > 1) {
                    rules_container.remove (weak_row);
                    _row_widgets.remove (weak_row);
                }
            });
            rules_container.append (row);
            _row_widgets.add (row);
        }

        private void add_rule_row_at (SmartPlaylistRule? rule, int index) {
            var row = new RuleRow ();
            if (rule != null) row.set_rule ((!)rule);
            
            weak RuleRow weak_row = row;
            row.add_btn.clicked.connect (() => {
                var idx = find_row_index (weak_row);
                add_rule_row_at (null, idx != -1 ? idx + 1 : -1);
            });
            row.rem_btn.clicked.connect (() => {
                if (_row_widgets.length > 1) {
                    rules_container.remove (weak_row);
                    _row_widgets.remove (weak_row);
                }
            });

            if (index == -1 || index >= _row_widgets.length) {
                rules_container.append (row);
                _row_widgets.add (row);
            } else {
                var sibling = _row_widgets[index];
                rules_container.insert_child_after (row, sibling); // Wait, GTK4 Box has insert_child_after
                // Let's just simply append arrays and rebuild container to be safe
                rules_container.remove (row);
                _row_widgets.insert (index, row);
                refresh_rules_container ();
            }
        }

        private void refresh_rules_container () {
            var child = rules_container.get_first_child ();
            while (child != null) {
                var next = ((!)child).get_next_sibling ();
                rules_container.remove ((!)child);
                child = next;
            }
            for (int i = 0; i < _row_widgets.length; i++) {
                rules_container.append (_row_widgets[i]);
            }
        }

        private void on_save_clicked () {
            var title = title_entry.text;
            if (title == "") title = _("Untitled Playlist");

            var playlist = new SmartPlaylist (title, "");
            playlist.match_all = match_combo.selected == 0;
            playlist.live_updating = live_check.active;
            playlist.limit_items = limit_check.active ? (int) limit_spin.value : 0;

            if (_editing_playlist != null) {
                var edit = (!) _editing_playlist;
                playlist.set_list_uri (edit.list_uri);
            }

            for (int i = 0; i < _row_widgets.length; i++) {
                playlist.rules.add (_row_widgets[i].get_rule ());
            }
            close_with_result (playlist);
        }

        public async SmartPlaylist? choose (Gtk.Window? parent = null) {
            _callback = choose.callback;
            present (parent);
            yield;
            return _playlist;
        }

        public override void closed () {
            var callback = _callback;
            _callback = null;
            if (callback != null)
                Idle.add ((!)callback);
        }

        private void close_with_result (SmartPlaylist? playlist) {
            _playlist = playlist;
            close ();
        }
    }
}
