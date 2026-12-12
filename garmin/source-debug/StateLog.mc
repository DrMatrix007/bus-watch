import Toybox.Lang;
import Toybox.System;

module StateLog {

    var _memPeak = 0;

    function emit(view as String, fields as Dictionary) as Void {
        var used = System.getSystemStats().usedMemory;
        if (used > _memPeak) {
            _memPeak = used;
        }
        var state = {"view" => view, "mem_used" => used, "mem_peak" => _memPeak};
        var keys = fields.keys();
        for (var i = 0; i < keys.size(); i++) {
            state[keys[i]] = fields[keys[i]];
        }
        System.println("STATE " + toJson(state));
    }

    function toJson(value) as String {
        if (value == null) {
            return "null";
        }
        if (value instanceof String) {
            return quote(value);
        }
        if (value instanceof Boolean) {
            return value ? "true" : "false";
        }
        if (value instanceof Array) {
            var items = [];
            for (var i = 0; i < value.size(); i++) {
                items.add(toJson(value[i]));
            }
            return "[" + join(items, ",") + "]";
        }
        if (value instanceof Dictionary) {
            var members = [];
            var keys = value.keys();
            for (var i = 0; i < keys.size(); i++) {
                members.add(quote(keys[i].toString()) + ":" + toJson(value[keys[i]]));
            }
            return "{" + join(members, ",") + "}";
        }
        return value.toString();
    }

    function quote(text as String) as String {
        var out = "\"";
        for (var i = 0; i < text.length(); i++) {
            var c = text.substring(i, i + 1);
            if (c.equals("\"")) {
                out += "\\\"";
            } else if (c.equals("\\")) {
                out += "\\\\";
            } else if (c.equals("\n")) {
                out += "\\n";
            } else {
                out += c;
            }
        }
        return out + "\"";
    }

    function join(parts as Array, separator as String) as String {
        var out = "";
        for (var i = 0; i < parts.size(); i++) {
            if (i > 0) {
                out += separator;
            }
            out += parts[i];
        }
        return out;
    }
}
