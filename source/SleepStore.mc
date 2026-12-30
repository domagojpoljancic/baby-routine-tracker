import Toybox.Application;
import Toybox.Time;

// Keep sleep in a separate key so existing feeding and diaper data is unchanged.
class SleepStore {
    const KEY = "sleep_v1";

    function load() {
        var entries = Application.Storage.getValue(KEY);
        return entries instanceof Array ? entries : [];
    }

    function latest() {
        var entries = load();
        return entries.size() == 0 ? null : entries[entries.size() - 1];
    }

    function isOpen() {
        var entry = latest();
        return entry != null && entry["end"] == null;
    }

    function startAt(ts) {
        if (ts == null || ts <= 0 || ts > Time.now().value()) {
            return false;
        }
        var entries = load();
        if (entries.size() > 0 && ts < entries[entries.size() - 1]["ts"]) {
            return false;
        }
        entries.add({ "t" => 5, "ts" => ts });
        Application.Storage.setValue(KEY, entries);
        return true;
    }

    function endAt(ts) {
        var entries = load();
        if (entries.size() == 0 || ts == null || ts > Time.now().value()) {
            return false;
        }
        var entry = entries[entries.size() - 1];
        if (entry["end"] != null || ts < entry["ts"]) {
            return false;
        }
        entry["end"] = ts;
        Application.Storage.setValue(KEY, entries);
        return true;
    }

    function undoLast() {
        var entries = load();
        if (entries.size() == 0) {
            return false;
        }
        var last = entries[entries.size() - 1];
        if (last["end"] != null) {
            last.remove("end");
        } else {
            entries = entries.slice(0, entries.size() - 1);
        }
        Application.Storage.setValue(KEY, entries);
        return true;
    }
}
