namespace G4 {
    public enum SmartPlaylistField {
        ALBUM,
        ARTIST,
        TITLE,
        ALBUM_ARTIST,
        GENRE,
        YEAR,
        LOVED;

        public string to_string () {
            switch (this) {
                case ALBUM: return "Album";
                case ARTIST: return "Artist";
                case TITLE: return "Title";
                case ALBUM_ARTIST: return "Album Artist";
                case GENRE: return "Genre";
                case YEAR: return "Year";
                case LOVED: return "Loved";
                default: return "";
            }
        }
        
        public static SmartPlaylistField from_string (string str) {
            switch (str) {
                case "Album": return ALBUM;
                case "Artist": return ARTIST;
                case "Title": return TITLE;
                case "Album Artist": return ALBUM_ARTIST;
                case "Genre": return GENRE;
                case "Year": return YEAR;
                case "Loved": return LOVED;
                default: return TITLE;
            }
        }
    }

    public enum SmartPlaylistOperator {
        IS,
        CONTAINS,
        STARTS_WITH,
        ENDS_WITH,
        IS_NOT,
        DOES_NOT_CONTAIN,
        GREATER_THAN,
        LESS_THAN;

        public string to_string () {
            switch (this) {
                case IS: return "is";
                case CONTAINS: return "contains";
                case STARTS_WITH: return "starts with";
                case ENDS_WITH: return "ends with";
                case IS_NOT: return "is not";
                case DOES_NOT_CONTAIN: return "does not contain";
                case GREATER_THAN: return "is greater than";
                case LESS_THAN: return "is less than";
                default: return "";
            }
        }

        public static SmartPlaylistOperator from_string (string str) {
            switch (str) {
                case "is": return IS;
                case "contains": return CONTAINS;
                case "starts with": return STARTS_WITH;
                case "ends with": return ENDS_WITH;
                case "is not": return IS_NOT;
                case "does not contain": return DOES_NOT_CONTAIN;
                case "is greater than": return GREATER_THAN;
                case "is less than": return LESS_THAN;
                default: return IS;
            }
        }
    }

    public class SmartPlaylistRule : Object {
        public SmartPlaylistField field;
        public SmartPlaylistOperator op;
        public string value;

        public SmartPlaylistRule (SmartPlaylistField field, SmartPlaylistOperator op, string val) {
            this.field = field;
            this.op = op;
            this.value = val;
        }

        public bool evaluate (Music music) {
            string target = "";
            switch (field) {
                case SmartPlaylistField.ALBUM: target = music.album; break;
                case SmartPlaylistField.ARTIST: target = music.artist_name; break;
                case SmartPlaylistField.TITLE: target = music.title; break;
                case SmartPlaylistField.ALBUM_ARTIST: target = music.album_artist; break;
                case SmartPlaylistField.GENRE: target = music.genre; break;
                case SmartPlaylistField.YEAR: 
                    target = music.get_date_string ();
                    if (target.length >= 4) target = target.substring(0, 4);
                    break;
                case SmartPlaylistField.LOVED:
                    target = music.loved ? "true" : "false";
                    break;
            }

            string target_lower = target.down ();
            string val_lower = value.down ();

            switch (op) {
                case SmartPlaylistOperator.IS: return target_lower == val_lower;
                case SmartPlaylistOperator.CONTAINS: return target_lower.contains (val_lower);
                case SmartPlaylistOperator.STARTS_WITH: return target_lower.has_prefix (val_lower);
                case SmartPlaylistOperator.ENDS_WITH: return target_lower.has_suffix (val_lower);
                case SmartPlaylistOperator.IS_NOT: return target_lower != val_lower;
                case SmartPlaylistOperator.DOES_NOT_CONTAIN: return !target_lower.contains (val_lower);
                case SmartPlaylistOperator.GREATER_THAN: return target_lower > val_lower;
                case SmartPlaylistOperator.LESS_THAN: return target_lower < val_lower;
            }
            return false;
        }

        public string serialize () {
            return @"$(field.to_string())::$(op.to_string())::$value";
        }

        public static SmartPlaylistRule? deserialize (string str) {
            var parts = str.split ("::", 3);
            if (parts.length != 3) return null;
            return new SmartPlaylistRule (
                SmartPlaylistField.from_string (parts[0]),
                SmartPlaylistOperator.from_string (parts[1]),
                parts[2]
            );
        }
    }

    public class SmartPlaylist : Playlist {
        public GenericArray<SmartPlaylistRule> rules = new GenericArray<SmartPlaylistRule> ();
        public bool match_all = true;
        public bool live_updating = true;
        public int limit_items = 0;

        public SmartPlaylist (string name, string uri) {
            base (name, uri);
        }

        public bool evaluate_music (Music music) {
            if (rules.length == 0) return false;

            bool matches = match_all;
            if (!match_all) matches = false;

            for (int i = 0; i < rules.length; i++) {
                var rule = rules[i];
                var hit = rule.evaluate (music);
                if (match_all) {
                    if (!hit) return false;
                } else {
                    if (hit) return true;
                }
            }
            return matches;
        }

        public void copy_from_smart (SmartPlaylist other) {
            base.copy_from (other);
            rules = new GenericArray<SmartPlaylistRule> ();
            for (int i = 0; i < other.rules.length; i++) {
                rules.add (other.rules[i]);
            }
            match_all = other.match_all;
            live_updating = other.live_updating;
            limit_items = other.limit_items;
        }

        public void apply_limit () {
            if (limit_items > 0 && length > limit_items) {
                items.remove_range (limit_items, items.length - limit_items);
                // sync hashtable
                _musics.remove_all ();
                for (int i = 0; i < items.length; i++) {
                    #if VALA_56_10
                    _musics.insert (items[i].uri, items[i]);
                    #else
                    insert_music (items[i]);
                    #endif
                }
            }
        }
    }
}
