import Toybox.Graphics;
import Toybox.WatchUi;

class SleepError extends WatchUi.View {
    static function show() {
        WatchUi.pushView(new SleepError(), new SleepErrorDelegate(), WatchUi.SLIDE_IMMEDIATE);
    }

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawText(w / 2, h * 40 / 100, Graphics.FONT_TINY, "Invalid sleep time",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(w / 2, h * 54 / 100, Graphics.FONT_XTINY, "Check latest start",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(w / 2, h * 68 / 100, Graphics.FONT_XTINY, "Back to retry",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class SleepErrorDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }
    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }
    function onSelect() {
        return onBack();
    }
    function onTap(event) {
        return onBack();
    }
}
