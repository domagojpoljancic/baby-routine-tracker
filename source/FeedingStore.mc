import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;

// Hot + cold storage. Legacy feedings_v1 is read-only for archive migration retries.
const HOT_LOG_KEY = "hot_log_v2";
const HOT_MAX_ENTRIES = 120;
const HOT_MAX_DAYS = 14;
const STORAGE_SCHEMA_KEY = "storage_schema_v2";
const STORAGE_SCHEMA_VERSION = 2;
const ARCHIVE_MIGRATION_STATUS_KEY = "archive_migration_status_v1";
const ARCHIVE_MIGRATION_STATUS_NONE = 0;
const ARCHIVE_MIGRATION_STATUS_IN_PROGRESS = 1;
const ARCHIVE_MIGRATION_STATUS_COMPLETE = 2;
const ARCHIVE_MIGRATION_STATUS_INCOMPLETE = 3;
const NEXT_ENTRY_ID_KEY = "next_entry_id_v1";

class FeedingStore {

    var LEGACY_STORAGE_KEY = "feedings_v1";
    var GLANCE_RECENT_KEY = "glance_recent_v1";
    var RECENT_FEEDINGS_KEY = "recent_feedings_v1";
    var RECENT_DIAPERS_KEY = "recent_diapers_v1";
    var RECENT_CACHE_VERSION_KEY = "recent_cache_version_v1";
    var RECENT_CACHE_VERSION = 2;

    hidden static var _memList = null;
    hidden static var _memReady = false;
    hidden static var _initChecked = false;

    var _archive;

    function initialize() {
        _archive = new FeedingArchiveStore();
    }

    function _safeGetValue(key) {
        try {
            return Application.Storage.getValue(key);
        } catch (ex instanceof Lang.StorageFullException) {
            return null;
        } catch (ex instanceof Lang.UnexpectedTypeException) {
            return null;
        } catch (ex) {
            return null;
        }
    }

    function _safeSetValue(key, value) {
        try {
            Application.Storage.setValue(key, value);
            return true;
        } catch (ex instanceof Lang.StorageFullException) {
            return false;
        } catch (ex instanceof Lang.UnexpectedTypeException) {
            return false;
        } catch (ex) {
            return false;
        }
    }

    function _schemaVersion() {
        var schema = _safeGetValue(STORAGE_SCHEMA_KEY);
        if (schema == null || !(schema has :toNumber)) {
            return null;
        }

        return schema.toNumber();
    }

    function _hotMigrationComplete() {
        return _schemaVersion() == STORAGE_SCHEMA_VERSION;
    }

    function _archiveMigrationStatus() {
        var status = _safeGetValue(ARCHIVE_MIGRATION_STATUS_KEY);
        if (status == null || !(status has :toNumber)) {
            return ARCHIVE_MIGRATION_STATUS_NONE;
        }

        return status.toNumber();
    }

    function _setArchiveMigrationStatus(status) {
        _safeSetValue(ARCHIVE_MIGRATION_STATUS_KEY, status);
    }

    function _ensureHotMigrated() {
        if (_initChecked && _hotMigrationComplete()) {
            return;
        }

        if (!_hotMigrationComplete()) {
            _runHotMigration();
        }

        _initChecked = _hotMigrationComplete();
    }

    // Cold archive migration — only from explicit user paths (e.g. Older History).
    function tryRunArchiveMigration() {
        _ensureHotMigrated();
        if (_archiveMigrationStatus() == ARCHIVE_MIGRATION_STATUS_COMPLETE) {
            return;
        }

        _runArchiveMigration();
    }

    function _runHotMigration() {
        var legacy = _readLegacyNormalized();
        var withIds = _assignMissingIds(legacy, null);
        if (withIds == null) {
            return;
        }
        var hot = _buildHotFromList(withIds);

        if (!_saveHotLog(hot)) {
            return;
        }

        _memList = hot;
        _memReady = true;
        _storeRecentCaches(hot);
        _safeSetValue(STORAGE_SCHEMA_KEY, STORAGE_SCHEMA_VERSION);
    }

