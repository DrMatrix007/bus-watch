import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class BusWatchApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new StopsView();
        return [view, new StopsDelegate(view)];
    }
}
