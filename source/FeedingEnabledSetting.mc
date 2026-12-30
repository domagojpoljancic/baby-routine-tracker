import Toybox.WatchUi;

class FeedingEnabledSetting {
    static function buildMenu(focus) {
        var store = new AppSettingsStore();
        var menu = new WatchUi.Menu2({ :title => "Feed types", :focus => focus });
        addOption(menu, store, "Breast", 9);
        addOption(menu, store, "Left", 1);
        addOption(menu, store, "Right", 2);
        addOption(menu, store, "Bottle", 3);
        addOption(menu, store, "Food", 10);
        return menu;
    }

    static function addOption(menu, store, label, typeCode) {
        menu.addItem(new MenuItem(label, store.isFeedingEnabled(typeCode) ? "On" : "Off", typeCode, {}));
    }
}

class FeedingEnabledDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var code = item.getId();
        var store = new AppSettingsStore();
        store.setFeedingEnabled(code, !store.isFeedingEnabled(code));
        HapticHelper.subtleActionPulse();
        var focus = 0;
        if (code == 1) {
            focus = 1;
        } else if (code == 2) {
            focus = 2;
        } else if (code == 3) {
            focus = 3;
        } else if (code == 10) {
            focus = 4;
        }
        WatchUi.switchToView(FeedingEnabledSetting.buildMenu(focus), new FeedingEnabledDelegate(), WatchUi.SLIDE_IMMEDIATE);
    }
}
