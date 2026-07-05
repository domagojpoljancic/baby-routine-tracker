import Toybox.WatchUi;

// Shared path for screen 2 diaper add: big button and menu "Add diaper".
class DiaperActions {

    function completeAddDiaper() {
        if ((new FeedingStore()).append(4)) {
            HapticHelper.subtleActionPulse();
            WatchUi.requestUpdate();
            return true;
        }
        // TODO: show "Not saved" when append fails (no lightweight message mechanism yet).
        return false;
    }
}
