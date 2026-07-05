import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Default history window: local calendar days including today (reduces menu build cost).
const HISTORY_WINDOW_DAYS = 7;
const HISTORY_PAGE_SIZE = 50;

// Builds a scrollable CustomMenu of grouped feeding history (newest first).
class HistoryView {

    // mode: :feedingOnly (default) = t in {1,2,3}; :diaperOnly = t==4; :all = no type filter.
    static function build(mode) {
        if (mode == null) {
            mode = :feedingOnly;
        }

        var provider = new HistoryDataProvider();
        var minTs = provider.windowMinTs(HISTORY_WINDOW_DAYS);
        var windowInfo = provider.getRecentWindowInfo(mode, minTs);
        var ordered = windowInfo["entries"];
        var hasOlderOutsideWindow = windowInfo["hasOlder"];

        return _buildMenuFromOrderedEntries(
            ordered,
            mode,
            hasOlderOutsideWindow ? new HistoryOlderMenuItem(mode) : null,
            null
        );
    }

    // Paged older history (entries before the 7-day window). offsetOrNull defaults to 0.
    static function buildOlderPage(mode, offsetOrNull) {
        if (mode == null) {
            mode = :feedingOnly;
        }

        var offset = 0;
        if (offsetOrNull != null) {
            offset = offsetOrNull.toNumber();
        }

        var provider = new HistoryDataProvider();
        var minTs = provider.windowMinTs(HISTORY_WINDOW_DAYS);
        var pageInfo = provider.getOlderEntriesPageInfo(mode, minTs, HISTORY_PAGE_SIZE, offset);
        var ordered = pageInfo["entries"];
        var hasMore = pageInfo["hasMore"];
        var footer = null;
        if (hasMore) {
            footer = new HistoryPageLoadMoreMenuItem(mode, offset + HISTORY_PAGE_SIZE);
        }

        return _buildMenuFromOrderedEntries(ordered, mode, footer, offset);
    }

    static function _buildMenuFromOrderedEntries(ordered, mode, footerItem, pageOffsetOrNull) {
        var menuHeight = HistoryView._computeMenuRowHeight();
        var menu = new WatchUi.CustomMenu(menuHeight, Graphics.COLOR_BLACK, {});
        var fmt = new FeedingFormatters();

        if (ordered == null || !(ordered instanceof Array)) {
            ordered = [];
        }

        var ordSize = ordered.size();
        if (ordSize == 0) {
            if (pageOffsetOrNull != null && pageOffsetOrNull.toNumber() > 0) {
                menu.addItem(new HistoryEmptyItem("No more entries"));
                return menu;
            }

            if (footerItem instanceof HistoryOlderMenuItem) {
                menu.addItem(new HistoryEmptyItem(
                    "No entries in last " + HISTORY_WINDOW_DAYS.toString() + " days"
                ));
                menu.addItem(footerItem);
                return menu;
            }

            menu.addItem(new HistoryEmptyItem(HistoryView._emptyMessageForMode(mode)));
            return menu;
        }

        var prevDayKey = -1;
        var i;
        for (i = 0; i < ordSize; i += 1) {
            var entry = ordered[i];
            var normalizedTs = fmt.entryTs(entry);
            if (normalizedTs == null) {
                continue;
            }

            var dk = HistoryView._dayKey(normalizedTs);
            if (dk == null) {
                continue;
            }
            if (dk != prevDayKey) {
                var dayCount = HistoryView._countEntriesForDayFrom(ordered, i, dk, fmt);
                menu.addItem(new HistoryDateHeader(normalizedTs, prevDayKey == -1, dayCount));
                prevDayKey = dk;
            }

            menu.addItem(new HistoryItem(entry, normalizedTs));
        }

        if (footerItem != null) {
            menu.addItem(footerItem);
        }

        return menu;
    }

    static function _emptyMessageForMode(mode) {
        if (mode == :diaperOnly) {
            return "No diapers yet";
        }
        if (mode == :all) {
            return "No entries yet";
        }
        return null;
    }

    static function _computeMenuRowHeight() {
        var ds = System.getDeviceSettings();
        var menuHeight;
        if (ds.screenHeight < 250) {
            menuHeight = ds.screenHeight * 15 / 100;
        } else {
            menuHeight = ds.screenHeight * 12 / 100;
        }
        if (menuHeight < 44) {
            menuHeight = 44;
        }
        return menuHeight;
    }

    static function _dayKey(ts) {
        if (ts == null) {
            return null;
        }

        var moment = new Time.Moment(ts);

        // IMPORTANT: FORMAT_SHORT ensures numeric month/day/year for arithmetic
        var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);

        var dk = info.year * 10000 + info.month * 100 + info.day;

        return dk;
    }

    static function _countEntriesForDayFrom(ordered, startIndex, dayKey, fmt) {
        var count = 0;
        var n = ordered.size();
        var i;
        for (i = startIndex; i < n; i += 1) {
            var entry = ordered[i];
            var ts = fmt.entryTs(entry);
            if (ts == null) {
                continue;
            }
            var currentDay = HistoryView._dayKey(ts);
            if (currentDay == null) {
                continue;
            }
            if (currentDay != dayKey) {
                break;
            }
            count += 1;
        }
        return count;
    }
}

class HistoryEmptyItem extends WatchUi.CustomMenuItem {

    var _message;

    function initialize(emptyMessage) {
        CustomMenuItem.initialize(null, {});
        if (emptyMessage == null) {
            _message = "No feedings yet";
        } else {
            _message = emptyMessage;
        }
    }

    function draw(dc) {
        var w = dc.getWidth();
        var cx = w / 2;

        var fh = dc.getFontHeight(Graphics.FONT_SMALL);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            2 + fh / 2,
            Graphics.FONT_SMALL,
            _message,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}

// Footer row: opens first page of older history (before the 7-day window).
class HistoryOlderMenuItem extends WatchUi.CustomMenuItem {

    var _mode;

    function initialize(historyMode) {
        CustomMenuItem.initialize(null, {});
        _mode = historyMode;
    }

    function getHistoryMode() {
        return _mode;
    }

    function draw(dc) {
        var w = dc.getWidth();
        var cx = w / 2;
        var font = Graphics.FONT_SMALL;
        var fh = dc.getFontHeight(font);
        var ty = 2 + fh / 2;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            ty,
            font,
            "Older history…",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}

// Footer row: loads the next page of older history.
class HistoryPageLoadMoreMenuItem extends WatchUi.CustomMenuItem {

    var _mode;
    var _nextOffset;

    function initialize(historyMode, nextOffset) {
        CustomMenuItem.initialize(null, {});
        _mode = historyMode;
        _nextOffset = nextOffset;
    }

    function getHistoryMode() {
        return _mode;
    }

    function getNextOffset() {
        return _nextOffset;
    }

    function draw(dc) {
        var w = dc.getWidth();
        var cx = w / 2;
        var font = Graphics.FONT_SMALL;
        var fh = dc.getFontHeight(font);
        var ty = 2 + fh / 2;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            ty,
            font,
            "Load more…",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}
