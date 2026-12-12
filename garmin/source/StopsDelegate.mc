import Toybox.Lang;
import Toybox.WatchUi;

class StopsDelegate extends WatchUi.BehaviorDelegate {

    var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onPreviousPage() as Boolean {
        _view.moveSelection(-1);
        return true;
    }

    function onNextPage() as Boolean {
        _view.moveSelection(1);
        return true;
    }

    function onSwipe(evt as SwipeEvent) as Boolean {
        if (evt.getDirection() == WatchUi.SWIPE_UP) {
            _view.moveSelection(1);
        } else if (evt.getDirection() == WatchUi.SWIPE_DOWN) {
            _view.moveSelection(-1);
        }
        return true;
    }

    function onTap(evt as ClickEvent) as Boolean {
        var index = _view.rowAt(evt.getCoordinates()[1]);
        if (index == null) {
            return false;
        }
        _view.setSelected(index);
        return onSelect();
    }

    function onSelect() as Boolean {
        var stop = _view.selectedStop();
        if (stop != null) {
            var view = new ArrivalsView(stop);
            WatchUi.pushView(view, new ArrivalsDelegate(view), WatchUi.SLIDE_UP);
        }
        return true;
    }

    function onMenu() as Boolean {
        _view.refresh();
        return true;
    }
}
