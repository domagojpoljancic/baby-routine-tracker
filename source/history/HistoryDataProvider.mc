import Toybox.Lang;
import Toybox.Time;

// History data access layer. 7-day reads hot store; older pages read archive chunks.
class HistoryDataProvider {

    var _store;
    var _fmt;

    function initialize() {
        _store = new FeedingStore();
        _fmt = new FeedingFormatters();
    }

    function windowMinTs(windowDays) {
        if (windowDays == null || windowDays <= 0) {
            return null;
        }

        return Time.today().value() -
            (windowDays.toNumber() - 1) * Time.Gregorian.SECONDS_PER_DAY;
    }

    function getRecentEntries(mode, minTs) {
        return getRecentWindowInfo(mode, minTs)["entries"];
    }

    function getRecentWindowInfo(mode, minTs) {
        var filtered = _filterByMode(_loadHotEntries(), mode);
        var hasOlder = false;
        var recent = filtered;

        if (minTs != null) {
            hasOlder = _hasVisibleEntryBeforeMinTs(filtered, minTs) ||
                _store.archiveHasEntriesBefore(minTs, mode);
            recent = _entriesOnOrAfterMinTs(filtered, minTs);
        }

        return {
            "entries" => _newestFirstOrder(recent),
            "hasOlder" => hasOlder
        };
    }

    function hasEntriesBefore(mode, minTs) {
        if (minTs == null) {
            return false;
        }

        return _hasVisibleEntryBeforeMinTs(_filterByMode(_loadHotEntries(), mode), minTs) ||
            _store.archiveHasEntriesBefore(minTs, mode);
    }

    function getOlderEntriesPage(mode, beforeTs, limit, offsetOrNull) {
        return getOlderEntriesPageInfo(mode, beforeTs, limit, offsetOrNull)["entries"];
    }

    function getOlderEntriesPageInfo(mode, beforeTs, limit, offsetOrNull) {
        var offset = 0;
        if (offsetOrNull != null) {
            offset = offsetOrNull.toNumber();
        }

        _store.tryRunArchiveMigration();

        if (_store.isArchiveIncomplete()) {
            return _getOlderPageWithHotFallback(mode, beforeTs, limit, offset);
        }

        return _store.getArchiveOlderPageInfo(beforeTs, limit, offset, mode);
    }

    function hasMoreOlderEntries(mode, beforeTs, offsetOrNull, limit) {
        var info = getOlderEntriesPageInfo(mode, beforeTs, limit, offsetOrNull);
        return info["hasMore"];
    }

    function _getOlderPageWithHotFallback(mode, beforeTs, limit, offset) {
        var hotOlder = _newestFirstOrder(
            _entriesBeforeTs(_filterByMode(_loadHotEntries(), mode), beforeTs)
        );
        hotOlder = _filterUntombstoned(hotOlder);
        var hotCount = hotOlder.size();
        var page = [];
        var i;

        if (offset < hotCount) {
            var end = offset + limit;
            if (end > hotCount) {
                end = hotCount;
            }
            for (i = offset; i < end; i += 1) {
                page.add(hotOlder[i]);
            }
        }

        var archiveOffset = offset;
        var archiveLimit = limit;
        if (offset >= hotCount) {
            archiveOffset = offset - hotCount;
        } else if (page.size() < limit) {
            archiveOffset = 0;
            archiveLimit = limit - page.size();
        } else {
            archiveOffset = 0;
            archiveLimit = 0;
        }

        if (archiveLimit > 0) {
            var archiveInfo = _store.getArchiveOlderPageInfo(
                beforeTs,
                archiveLimit,
                archiveOffset,
                mode
            );
            var archivePage = archiveInfo["entries"];
            if (archivePage != null && archivePage instanceof Array) {
                var arr = archivePage as Array;
                for (i = 0; i < arr.size(); i += 1) {
                    if (!_pageContainsEntry(page, arr[i])) {
                        page.add(arr[i]);
                    }
                }
            }

            var hasMore = false;
            if (page.size() >= limit) {
                if (offset + limit < hotCount) {
                    hasMore = true;
                } else if (archiveInfo["hasMore"] == true) {
                    hasMore = true;
                } else {
                    var peek = _store.getArchiveOlderPageInfo(
                        beforeTs,
                        1,
                        offset + limit - hotCount,
                        mode
                    );
                    var peekEntries = peek["entries"];
                    if (peekEntries != null && peekEntries instanceof Array &&
                        (peekEntries as Array).size() > 0) {
                        hasMore = true;
                    }
                }
            }

            return {
                "entries" => page,
                "hasMore" => hasMore
            };
        }

        return {
            "entries" => page,
            "hasMore" => offset + limit < hotCount
        };
    }

