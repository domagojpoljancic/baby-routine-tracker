import Toybox.Application;
import Toybox.WatchUi;

class HelloGarminApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) as Void {
    }

    function onStop(state) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var defaultScreen = (new AppSettingsStore()).getDefaultScreen();
        if (defaultScreen == 2) {
            return [ InstinctScreen.create(2), new CircularNavDelegate(2, :switch) ];
        }
        return [ InstinctScreen.create(1), new CircularNavDelegate(1, :switch) ];
    }

    function getGlanceView() {
        if (WatchUi has :GlanceView) {
            return [ new BabyRoutineGlanceView() ];
        }
        return null;
    }
}
