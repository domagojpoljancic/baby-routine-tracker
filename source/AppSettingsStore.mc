import Toybox.Application;

class AppSettingsStore {

    var DEFAULT_SCREEN_KEY = "default_screen_v1";
    var FEEDING_SIDES_KEY = "feeding_sides_v1";
    var SCREEN_FEEDING = 1;
    var SCREEN_DIAPER = 2;

    function showFeedingSides() {
        return Application.Storage.getValue(FEEDING_SIDES_KEY) == true;
    }

    function setShowFeedingSides(enabled) {
        Application.Storage.setValue(FEEDING_SIDES_KEY, enabled);
    }

    // Missing keys default to enabled, including for existing installations.
    function isFeedingEnabled(typeCode) {
        return Application.Storage.getValue("feed_enabled_" + typeCode.toString()) != false;
    }

    function setFeedingEnabled(typeCode, enabled) {
        Application.Storage.setValue("feed_enabled_" + typeCode.toString(), enabled);
    }

    function getDefaultScreen() {
        var stored = Application.Storage.getValue(DEFAULT_SCREEN_KEY);
        if (stored == null) {
            return SCREEN_FEEDING;
        }

        var value = stored.toNumber();
        if (value == SCREEN_DIAPER) {
            return SCREEN_DIAPER;
        }
        return SCREEN_FEEDING;
    }

    function setDefaultScreen(screen) {
        if (screen == SCREEN_DIAPER) {
            Application.Storage.setValue(DEFAULT_SCREEN_KEY, SCREEN_DIAPER);
            return;
        }

        Application.Storage.setValue(DEFAULT_SCREEN_KEY, SCREEN_FEEDING);
    }
}
