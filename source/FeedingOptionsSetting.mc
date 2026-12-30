import Toybox.WatchUi;

class FeedingOptionsSetting {
    static function buildMenu() {
        var sides = (new AppSettingsStore()).showFeedingSides();
        var menu = new WatchUi.Menu2({ :title => "Feeding options" });
        menu.addItem(new MenuItem(sides ? "Breast" : "> Breast", null, :breast, {}));
        menu.addItem(new MenuItem(sides ? "> Left / Right" : "Left / Right", null, :sides, {}));
        return menu;
    }
}

class FeedingOptionsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :breast || id == :sides) {
            (new AppSettingsStore()).setShowFeedingSides(id == :sides);
            HapticHelper.subtleActionPulse();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            WatchUi.requestUpdate();
        }
    }
}
