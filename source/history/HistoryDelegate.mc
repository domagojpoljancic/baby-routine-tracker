import Toybox.WatchUi;

// CustomMenu (Menu2): scroll via default onPreviousPage/onNextPage; back pops; select closes.
class HistoryDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        if (item instanceof HistoryOlderMenuItem) {
            WatchUi.pushView(
                HistoryView.buildOlderPage(item.getHistoryMode(), 0),
                new HistoryDelegate(),
                WatchUi.SLIDE_IMMEDIATE
            );
            return;
        }

        if (item instanceof HistoryPageLoadMoreMenuItem) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.pushView(
                HistoryView.buildOlderPage(item.getHistoryMode(), item.getNextOffset()),
                new HistoryDelegate(),
                WatchUi.SLIDE_IMMEDIATE
            );
            return;
        }

        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}
