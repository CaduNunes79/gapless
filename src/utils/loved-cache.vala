namespace G4 {

    public class LovedCache {
        private File _file;
        private GenericSet<string> _urilist = new GenericSet<string> (str_hash, str_equal);
        private Event _event = new Event ();

        public LovedCache () {
            var dir = Environment.get_user_data_dir ();
            _file = File.new_build_filename (dir, Config.APP_ID, "loved_tracks.txt");
            load ();
        }

        public void load () {
            _event.reset ();
            try {
                if (_file.query_exists ()) {
                    var dis = new DataInputStream (_file.read ());
                    string? line;
                    lock (_urilist) {
                        _urilist.remove_all ();
                        while ((line = dis.read_line ()) != null) {
                            if (((!)line).length > 0)
                                _urilist.add ((!)line);
                        }
                    }
                }
            } catch (Error e) {
                print ("Load loved tracks error: %s\n", e.message);
            }
            _event.notify ();
        }

        public void save () {
            _event.reset ();
            try {
                var parent = _file.get_parent ();
                var exists = parent?.query_exists () ?? false;
                if (!exists)
                    parent?.make_directory_with_parents ();
                var fos = _file.replace (null, false, FileCreateFlags.NONE);
                var dos = new DataOutputStream (fos);
                lock (_urilist) {
                    var l = _urilist.get_values ();
                    foreach (var uri in l) {
                        try {
                            dos.put_string ((!)uri + "\n");
                        } catch (Error e) {}
                    }
                }
            } catch (Error e) {
                print ("Save loved tracks error: %s\n", e.message);
            }
            _event.notify ();
        }

        public bool is_loved (string uri) {
            lock (_urilist) {
                return _urilist.contains (uri);
            }
        }

        public void set_loved (string uri, bool state) {
            lock (_urilist) {
                if (state) {
                    _urilist.add (uri);
                } else {
                    _urilist.remove (uri);
                }
            }
            run_void_async.begin (save, (obj, res) => run_void_async.end (res));
        }

        public void wait_loading () {
            _event.wait ();
        }
    }
}
