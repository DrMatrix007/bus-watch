import Toybox.Lang;

module Rows {

    const VISIBLE = 5;

    function indexAt(y as Number, top as Number, rowHeight as Number, first as Number, count as Number) as Number? {
        if (y < top) {
            return null;
        }
        var row = (y - top) / rowHeight;
        var index = first + row;
        if (row >= VISIBLE || index >= count) {
            return null;
        }
        return index;
    }

    function clampFirst(first as Number, count as Number) as Number {
        var last = count - VISIBLE;
        if (first > last) {
            first = last;
        }
        return (first < 0) ? 0 : first;
    }

    function last(first as Number, count as Number) as Number {
        var last = first + VISIBLE;
        return (last > count) ? count : last;
    }

    function etaText(minutes as Number) as String {
        return (minutes == 0) ? "now" : minutes.toString() + " min";
    }

    function distanceText(meters as Number) as String {
        if (meters < 1000) {
            return meters.toString() + " m";
        }
        return (meters / 1000).toString() + "." + ((meters % 1000) / 100).toString() + " km";
    }

    function errorText(code) as String {
        if (code == -104) {
            return "Phone not connected";
        }
        if ("no_position".equals(code)) {
            return "No GPS";
        }
        return "Error " + code.toString();
    }
}
