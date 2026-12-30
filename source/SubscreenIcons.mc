import Toybox.Graphics;
import Toybox.WatchUi;

class SubscreenIcons {
    // Returns false when there's no usable subscreen, so callers can show a text hint.
    static function draw(dc, screen) {
        if (!(WatchUi has :getSubscreen)) {
            return false;
        }
        var box = WatchUi.getSubscreen();
        if (box == null || box.x == null || box.y == null) {
            return false;
        }
        var cx = box.x + box.width / 2;
        var cy = box.y + box.height / 2;
        var unit = (box.width < box.height ? box.width : box.height) * 55 / 1000;
        if (unit < 1) {
            return false;
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.setPenWidth(2);
        if (screen == 1) {
            // Bottle: nipple, collar, body, and measurement marks.
            dc.drawLine(cx, cy - 5 * unit, cx - unit, cy - 4 * unit);
            dc.drawLine(cx, cy - 5 * unit, cx + unit, cy - 4 * unit);
            dc.drawRectangle(cx - 2 * unit, cy - 4 * unit, 4 * unit, unit);
            dc.drawRoundedRectangle(cx - 3 * unit, cy - 3 * unit, 6 * unit, 8 * unit, unit);
            dc.drawLine(cx, cy, cx + 2 * unit, cy);
            dc.drawLine(cx, cy + 2 * unit, cx + 2 * unit, cy + 2 * unit);
        } else if (screen == 2) {
            // Droplet.
            dc.drawLine(cx, cy - 5 * unit, cx - 3 * unit, cy);
            dc.drawLine(cx, cy - 5 * unit, cx + 3 * unit, cy);
            dc.drawLine(cx - 3 * unit, cy, cx - 3 * unit, cy + 2 * unit);
            dc.drawLine(cx + 3 * unit, cy, cx + 3 * unit, cy + 2 * unit);
            dc.drawLine(cx - 3 * unit, cy + 2 * unit, cx - unit, cy + 4 * unit);
            dc.drawLine(cx + 3 * unit, cy + 2 * unit, cx + unit, cy + 4 * unit);
            dc.drawLine(cx - unit, cy + 4 * unit, cx + unit, cy + 4 * unit);
        } else {
            // Crescent moon.
            dc.fillCircle(cx, cy, 4 * unit);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc.fillCircle(cx + 2 * unit, cy - 2 * unit, 4 * unit);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        }
        dc.setPenWidth(1);
        return true;
    }
}
