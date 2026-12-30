import Toybox.Graphics;
import Toybox.WatchUi;

// One feeding row: time + type label. normalizedTs comes from FeedingFormatters.entryTs once in HistoryView.build.
class HistoryItem extends WatchUi.CustomMenuItem {

    var _entry;
    var _normalizedTs;

    function initialize(entry, normalizedTs) {
        CustomMenuItem.initialize(null, {});
        _entry = entry;
        _normalizedTs = normalizedTs;
    }

    function draw(dc) {
        var fmt = new FeedingFormatters();
        var line = fmt.formatHistoryRowTimeFromTs(_normalizedTs) + " - " + fmt.typeLabel(fmt.entryType(_entry));
        if (fmt.entryType(_entry) == 5 && _entry["end"] == null) {
            line += " (open)";
        }
        var w = dc.getWidth();
        var cx = w / 2;
        var font = dc.getTextWidthInPixels(line, Graphics.FONT_SMALL) > w * 85 / 100 ? Graphics.FONT_XTINY : Graphics.FONT_SMALL;
        var fh = dc.getFontHeight(font);
        var ty = 2 + fh / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            ty,
            font,
            line,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
        if (fmt.entryType(_entry) == 5 && _entry["end"] != null) {
            var info = Toybox.Time.Gregorian.info(new Toybox.Time.Moment(_entry["end"]), Toybox.Time.FORMAT_SHORT);
            var endText = "End " + info.day.toString() + "/" + info.month.toString() + " " + fmt.formatHistoryRowTimeFromTs(_entry["end"]);
            dc.drawText(cx, ty + fh, Graphics.FONT_XTINY, endText,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}
