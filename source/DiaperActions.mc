import Toybox.WatchUi;

// Shared path for screen 2 diaper add: big button and menu "Add diaper".
class DiaperActions {

    static function typeForMenu(id) {
        if (id == :addDiaper) {
            return 4;
        }
        if (id == :diaperPee) { return 6; }
        if (id == :diaperPoop) { return 7; }
        if (id == :diaperBoth) { return 8; }
        return null;
    }

    function completeAddDiaper(typeCode) {
        (new FeedingStore()).append(typeCode);
        WatchUi.requestUpdate();
    }
}
