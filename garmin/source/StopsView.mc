import Toybox.Graphics;
import Toybox.Lang;
import Toybox.PersistedContent;
import Toybox.Position;
import Toybox.WatchUi;

class StopsView extends WatchUi.View {

    var _status = "loading";
    var _errorCode = null;
    var _nearby = [];
    var _favorites = [];
    var _rows = [];
    var _selected = 0;
    var _first = 0;
    var _top = 0;
    var _rowHeight = 0;
    var _syncCode;

    function initialize() {
        View.initialize();
        _syncCode = SyncCode.get();
        rebuild();
        refresh();
    }

    function onShow() as Void {
        rebuild();
        publish();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _top = dc.getHeight() * 22 / 100;
        _rowHeight = dc.getHeight() * 14 / 100;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var message = null;
        if (_status.equals("loading")) {
            message = "Loading...";
        } else if (_status.equals("empty")) {
            message = "No stops nearby";
        } else if (_status.equals("error")) {
            message = Rows.errorText(_errorCode);
        }
        var codeY = _top / 2;
        if (message != null) {
            dc.drawText(dc.getWidth() / 2, _top * 30 / 100, Graphics.FONT_XTINY, message, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            codeY = _top * 72 / 100;
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, codeY, Graphics.FONT_XTINY, "Sync " + SyncCode.formatted(_syncCode), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        drawRows(dc);
    }

    function drawRows(dc as Graphics.Dc) as Void {
        var last = Rows.last(_first, _rows.size());
        for (var i = _first; i < last; i++) {
            var y = _top + (i - _first) * _rowHeight;
            if (i == _selected) {
                dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_BLACK);
                dc.fillRectangle(0, y, dc.getWidth(), _rowHeight);
            }
            if (_rows[i]["fav"]) {
                dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(dc.getWidth() * 14 / 100, y + _rowHeight / 2, 6);
            }
            var label = _rows[i]["name"];
            if (_rows[i]["distance_m"] != null) {
                label += " " + Rows.distanceText(_rows[i]["distance_m"]);
            }
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(dc.getWidth() / 2, y + _rowHeight / 2, Graphics.FONT_SMALL, Graphics.fitTextToArea(label, Graphics.FONT_SMALL, dc.getWidth() * 68 / 100, _rowHeight, true) as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function visibleRows() as Array {
        var rows = [];
        var last = Rows.last(_first, _rows.size());
        for (var i = _first; i < last; i++) {
            rows.add({"id" => _rows[i]["id"], "name" => _rows[i]["name"], "fav" => _rows[i]["fav"]});
        }
        return rows;
    }

    function refresh() as Void {
        _status = "loading";
        _errorCode = null;
        publish();
        Fetch.request("/favorites", {"code" => _syncCode}, method(:onFavorites));
        if (Config.USE_FIXED_POSITION) {
            requestStops(Config.FIXED_LAT, Config.FIXED_LON);
        } else {
            Position.enableLocationEvents(Position.LOCATION_ONE_SHOT, method(:onPosition));
        }
    }

    function requestStops(lat, lon) as Void {
        Fetch.request("/stops", {"lat" => lat.toString(), "lon" => lon.toString()}, method(:onStops));
    }

    function onPosition(info as Position.Info) as Void {
        var position = info.position;
        if (position == null) {
            _status = "error";
            _errorCode = "no_position";
            publish();
            return;
        }
        var degrees = position.toDegrees();
        requestStops(degrees[0], degrees[1]);
    }

    function onStops(code as Number, data as Dictionary or String or ByteArray or PersistedContent.Iterator or Null) as Void {
        var result = Fetch.result(code, data, "stops");
        _status = result[0];
        _errorCode = result[1];
        if (result[2] != null) {
            _nearby = result[2];
        }
        rebuild();
        publish();
    }

    function onFavorites(code as Number, data as Dictionary or String or ByteArray or PersistedContent.Iterator or Null) as Void {
        var result = Fetch.result(code, data, "favorites");
        if (result[2] != null) {
            Favorites.save(result[2]);
            rebuild();
            publish();
        }
    }

    function rebuild() as Void {
        _favorites = Favorites.load();
        _rows = Favorites.merge(_favorites, _nearby);
        if (_selected >= _rows.size()) {
            _selected = _rows.size() - 1;
        }
        if (_selected < 0) {
            _selected = 0;
        }
        _first = Rows.clampFirst(_first, _rows.size());
    }

    function rowAt(y as Number) as Number? {
        return Rows.indexAt(y, _top, _rowHeight, _first, _rows.size());
    }

    function selectedStop() as Dictionary? {
        return (_rows.size() > 0) ? _rows[_selected] : null;
    }

    function moveSelection(delta as Number) as Void {
        setSelected(_selected + delta);
    }

    function setSelected(index as Number) as Void {
        if (index < 0 || index >= _rows.size()) {
            return;
        }
        _selected = index;
        if (_selected < _first) {
            _first = _selected;
        }
        if (_selected >= _first + Rows.VISIBLE) {
            _first = _selected - Rows.VISIBLE + 1;
        }
        publish();
    }

    function publish() as Void {
        StateLog.emit("stops", {
            "status" => _status,
            "count" => _rows.size(),
            "favorites" => _favorites.size(),
            "selected" => _selected,
            "error_code" => _errorCode,
            "sync_code" => _syncCode,
            "rows" => visibleRows()
        });
        WatchUi.requestUpdate();
    }
}
