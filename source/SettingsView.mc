import Toybox.WatchUi;

class SettingsView {

    static function buildMenu() {
        var menu = new WatchUi.Menu2({ :title => "Settings" });
        menu.addItem(new MenuItem("Default screen", null, :defaultScreen, {}));
        menu.addItem(new MenuItem("Feeding options", null, :feedingOptions, {}));
        menu.addItem(new MenuItem("Enable feed types", null, :feedingEnabled, {}));
        return menu;
    }
}
