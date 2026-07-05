import Toybox.Application;
import Toybox.Lang;

// Chunked cold archive. Archive write failures are non-fatal to hot logging.
class FeedingArchiveStore {

    var ARCHIVE_META_KEY = "archive_meta_v1";
    var ARCHIVE_CHUNK_PREFIX = "archive_chunk_v1_";
    var ARCHIVE_TARGET_CHUNK_ENTRIES = 100;
    var ARCHIVE_TOMBSTONES_KEY = "archive_tombstones_v1";
    var MAX_ARCHIVE_TOMBSTONES = 200;

    var META_HIGHEST_CHUNK = "highestChunk";
    var META_TOTAL_ENTRIES = "totalEntries";
    var META_ARCHIVE_INCOMPLETE = "archiveIncomplete";
    var META_ARCHIVE_FULL = "archiveFull";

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

    function _chunkKey(index) {
        return ARCHIVE_CHUNK_PREFIX + index.toString();
    }

    function emptyMeta() {
        return _emptyMeta();
    }

    function _emptyMeta() {
        return {
            META_HIGHEST_CHUNK => -1,
            META_TOTAL_ENTRIES => 0,
            META_ARCHIVE_INCOMPLETE => false,
            META_ARCHIVE_FULL => false
        };
    }

    function loadMeta() {
        var raw = _safeGetValue(ARCHIVE_META_KEY);
        if (raw == null || !(raw instanceof Dictionary)) {
            return _emptyMeta();
        }

        var d = raw as Dictionary;
        var meta = _emptyMeta();
        var hc = d[META_HIGHEST_CHUNK];
        if (hc == null) {
            hc = d[:highestChunk];
        }
        if (hc != null && hc has :toNumber) {
            meta[META_HIGHEST_CHUNK] = hc.toNumber();
        }

        var total = d[META_TOTAL_ENTRIES];
        if (total == null) {
            total = d[:totalEntries];
        }
        if (total != null && total has :toNumber) {
            meta[META_TOTAL_ENTRIES] = total.toNumber();
        }

        var inc = d[META_ARCHIVE_INCOMPLETE];
        if (inc == null) {
            inc = d[:archiveIncomplete];
        }
        if (inc == true) {
            meta[META_ARCHIVE_INCOMPLETE] = true;
        }

        var full = d[META_ARCHIVE_FULL];
        if (full == null) {
            full = d[:archiveFull];
        }
        if (full == true) {
            meta[META_ARCHIVE_FULL] = true;
        }

        return meta;
    }

    function saveMeta(meta) {
        return _safeSetValue(ARCHIVE_META_KEY, meta);
    }

    function isArchiveFull() {
        return loadMeta()[META_ARCHIVE_FULL] == true;
    }

    function loadTombstones() {
        var raw = _safeGetValue(ARCHIVE_TOMBSTONES_KEY);
        if (raw == null || !(raw instanceof Array)) {
            return [];
        }

        return raw as Array;
    }

    function clearTombstones() {
        return _safeSetValue(ARCHIVE_TOMBSTONES_KEY, []);
    }

    // Best-effort: undo still succeeds if tombstone write fails (documented risk).
    function addTombstoneBestEffort(entryId) {
        if (entryId == null || !(entryId has :toNumber)) {
            return false;
        }

        var id = entryId.toNumber();
        if (id <= 0) {
            return false;
        }

        var list = loadTombstones();
        var i;
        for (i = 0; i < list.size(); i += 1) {
            var existing = list[i];
            if (existing != null && existing has :toNumber && existing.toNumber() == id) {
                return true;
            }
        }

        list.add(id);
        while (list.size() > MAX_ARCHIVE_TOMBSTONES) {
            list = list.slice(1, list.size());
        }

        return _safeSetValue(ARCHIVE_TOMBSTONES_KEY, list);
    }

    function isTombstoned(entryId, tombstones) {
        if (entryId == null || !(entryId has :toNumber) || tombstones == null) {
            return false;
        }

        var id = entryId.toNumber();
        var i;
        for (i = 0; i < tombstones.size(); i += 1) {
            var t = tombstones[i];
            if (t != null && t has :toNumber && t.toNumber() == id) {
                return true;
            }
        }

        return false;
    }

    function _loadChunk(index) {
        if (index < 0) {
            return [];
        }

        var raw = _safeGetValue(_chunkKey(index));
        if (raw == null || !(raw instanceof Array)) {
            return [];
        }

        return raw as Array;
    }

    function _saveChunk(index, chunk) {
        return _safeSetValue(_chunkKey(index), chunk);
    }

