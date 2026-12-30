import Toybox.Graphics;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

class ThirdScreenView extends WatchUi.View {
    function initialize() {
        View.initialize();
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var entry = (new SleepStore()).latest();
        var fmt = new FeedingFormatters();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_SEMI_OCTAGON) {
            var clock = (new MainScreenTimeDisplay()).getDisplayTimeParts();
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.drawText(w * 31 / 100, h * 14 / 100, Graphics.FONT_TINY, clock[0] + " " + clock[1],
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            _drawMoon(dc);
        } else {
            (new MainScreenTimeDisplay()).draw(dc, w, h);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawText(w / 2, h * 37 / 100, Graphics.FONT_TINY,
            System.getDeviceSettings().isTouchScreen ? "Tap: menu" : "Select: menu",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawLine(0, h * 47 / 100, w, h * 47 / 100);
        dc.drawText(w / 2, h * 58 / 100, Graphics.FONT_SMALL,
            entry == null ? "No sleep yet" : (entry["end"] == null ? "Sleep open" : "Sleep ended"),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (entry != null) {
            var startInfo = Time.Gregorian.info(new Time.Moment(entry["ts"]), Time.FORMAT_SHORT);
            var date = startInfo.day.toString() + "/" + startInfo.month.toString();
            dc.drawText(w / 2, h * 72 / 100, Graphics.FONT_TINY,
                date + " " + fmt.formatHistoryRowTimeFromTs(entry["ts"]),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            if (entry["end"] != null) {
                var endInfo = Time.Gregorian.info(new Time.Moment(entry["end"]), Time.FORMAT_SHORT);
                var endDate = endInfo.day.toString() + "/" + endInfo.month.toString();
                dc.drawText(w / 2, h * 84 / 100, Graphics.FONT_TINY,
                    "End " + endDate + " " + fmt.formatHistoryRowTimeFromTs(entry["end"]),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
        (new ScreenIndicator()).draw(dc, w, h, 3, h * 58 / 100);
    }

    function _drawMoon(dc) {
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
        dc.fillCircle(x, y, 4 * u);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillCircle(x + 2 * u, y - 2 * u, 4 * u);
    }
}
