import Toybox.WatchUi;

// Same shape as DiaperActions: append then requestUpdate. Circle taps use only that.
// Menu feeding: append, pop submenu + main menu, then requestUpdate (order preserved).
class FeedingActions {

    function appendAndRefresh(typeCode) {
        if ((new FeedingStore()).append(typeCode)) {
            HapticHelper.subtleActionPulse();
            WatchUi.requestUpdate();
            return true;
        }
        // TODO: show "Not saved" when append fails (no lightweight message mechanism yet).
        return false;
    }

    function completeCircleTap(typeCode) {
        return appendAndRefresh(typeCode);
    }

    function completeMenuFeeding(typeCode) {
        if ((new FeedingStore()).append(typeCode)) {
            HapticHelper.subtleActionPulse();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.requestUpdate();
            return true;
        }
        // TODO: show "Not saved" when append fails (no lightweight message mechanism yet).
        return false;
    }
}
