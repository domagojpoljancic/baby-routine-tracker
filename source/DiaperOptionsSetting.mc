import Toybox.Application;
import Toybox.WatchUi;

class DiaperOptionsSetting extends WatchUi.Menu2InputDelegate {
    static function showTypes() {
        return Application.Storage.getValue("diaper_types_v1") == true;
    }

    static function buildMenu() {
        var split = showTypes();
        var menu = new WatchUi.Menu2({ :title => "Diaper options", :focus => split ? 1 : 0 });
        menu.addItem(new MenuItem("Single diaper", null, :singleDiaper, {}));
        menu.addItem(new MenuItem("Pee / Poop / Both", null, :splitDiaper, {}));
        return menu;
    }

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        Application.Storage.setValue("diaper_types_v1", item.getId() == :splitDiaper);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        WatchUi.requestUpdate();
    }
}
