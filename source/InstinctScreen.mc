import Toybox.Graphics;
import Toybox.System;
import Toybox.WatchUi;

// Keep the original touch layouts unchanged; use a compact two-colour view on Instinct.
class InstinctScreen extends WatchUi.View {
    var _screen;

    function initialize(screen) {
        View.initialize();
        _screen = screen;
    }

    static function create(screen) {
        if (System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_SEMI_OCTAGON) {
            return new InstinctScreen(screen);
        }
        return screen == 1 ? new HelloGarminView() : new SecondScreenView();
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var fmt = new FeedingFormatters();
        var store = new FeedingStore();
        var entries = _screen == 1 ? store.loadRecentFeedings() : store.loadRecentDiapers();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        var clock = (new MainScreenTimeDisplay()).getDisplayTimeParts();
        dc.drawText(w * 31 / 100, h * 14 / 100, Graphics.FONT_TINY, clock[0] + " " + clock[1],
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(w / 2, h * 40 / 100, Graphics.FONT_TINY,
            _screen == 1 ? "Feeding" : "Diaper",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawLine(w * 10 / 100, h * 48 / 100, w * 90 / 100, h * 48 / 100);
        var text = "No entries yet";
        if (entries.size() > 0) {
            var last = entries[entries.size() - 1];
            text = fmt.formatHistoryRowTimeFromTs(fmt.entryTs(last)) + " " + fmt.typeLabel(fmt.entryType(last));
        }
        var font = dc.getTextWidthInPixels(text, Graphics.FONT_SMALL) > w * 85 / 100 ? Graphics.FONT_XTINY : Graphics.FONT_SMALL;
        dc.drawText(w / 2, h * 62 / 100, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(w / 2, h * 80 / 100, Graphics.FONT_XTINY, "Select: menu",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        _drawIcon(dc);
    }

    function _drawIcon(dc) {
        if (!(WatchUi has :getSubscreen)) {
            return;
        }
        var box = WatchUi.getSubscreen();
        if (box == null || box.x == null || box.y == null) {
            return;
        }
        var x = box.x + box.width / 2;
        var y = box.y + box.height / 2;
        var u = (box.width < box.height ? box.width : box.height) * 55 / 1000;
        if (u < 1) {
            return;
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.setPenWidth(2);
        if (_screen == 1) {
            dc.drawLine(x, y - 5 * u, x - u, y - 4 * u);
            dc.drawLine(x, y - 5 * u, x + u, y - 4 * u);
            dc.drawRectangle(x - 2 * u, y - 4 * u, 4 * u, u);
            dc.drawRoundedRectangle(x - 3 * u, y - 3 * u, 6 * u, 8 * u, u);
        } else {
            dc.drawLine(x, y - 5 * u, x - 3 * u, y);
            dc.drawLine(x, y - 5 * u, x + 3 * u, y);
            dc.drawLine(x - 3 * u, y, x - 3 * u, y + 2 * u);
            dc.drawLine(x + 3 * u, y, x + 3 * u, y + 2 * u);
            dc.drawLine(x - 3 * u, y + 2 * u, x - u, y + 4 * u);
            dc.drawLine(x + 3 * u, y + 2 * u, x + u, y + 4 * u);
            dc.drawLine(x - u, y + 4 * u, x + u, y + 4 * u);
        }
        dc.setPenWidth(1);
    }
}