    function _compactRow(entry) {
        if (entry == null || !(entry instanceof Dictionary)) {
            return null;
        }

        var d = entry as Dictionary;
        var id = d["id"];
        var t = d["t"];
        var ts = d["ts"];
        if (id == null || t == null || ts == null ||
            !(id has :toNumber) || !(t has :toNumber) || !(ts has :toNumber)) {
            return null;
        }

        var idn = id.toNumber();
        var tn = t.toNumber();
        var tsn = ts.toNumber();
        if (idn <= 0 || tsn <= 0 || (tn != 1 && tn != 2 && tn != 3 && tn != 4)) {
            return null;
        }

        return [idn, tsn, tn];
    }

    // Supports [id, ts, type] and legacy [ts, type] rows.
    function compactToEntry(row) {
        if (row == null || !(row instanceof Array)) {
            return null;
        }

        var arr = row as Array;
        if (arr.size() >= 3) {
            var id = arr[0];
            var ts = arr[1];
            var t = arr[2];
            if (id == null || ts == null || t == null ||
                !(id has :toNumber) || !(ts has :toNumber) || !(t has :toNumber)) {
                return null;
            }

            var idn = id.toNumber();
            var tsn = ts.toNumber();
            var tn = t.toNumber();
            if (idn <= 0 || tsn <= 0 || (tn != 1 && tn != 2 && tn != 3 && tn != 4)) {
                return null;
            }

            return {
                "id" => idn,
                "t" => tn,
                "ts" => tsn
            };
        }

        if (arr.size() >= 2) {
            var legacyTs = arr[0];
            var legacyT = arr[1];
            if (legacyTs == null || legacyT == null ||
                !(legacyTs has :toNumber) || !(legacyT has :toNumber)) {
                return null;
            }

            var legacyTsn = legacyTs.toNumber();
            var legacyTn = legacyT.toNumber();
            if (legacyTsn <= 0 || (legacyTn != 1 && legacyTn != 2 && legacyTn != 3 && legacyTn != 4)) {
                return null;
            }

            return {
                "t" => legacyTn,
                "ts" => legacyTsn
            };
        }

        return null;
    }

    // Clears archive chunks and metadata only. Tombstones are preserved for migration retries.
    function clearChunksAndMeta() {
        var meta = loadMeta();
        var highest = meta[META_HIGHEST_CHUNK];
        if (highest == null) {
            highest = -1;
        }

        var i;
        for (i = 0; i <= highest; i += 1) {
            _safeSetValue(_chunkKey(i), []);
        }

        return saveMeta(_emptyMeta());
    }

    function clearAll() {
        clearChunksAndMeta();
        clearTombstones();
        // TODO: orphan chunk keys above metadata highestChunk are ignored on read but not deleted.
        return true;
    }

    function migrateFromEntries(entries) {
        clearChunksAndMeta();

        if (entries == null || !(entries instanceof Array) || (entries as Array).size() == 0) {
            var empty = _emptyMeta();
            return saveMeta(empty);
        }

        var meta = _emptyMeta();
        var chunk = [];
        var chunkIdx = 0;
        var highestChunk = -1;
        var total = 0;
        var arr = entries as Array;
        var i;

        for (i = 0; i < arr.size(); i += 1) {
            var row = _compactRow(arr[i]);
            if (row == null) {
                continue;
            }

            chunk.add(row);
            total += 1;

            if (chunk.size() >= ARCHIVE_TARGET_CHUNK_ENTRIES) {
                if (!_saveChunk(chunkIdx, chunk)) {
                    meta[META_ARCHIVE_INCOMPLETE] = true;
                    meta[META_TOTAL_ENTRIES] = total;
                    meta[META_HIGHEST_CHUNK] = highestChunk;
                    saveMeta(meta);
                    return false;
                }
                highestChunk = chunkIdx;
                chunkIdx += 1;
                chunk = [];
            }
        }

        if (chunk.size() > 0) {
            if (!_saveChunk(chunkIdx, chunk)) {
                meta[META_ARCHIVE_INCOMPLETE] = true;
                meta[META_TOTAL_ENTRIES] = total;
                meta[META_HIGHEST_CHUNK] = highestChunk;
                saveMeta(meta);
                return false;
            }
            highestChunk = chunkIdx;
        }

        meta[META_HIGHEST_CHUNK] = highestChunk;
        meta[META_TOTAL_ENTRIES] = total;
        return saveMeta(meta);
    }

    function appendEntryBestEffort(entry) {
        var meta = loadMeta();
        if (meta[META_ARCHIVE_FULL] == true) {
            return;
        }

        var row = _compactRow(entry);
        if (row == null) {
            return;
        }

        var chunkIdx = meta[META_HIGHEST_CHUNK];
        if (chunkIdx == null || chunkIdx < 0) {
            chunkIdx = 0;
            if (!_saveChunk(chunkIdx, [row])) {
                _markArchiveFailure(meta, true);
                return;
            }
            meta[META_HIGHEST_CHUNK] = chunkIdx;
            meta[META_TOTAL_ENTRIES] = 1;
            if (!saveMeta(meta)) {
                _markArchiveFailure(meta, false);
            }
            return;
        }

        var chunk = _loadChunk(chunkIdx);
        if (chunk.size() >= ARCHIVE_TARGET_CHUNK_ENTRIES) {
            chunkIdx += 1;
            chunk = [row];
        } else {
            chunk.add(row);
        }

        if (!_saveChunk(chunkIdx, chunk)) {
            _markArchiveFailure(meta, true);
            return;
        }

        var total = meta[META_TOTAL_ENTRIES];
        if (total == null) {
            total = 0;
        }
        meta[META_HIGHEST_CHUNK] = chunkIdx;
        meta[META_TOTAL_ENTRIES] = total + 1;
        if (!saveMeta(meta)) {
            _markArchiveFailure(meta, false);
        }
    }

