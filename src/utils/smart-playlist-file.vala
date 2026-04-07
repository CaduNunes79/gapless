namespace G4 {
    public class SmartPlaylistFile : Object {
        
        public static string get_config_dir () {
            var dir = Environment.get_user_data_dir () + "/g4music/smart_playlists";
            if (!GLib.FileUtils.test (dir, GLib.FileTest.EXISTS)) {
                DirUtils.create_with_parents (dir, 0755);
            }
            return dir;
        }

        public static void load_smart_playlists (MusicLibrary library) {
            var dir_path = get_config_dir ();
            try {
                var dir = Dir.open (dir_path);
                string? name = null;
                while ((name = dir.read_name ()) != null) {
                    string n = (!)name;
                    if (n.has_suffix (".json") || n.has_suffix (".ini")) { // Using .ini conceptually
                        var path = dir_path + "/" + n;
                        var playlist = load_smart_playlist (path);
                        if (playlist != null) {
                            library.add_playlist ((!)playlist);
                        }
                    }
                }
            } catch (Error e) {
                print ("Load smart playlists: %s\n", e.message);
            }
        }

        public static SmartPlaylist? load_smart_playlist (string path) {
            try {
                var keyfile = new KeyFile ();
                keyfile.load_from_file (path, KeyFileFlags.NONE);

                if (!keyfile.has_group ("SmartPlaylist")) return null;

                var title = keyfile.get_string ("SmartPlaylist", "Title");
                var uri = File.new_for_path (path).get_uri ();
                var playlist = new SmartPlaylist (title, uri);

                playlist.match_all = keyfile.get_boolean ("SmartPlaylist", "MatchAll");
                playlist.live_updating = keyfile.get_boolean ("SmartPlaylist", "LiveUpdating");
                if (keyfile.has_key ("SmartPlaylist", "LimitItems")) {
                    playlist.limit_items = keyfile.get_integer ("SmartPlaylist", "LimitItems");
                }

                if (keyfile.has_key ("SmartPlaylist", "Rules")) {
                    var rules_str = keyfile.get_string_list ("SmartPlaylist", "Rules");
                    print ("DEBUG load_smart_playlist: found %d raw rule strings\n", rules_str.length);
                    foreach (var r in rules_str) {
                        print ("DEBUG load_smart_playlist: raw rule string = '%s'\n", r);
                        var rule = SmartPlaylistRule.deserialize (r);
                        if (rule != null) {
                            playlist.rules.add ((!)rule);
                            print ("DEBUG load_smart_playlist: parsed rule field=%s op=%s val=%s\n",
                                ((!)rule).field.to_string (), ((!)rule).op.to_string (), ((!)rule).value);
                        } else {
                            print ("DEBUG load_smart_playlist: rule deserialized to NULL for '%s'\n", r);
                        }
                    }
                }
                print ("DEBUG load_smart_playlist: playlist '%s' has %d rules after load\n",
                    playlist.title, (int) playlist.rules.length);

                return playlist;
            } catch (Error e) {
                print ("Load smart playlist %s: %s\n", path, e.message);
            }
            return null;
        }

        public static bool save_smart_playlist (SmartPlaylist playlist, string? custom_path = null) {
            var path = custom_path;
            if (path == null) {
                if (playlist.list_uri.length > 0 && playlist.list_uri.has_prefix ("file://")) {
                    path = File.new_for_uri (playlist.list_uri).get_path ();
                } else {
                    var filename = playlist.title.replace ("/", "_") + "-" + GLib.Uuid.string_random() + ".ini";
                    path = get_config_dir () + "/" + filename;
                    playlist.set_list_uri (File.new_for_path ((!)path).get_uri ());
                }
            } else if (playlist.list_uri == "") {
                playlist.set_list_uri (File.new_for_path ((!)path).get_uri ());
            }

            try {
                var keyfile = new KeyFile ();
                keyfile.set_string ("SmartPlaylist", "Title", playlist.title);
                keyfile.set_boolean ("SmartPlaylist", "MatchAll", playlist.match_all);
                keyfile.set_boolean ("SmartPlaylist", "LiveUpdating", playlist.live_updating);
                keyfile.set_integer ("SmartPlaylist", "LimitItems", playlist.limit_items);

                string[] rules_str = new string[playlist.rules.length];
                for (int i = 0; i < playlist.rules.length; i++) {
                    rules_str[i] = playlist.rules[i].serialize ();
                }
                keyfile.set_string_list ("SmartPlaylist", "Rules", rules_str);

                string content = keyfile.to_data (null);
                return GLib.FileUtils.set_contents ((!)path, content);
            } catch (Error e) {
                print ("Save smart playlist %s: %s\n", path ?? "", e.message);
            }
            return false;
        }
        
        public static bool delete_smart_playlist (SmartPlaylist playlist) {
            if (playlist.list_uri.length > 0 && playlist.list_uri.has_prefix ("file://")) {
                var path = File.new_for_uri (playlist.list_uri).get_path ();
                if (GLib.FileUtils.test ((!)path, GLib.FileTest.EXISTS)) {
                    return GLib.FileUtils.remove ((!)path) == 0;
                }
            }
            return false;
        }
    }
}