    function _runArchiveMigration() {
        _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_IN_PROGRESS);

        var hot = _readHotFromStorage();
        hot = _assignMissingIds(hot, null);
        if (hot == null) {
            _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_INCOMPLETE);
            return;
        }
        if (!_saveHotLog(hot)) {
            _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_INCOMPLETE);
            return;
        }

        _memList = hot;
        _memReady = true;

        var legacy = _assignMissingIds(_readLegacyNormalized(), hot);
        if (legacy == null) {
            _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_INCOMPLETE);
            return;
        }
        var source = _sortEntriesByTs(_mergeUniqueById(legacy, hot));
        var archiveOk = _archive.migrateFromEntries(source);

        if (archiveOk) {
            _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_COMPLETE);
        } else {
            _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_INCOMPLETE);
        }
    }

    function _mergeUniqueById(primary, secondary) {
        var merged = [];
        var seenIds = [];

        var i;
        if (primary != null && primary instanceof Array) {
            var p = primary as Array;
            for (i = 0; i < p.size(); i += 1) {
                var e = p[i];
                var id = _safeEntryId(e);
                if (id == null || _idInArray(seenIds, id)) {
                    continue;
                }
                seenIds.add(id);
                merged.add(e);
            }
        }

        if (secondary != null && secondary instanceof Array) {
            var s = secondary as Array;
            for (i = 0; i < s.size(); i += 1) {
                var e2 = s[i];
                var id2 = _safeEntryId(e2);
                if (id2 == null || _idInArray(seenIds, id2)) {
                    continue;
                }
                seenIds.add(id2);
                merged.add(e2);
            }
        }

        return merged;
    }

    function _sortEntriesByTs(entries) {
        if (entries == null || !(entries instanceof Array)) {
            return [];
        }

        var arr = [];
        var src = entries as Array;
        var i;
        for (i = 0; i < src.size(); i += 1) {
            arr.add(src[i]);
        }

        var n = arr.size();
        var a;
        var b;
        for (a = 0; a < n; a += 1) {
            for (b = a + 1; b < n; b += 1) {
                var tsA = _safeEntryTimestamp(arr[a]);
                var tsB = _safeEntryTimestamp(arr[b]);
                if (tsA == null || tsB == null) {
                    continue;
                }
                if (tsB < tsA) {
                    var tmp = arr[a];
                    arr[a] = arr[b];
                    arr[b] = tmp;
                }
            }
        }

        return arr;
    }

    function _idInArray(ids, entryId) {
        if (entryId == null || !(entryId has :toNumber)) {
            return false;
        }

        var id = entryId.toNumber();
        var i;
        for (i = 0; i < ids.size(); i += 1) {
            var existing = ids[i];
            if (existing != null && existing has :toNumber && existing.toNumber() == id) {
                return true;
            }
        }

        return false;
    }

    function _readNextEntryIdCounter() {
        var raw = _safeGetValue(NEXT_ENTRY_ID_KEY);
        if (raw == null || !(raw has :toNumber)) {
            return 1;
        }

        var n = raw.toNumber();
        if (n <= 0) {
            return 1;
        }

        return n;
    }

    function _saveNextEntryIdCounter(nextId) {
        return _safeSetValue(NEXT_ENTRY_ID_KEY, nextId);
    }

    function _allocateEntryId() {
        var nextId = _readNextEntryIdCounter();
        if (!_saveNextEntryIdCounter(nextId + 1)) {
            return null;
        }

        return nextId;
    }

    function _assignMissingIds(list, hotReference) {
        if (list == null || !(list instanceof Array)) {
            return [];
        }

        var nextId = _readNextEntryIdCounter();
        var maxId = nextId - 1;
        var out = [];
        var arr = list as Array;
        var hotIdLookup = _buildHotIdLookup(hotReference);
        var i;
        var changed = false;

        for (i = 0; i < arr.size(); i += 1) {
            var e = arr[i];
            if (e == null || !(e instanceof Dictionary)) {
                continue;
            }

            var d = e as Dictionary;
            var existingId = _safeEntryId(d);
            var tExisting = _safeEntryTypeCode(d);
            var tsExisting = _safeEntryTimestamp(d);
            if (existingId != null && tExisting != null && tsExisting != null) {
                if (existingId > maxId) {
                    maxId = existingId;
                }
                out.add({
                    "id" => existingId,
                    "t" => tExisting,
                    "ts" => tsExisting
                });
                continue;
            }

            var t = tExisting;
            var ts = tsExisting;
            if (t == null || ts == null) {
                continue;
            }

            var reusedId = _consumeHotIdFromLookup(hotIdLookup, ts, t);
            if (reusedId != null) {
                if (reusedId > maxId) {
                    maxId = reusedId;
                }
                out.add({
                    "id" => reusedId,
                    "t" => t,
                    "ts" => ts
                });
                continue;
            }

            out.add({
                "id" => nextId,
                "t" => t,
                "ts" => ts
            });
            if (nextId > maxId) {
                maxId = nextId;
            }
            nextId += 1;
            changed = true;
        }

        if (changed || maxId >= _readNextEntryIdCounter()) {
            if (!_saveNextEntryIdCounter(maxId + 1)) {
                if (changed) {
                    return null;
                }
            }
        }

        return out;
    }

    function _hotIdLookupKey(ts, typeCode) {
        return ts.toString() + ":" + typeCode.toString();
    }

    function _buildHotIdLookup(hotReference) {
        var lookup = {};
        if (hotReference == null || !(hotReference instanceof Array)) {
            return lookup;
        }

        var arr = hotReference as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var e = arr[i];
            var ts = _safeEntryTimestamp(e);
            var t = _safeEntryTypeCode(e);
            var id = _safeEntryId(e);
            if (ts == null || t == null || id == null) {
                continue;
            }

            var key = _hotIdLookupKey(ts, t);
            var queue = lookup.get(key);
            if (queue == null || !(queue instanceof Array)) {
                queue = [];
            }

            (queue as Array).add(id);
            lookup.put(key, queue);
        }

        return lookup;
    }

    function _consumeHotIdFromLookup(lookup, ts, typeCode) {
        if (lookup == null) {
            return null;
        }

        var key = _hotIdLookupKey(ts, typeCode);
        var queue = lookup.get(key);
        if (queue == null || !(queue instanceof Array)) {
            return null;
        }

        var arr = queue as Array;
        if (arr.size() == 0) {
            return null;
        }

        var id = arr[0];
        if (arr.size() == 1) {
            lookup.put(key, []);
        } else {
            lookup.put(key, arr.slice(1, arr.size()));
        }

        return id;
    }

    function _readLegacyNormalized() {
        var raw = _safeGetValue(LEGACY_STORAGE_KEY);
        if (raw == null) {
            return [];
        }

        if (!(raw instanceof Array)) {
            return [];
        }

        return _normalizeList(raw);
    }

    function _readHotFromStorage() {
        var raw = _safeGetValue(HOT_LOG_KEY);
        if (raw == null) {
            return [];
        }

        if (!(raw instanceof Array)) {
            return [];
        }

        return _normalizeList(raw);
    }

    function _buildHotFromList(entries) {
        if (entries == null || !(entries instanceof Array) || (entries as Array).size() == 0) {
            return [];
        }

        return _pruneHotLog(entries);
    }

    function _pruneHotLog(list) {
        if (list == null || !(list instanceof Array)) {
            return [];
        }

        var minTs = Time.today().value() -
            (HOT_MAX_DAYS - 1) * Time.Gregorian.SECONDS_PER_DAY;
        var withinAge = [];
        var arr = list as Array;
        var i;

        for (i = 0; i < arr.size(); i += 1) {
            var ts = _safeEntryTimestamp(arr[i]);
            if (ts != null && ts >= minTs) {
                withinAge.add(arr[i]);
            }
        }

        if (withinAge.size() <= HOT_MAX_ENTRIES) {
            return withinAge;
        }

        return withinAge.slice(withinAge.size() - HOT_MAX_ENTRIES, withinAge.size());
    }

    function _saveHotLog(list) {
        var toSave = _pruneHotLog(list);
        if (!_safeSetValue(HOT_LOG_KEY, toSave)) {
            return false;
        }

        _memList = toSave;
        _memReady = true;
        return true;
    }

    function _readHotList() {
        if (_memReady && _memList != null) {
            return _memList;
        }

        _ensureHotMigrated();

        if (_memReady && _memList != null) {
            return _memList;
        }

        _memList = _readHotFromStorage();
        _memReady = true;
        return _memList;
    }

    function _normalizeList(list) {
        if (list == null || !(list instanceof Array)) {
            return [];
        }

        var out = [];
        var arr = list as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var normalized = _normalizeEntry(arr[i]);
            if (normalized != null) {
                out.add(normalized);
            }
        }

        return out;
    }

    function _normalizeEntry(entry) {
        if (entry == null || !(entry instanceof Dictionary)) {
            return null;
        }

        var d = entry as Dictionary;
        var rawT = d["t"];
        if (rawT == null) {
            rawT = d[:t];
        }

        var t = _normalizeLegacyTypeCode(rawT);
        var rawTs = d["ts"];
        if (rawTs == null) {
            rawTs = d[:ts];
        }

        var ts = _toNumberOrNull(rawTs);
        if (t == null || ts == null || ts <= 0) {
            return null;
        }

        var out = {
            "t" => t,
            "ts" => ts
        };

        var id = _safeEntryId(d);
        if (id != null) {
            out["id"] = id;
        }

        return out;
    }

    function _normalizeLegacyTypeCode(v) {
        if (v == null) {
            return null;
        }

        if (v == 1 || v == 2 || v == 3 || v == 4) {
            return v;
        }

        var n = _toNumberOrNull(v);
        if (n == 1 || n == 2 || n == 3 || n == 4) {
            return n;
        }

        if (v == "L" || v == :L) {
            return 1;
        }
        if (v == "R" || v == :R) {
            return 2;
        }
        if (v == "B" || v == :B) {
            return 3;
        }

        return null;
    }

    function load(ensureCaches) {
        _ensureHotMigrated();
        var list = _readHotList();

        if (list == null) {
            _storeRecentCaches([]);
            _memList = [];
            _memReady = true;
            return [];
        }

        if (ensureCaches) {
            _ensureRecentCaches(list);
        }
        return list;
    }

    function loadRecentFeedings() {
        _ensureHotMigrated();
        return _loadRecentCache(RECENT_FEEDINGS_KEY);
    }

    function loadRecentDiapers() {
        _ensureHotMigrated();
        return _loadRecentCache(RECENT_DIAPERS_KEY);
    }

    function isArchiveIncomplete() {
        _ensureHotMigrated();
        return _archiveMigrationStatus() != ARCHIVE_MIGRATION_STATUS_COMPLETE;
    }

    function append(typeCode) {
        return appendAt(typeCode, Time.now().value());
    }

    function appendAt(typeCode, timestamp) {
        _ensureHotMigrated();

        if (!_isValidTypeCode(typeCode) || !_isValidTimestamp(timestamp)) {
            return false;
        }

        var list = load(false);
        if (list == null) {
            list = [];
        }

        return _appendEntry(list, typeCode.toNumber(), timestamp.toNumber());
    }

    function _appendEntry(list, typeCode, ts) {
        var id = _allocateEntryId();
        if (id == null) {
            return false;
        }

        var entry = {
            "id" => id,
            "t" => typeCode,
            "ts" => ts
        };

        var updatedList = _insertEntryByTimestamp(list, entry, ts);
        updatedList = _pruneHotLog(updatedList);

        if (!_saveHotLog(updatedList)) {
            return false;
        }

        _storeRecentCaches(updatedList);

        if (_archiveMigrationStatus() == ARCHIVE_MIGRATION_STATUS_COMPLETE) {
            _archive.appendEntryBestEffort(entry);
        }

        return true;
    }

    function _insertEntryByTimestamp(list, entry, ts) {
        var out = [];
        var inserted = false;
        var arr = list as Array;
        var n = arr.size();
        var i;

        var lastTs = null;
        var lastIndex = -1;
        if (n > 0) {
            var j = n - 1;
            while (j >= 0) {
                var candidateTs = _safeEntryTimestamp(arr[j]);
                if (candidateTs != null) {
                    lastTs = candidateTs;
                    lastIndex = j;
                    break;
                }
                j -= 1;
            }
        }

        if (n == 0 || lastTs == null || (lastIndex == n - 1 && ts >= lastTs)) {
            for (i = 0; i < n; i += 1) {
                out.add(arr[i]);
            }
            out.add(entry);
            return out;
        }

        for (i = 0; i < n; i += 1) {
            var existing = arr[i];
            var existingTs = _safeEntryTimestamp(existing);
            if (!inserted && existingTs != null && ts < existingTs) {
                out.add(entry);
                inserted = true;
            }
            out.add(existing);
        }

        if (!inserted) {
            out.add(entry);
        }

        return out;
    }

    function _toNumberOrNull(value) {
        if (value == null || !(value has :toNumber)) {
            return null;
        }

        return value.toNumber();
    }

    function _safeEntryId(entry) {
        if (entry == null || !(entry instanceof Dictionary)) {
            return null;
        }

        var d = entry as Dictionary;
        var raw = d["id"];
        if (raw == null) {
            return null;
        }

        var id = _toNumberOrNull(raw);
        if (id == null || id <= 0) {
            return null;
        }

        return id;
    }

    function _safeEntryTimestamp(entry) {
        if (entry == null || !(entry instanceof Dictionary)) {
            return null;
        }

        var d = entry as Dictionary;
        var raw = d["ts"];
        if (raw == null) {
            raw = d[:ts];
        }

        var ts = _toNumberOrNull(raw);
        if (ts == null || ts <= 0) {
            return null;
        }

        return ts;
    }

    function _safeEntryTypeCode(entry) {
        if (entry == null || !(entry instanceof Dictionary)) {
            return null;
        }

        var d = entry as Dictionary;
        var v = d["t"];
        if (v == null) {
            v = d[:t];
        }

        return _normalizeLegacyTypeCode(v);
    }

    function _isValidEntryForRecent(entry) {
        return _safeEntryTimestamp(entry) != null && _safeEntryTypeCode(entry) != null;
    }

    function _entryMatchesRecentMode(entry, mode) {
        var t = _safeEntryTypeCode(entry);
        if (t == null) {
            return false;
        }

        if (mode == 1) {
            return t == 1 || t == 2 || t == 3;
        }

        if (mode == 2) {
            return t == 4;
        }

        return true;
    }

    function _recentEntries(list, mode, maxCount) {
        var recent = [];
        if (list == null || !(list instanceof Array)) {
            return recent;
        }

        var arr = list as Array;
        var i = arr.size() - 1;
        while (i >= 0 && recent.size() < maxCount) {
            var entry = arr[i];
            if (_isValidEntryForRecent(entry) && _entryMatchesRecentMode(entry, mode)) {
                recent.add({
                    "t" => _safeEntryTypeCode(entry),
                    "ts" => _safeEntryTimestamp(entry)
                });
            }
            i -= 1;
        }

        var ordered = [];
        for (i = recent.size() - 1; i >= 0; i -= 1) {
            ordered.add(recent[i]);
        }

        return ordered;
    }

    function _setRecentCache(key, entries) {
        _safeSetValue(key, entries);
    }

    function _storeRecentCaches(list) {
        _setRecentCache(GLANCE_RECENT_KEY, _recentEntries(list, 0, 2));
        _setRecentCache(RECENT_FEEDINGS_KEY, _recentEntries(list, 1, 3));
        _setRecentCache(RECENT_DIAPERS_KEY, _recentEntries(list, 2, 3));
        _setRecentCache(RECENT_CACHE_VERSION_KEY, RECENT_CACHE_VERSION);
    }

    function _ensureRecentCaches(list) {
        var version = _safeGetValue(RECENT_CACHE_VERSION_KEY);
        var recent = _safeGetValue(GLANCE_RECENT_KEY);
        var feedings = _safeGetValue(RECENT_FEEDINGS_KEY);
        var diapers = _safeGetValue(RECENT_DIAPERS_KEY);
        if (version != RECENT_CACHE_VERSION ||
            recent == null || !(recent instanceof Array) ||
            feedings == null || !(feedings instanceof Array) ||
            diapers == null || !(diapers instanceof Array)) {
            _storeRecentCaches(list);
        }
    }

    function _loadRecentCache(key) {
        var version = _safeGetValue(RECENT_CACHE_VERSION_KEY);
        if (version != RECENT_CACHE_VERSION) {
            _backfillRecentCachesFromHot();
        }

        var recent = _safeGetValue(key);
        if (recent != null && recent instanceof Array) {
            return recent;
        }

        _backfillRecentCachesFromHot();
        recent = _safeGetValue(key);
        if (recent != null && recent instanceof Array) {
            return recent;
        }

        return [];
    }

    function _backfillRecentCachesFromHot() {
        var list = _readHotList();
        if (list == null || list.size() == 0) {
            _storeRecentCaches([]);
            return;
        }

        _storeRecentCaches(list);
    }

    function _isValidTypeCode(typeCode) {
        if (typeCode == null) {
            return false;
        }

        var n = typeCode.toNumber();
        return n == 1 || n == 2 || n == 3 || n == 4;
    }

    function _isValidTimestamp(timestamp) {
        if (timestamp == null) {
            return false;
        }

        var ts = timestamp.toNumber();
        return ts > 0 && ts <= Time.now().value();
    }

    function _tombstoneRemovedEntry(entry) {
        var id = _safeEntryId(entry);
        if (id != null) {
            _archive.addTombstoneBestEffort(id);
        }
    }

    function undoLast() {
        _ensureHotMigrated();
        var list = load(true);
        if (list == null || list.size() == 0) {
            return false;
        }

        var listArr = list as Array;
        var removed = listArr[listArr.size() - 1];
        var newList = list.slice(0, list.size() - 1);
        if (!_saveHotLog(newList)) {
            return false;
        }

        _storeRecentCaches(newList);
        _tombstoneRemovedEntry(removed);
        return true;
    }

    function undoLastForScreen(screen) {
        _ensureHotMigrated();
        var list = load(true);
        if (list == null || list.size() == 0) {
            return false;
        }

        if (screen == 3) {
            return false;
        }

        var listArr = list as Array;
        var listSz = listArr.size();
        var i;
        for (i = listSz - 1; i >= 0; i -= 1) {
            var t = _safeEntryTypeCode(listArr[i]);
            if (t == null) {
                continue;
            }

            var match = false;
            if (screen == 1) {
                match = (t == 1 || t == 2 || t == 3);
            } else if (screen == 2) {
                match = (t == 4);
            }

            if (match) {
                var removed = listArr[i];
                var newList = [];
                var k;
                for (k = 0; k < listSz; k += 1) {
                    if (k != i) {
                        newList.add(listArr[k]);
                    }
                }
                if (!_saveHotLog(newList)) {
                    return false;
                }

                _storeRecentCaches(newList);
                _tombstoneRemovedEntry(removed);
                return true;
            }
        }

        return false;
    }

    function clearAll() {
        _ensureHotMigrated();

        if (!_saveHotLog([])) {
            return false;
        }

        _storeRecentCaches([]);
        _archive.clearAll();
        _setArchiveMigrationStatus(ARCHIVE_MIGRATION_STATUS_COMPLETE);
        _saveNextEntryIdCounter(1);
        return true;
    }

    function getArchiveOlderPageInfo(beforeTs, limit, offsetOrNull, mode) {
        _ensureHotMigrated();
        return _archive.getOlderPageInfo(beforeTs, limit, offsetOrNull, mode);
    }

    function archiveHasEntriesBefore(beforeTs, mode) {
        _ensureHotMigrated();
        return _archive.hasEntriesBefore(beforeTs, mode);
    }

    function isEntryIdTombstoned(entryId) {
        return _archive.isTombstoned(entryId, _archive.loadTombstones());
    }
}