    function _markArchiveFailure(meta, markFull) {
        meta[META_ARCHIVE_INCOMPLETE] = true;
        if (markFull) {
            meta[META_ARCHIVE_FULL] = true;
        }
        saveMeta(meta);
        // TODO: surface "Archive incomplete" / "Archive full" / "Export recommended" in UI.
    }

    function _matchesMode(typeCode, mode) {
        if (mode == :diaperOnly) {
            return typeCode == 4;
        }
        if (mode == :feedingOnly) {
            return typeCode == 1 || typeCode == 2 || typeCode == 3;
        }
        return true;
    }

    function _rowIsVisibleMatch(row, beforeTs, mode, tombstones) {
        var entry = compactToEntry(row);
        if (entry == null) {
            return false;
        }

        if (entry["ts"] >= beforeTs || !_matchesMode(entry["t"], mode)) {
            return false;
        }

        var entryId = entry["id"];
        if (entryId != null && isTombstoned(entryId, tombstones)) {
            return false;
        }

        return true;
    }

    function hasEntriesBefore(beforeTs, mode) {
        if (beforeTs == null) {
            return false;
        }

        var tombstones = loadTombstones();
        var meta = loadMeta();
        var highest = meta[META_HIGHEST_CHUNK];
        if (highest == null || highest < 0) {
            return false;
        }

        var chunkIdx = highest;
        while (chunkIdx >= 0) {
            var chunk = _loadChunk(chunkIdx);
            var i;
            for (i = chunk.size() - 1; i >= 0; i -= 1) {
                if (_rowIsVisibleMatch(chunk[i], beforeTs, mode, tombstones)) {
                    return true;
                }
            }
            chunkIdx -= 1;
        }

        return false;
    }

    function getOlderPageInfo(beforeTs, limit, offsetOrNull, mode) {
        var offset = 0;
        if (offsetOrNull != null) {
            offset = offsetOrNull.toNumber();
        }

        var tombstones = loadTombstones();
        var page = [];
        var pageIds = [];
        var skipped = 0;
        var meta = loadMeta();
        var chunkIdx = meta[META_HIGHEST_CHUNK];
        if (chunkIdx == null) {
            chunkIdx = -1;
        }

        while (chunkIdx >= 0 && page.size() < limit) {
            var chunk = _loadChunk(chunkIdx);
            var i = chunk.size() - 1;
            while (i >= 0 && page.size() < limit) {
                var entry = compactToEntry(chunk[i]);
                if (entry == null) {
                    i -= 1;
                    continue;
                }
                if (entry["ts"] >= beforeTs || !_matchesMode(entry["t"], mode)) {
                    i -= 1;
                    continue;
                }

                var entryId = entry["id"];
                if (entryId != null && isTombstoned(entryId, tombstones)) {
                    i -= 1;
                    continue;
                }

                if (entryId != null && _idInList(pageIds, entryId)) {
                    i -= 1;
                    continue;
                }

                if (skipped < offset) {
                    skipped += 1;
                    i -= 1;
                    continue;
                }

                page.add(entry);
                if (entryId != null) {
                    pageIds.add(entryId);
                }
                i -= 1;
            }
            chunkIdx -= 1;
        }

        var hasMore = false;
        if (page.size() == limit) {
            hasMore = _hasAnotherOlderMatch(beforeTs, offset + limit, mode, tombstones);
        }

        return {
            "entries" => page,
            "hasMore" => hasMore
        };
    }

    function _idInList(ids, entryId) {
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

    function _hasAnotherOlderMatch(beforeTs, skipCount, mode, tombstones) {
        var skipped = 0;
        var meta = loadMeta();
        var chunkIdx = meta[META_HIGHEST_CHUNK];
        if (chunkIdx == null) {
            chunkIdx = -1;
        }

        while (chunkIdx >= 0) {
            var chunk = _loadChunk(chunkIdx);
            var i = chunk.size() - 1;
            while (i >= 0) {
                if (!_rowIsVisibleMatch(chunk[i], beforeTs, mode, tombstones)) {
                    i -= 1;
                    continue;
                }

                if (skipped < skipCount) {
                    skipped += 1;
                    i -= 1;
                    continue;
                }

                return true;
            }
            chunkIdx -= 1;
        }

        return false;
    }
}