    function _loadHotEntries() {
        var feedings = _store.load(false);
        if (feedings == null) {
            return [];
        }

        return feedings;
    }

    function _filterByMode(entries, mode) {
        if (mode == :all) {
            return _filterValidEntries(entries);
        }

        if (mode == :diaperOnly) {
            return _fmt.filterDiaperEntries(entries);
        }

        return _fmt.filterFeedingEntries(entries);
    }

    function _filterValidEntries(entries) {
        if (entries == null || !(entries instanceof Array)) {
            return [];
        }

        var out = [];
        var arr = entries as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var e = arr[i];
            if (_fmt.entryTs(e) != null && _fmt.entryType(e) != null) {
                out.add(e);
            }
        }

        return out;
    }

    function _hasVisibleEntryBeforeMinTs(entries, minTs) {
        if (entries == null || !(entries instanceof Array) || minTs == null) {
            return false;
        }

        var arr = entries as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var e = arr[i];
            var ts = _fmt.entryTs(e);
            if (ts == null || ts >= minTs) {
                continue;
            }

            var id = null;
            if (e != null && e instanceof Dictionary) {
                var raw = (e as Dictionary)["id"];
                if (raw != null && raw has :toNumber) {
                    id = raw.toNumber();
                }
            }
            if (id != null && _store.isEntryIdTombstoned(id)) {
                continue;
            }

            return true;
        }

        return false;
    }

    function _pageContainsEntry(page, entry) {
        if (page == null || entry == null || !(page instanceof Array) || !(entry instanceof Dictionary)) {
            return false;
        }

        var entryId = (entry as Dictionary)["id"];
        if (entryId == null || !(entryId has :toNumber)) {
            return false;
        }

        var id = entryId.toNumber();
        var arr = page as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var existing = arr[i];
            if (existing == null || !(existing instanceof Dictionary)) {
                continue;
            }
            var existingId = (existing as Dictionary)["id"];
            if (existingId != null && existingId has :toNumber && existingId.toNumber() == id) {
                return true;
            }
        }

        return false;
    }

    function _entriesOnOrAfterMinTs(entries, minTs) {
        if (entries == null || !(entries instanceof Array) || minTs == null) {
            return [];
        }

        var out = [];
        var arr = entries as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var ts = _fmt.entryTs(arr[i]);
            if (ts != null && ts >= minTs) {
                out.add(arr[i]);
            }
        }

        return out;
    }

    function _entriesBeforeTs(entries, beforeTs) {
        if (entries == null || !(entries instanceof Array) || beforeTs == null) {
            return [];
        }

        var out = [];
        var arr = entries as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var ts = _fmt.entryTs(arr[i]);
            if (ts != null && ts < beforeTs) {
                out.add(arr[i]);
            }
        }

        return out;
    }

    function _newestFirstOrder(feedings) {
        var out = [];
        if (feedings == null || !(feedings instanceof Array)) {
            return out;
        }

        var arr = feedings as Array;
        var n = arr.size();
        var j;
        for (j = n - 1; j >= 0; j -= 1) {
            out.add(arr[j]);
        }

        return out;
    }

    function _filterUntombstoned(entries) {
        if (entries == null || !(entries instanceof Array)) {
            return [];
        }

        var out = [];
        var arr = entries as Array;
        var i;
        for (i = 0; i < arr.size(); i += 1) {
            var e = arr[i];
            var id = null;
            if (e != null && e instanceof Dictionary) {
                var raw = (e as Dictionary)["id"];
                if (raw != null && raw has :toNumber) {
                    id = raw.toNumber();
                }
            }
            if (id != null && _store.isEntryIdTombstoned(id)) {
                continue;
            }
            out.add(e);
        }

        return out;
    }
}
