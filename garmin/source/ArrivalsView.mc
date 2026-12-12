import Toybox.Graphics;
import Toybox.Lang;
import Toybox.PersistedContent;
import Toybox.Timer;
import Toybox.WatchUi;

class ArrivalsView extends WatchUi.View {

    var _stop;
    var _status = "loading";
    var _errorCode = null;
    var _arrivals = [];
    var _first = 0;
    var _fetches = 0;
    var _favorite;
    var _pending = false;
    var _visible = false;
    var _timer = new Timer.Timer();

    function initialize(stop as Dictionary) {
        View.initialize();
        _stop = stop;
        _favorite = Favorites.contains(Favorites.load(), stop["id"]);
    }

    function onShow() as Void {
        _visible = true;
        publish();
        refresh();
        _timer.start(method(:refresh), Config.REFRESH_MS, true);
    }

    function onHide() as Void {
        _visible = false;
        _timer.stop();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var width = dc.getWidth();
        var top = dc.getHeight() * 22 / 100;
        var rowHeight = dc.getHeight() * 14 / 100;
        var header = _stop["name"];
        dc.setColor(_favorite ? Graphics.COLOR_YELLOW : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_status.equals("error")) {
            header = Rows.errorText(_errorCode);
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        }
        dc.drawText(width / 2, top / 2, Graphics.FONT_XTINY, Graphics.fitTextToArea(header, Graphics.FONT_XTINY, width * 60 / 100, top, true) as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_arrivals.size() == 0) {
            var message = _status.equals("empty") ? "No arrivals" : _status.equals("loading") ? "Loading..." : "";
            dc.drawText(width / 2, dc.getHeight() / 2, Graphics.FONT_SMALL, message, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var rows = visibleRows();
        for (var i = 0; i < rows.size(); i++) {
            var y = top + i * rowHeight + rowHeight / 2;
            dc.drawText(width * 18 / 100, y, Graphics.FONT_SMALL, rows[i]["line"], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(width * 32 / 100, y, Graphics.FONT_XTINY, Graphics.fitTextToArea(rows[i]["dest"], Graphics.FONT_XTINY, width * 24 / 100, rowHeight, true) as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(width * 82 / 100, y, Graphics.FONT_TINY, Rows.etaText(rows[i]["eta"]), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function visibleRows() as Array {
        var rows = [];
        var last = Rows.last(_first, _arrivals.size());
        for (var i = _first; i < last; i++) {
            rows.add({"line" => _arrivals[i]["line"], "dest" => _arrivals[i]["dest"], "eta" => _arrivals[i]["eta_min"]});
        }
        return rows;
    }

    function refresh() as Void {
        if (_pending) {
            return;
        }
        _pending = true;
        Fetch.request("/arrivals", {"stop" => _stop["id"]}, method(:onArrivals));
    }

    function onArrivals(code as Number, data as Dictionary or String or ByteArray or PersistedContent.Iterator or Null) as Void {
        _pending = false;
        if (!_visible) {
            return;
        }
        var result = Fetch.result(code, data, "arrivals");
        _fetches += 1;
        _status = result[0];
        _errorCode = result[1];
        if (result[2] != null) {
            _arrivals = result[2];
            _first = Rows.clampFirst(_first, _arrivals.size());
        }
        publish();
    }

    function scroll(delta as Number) as Void {
        _first = Rows.clampFirst(_first + delta, _arrivals.size());
        publish();
    }

    function toggleFavorite() as Void {
        var favorites = Favorites.toggled(Favorites.load(), _stop);
        Favorites.save(favorites);
        _favorite = Favorites.contains(favorites, _stop["id"]);
        publish();
    }

    function publish() as Void {
        StateLog.emit("arrivals", {
            "stop" => _stop["id"],
            "status" => _status,
            "count" => _arrivals.size(),
            "first" => _first,
            "fetches" => _fetches,
            "favorite" => _favorite,
            "error_code" => _errorCode,
            "rows" => visibleRows()
        });
        WatchUi.requestUpdate();
    }
}
