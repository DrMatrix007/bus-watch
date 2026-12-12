import Toybox.Application;
import Toybox.Lang;

module Favorites {

    function load() as Array {
        var saved = Application.Storage.getValue("favorites");
        return (saved == null) ? [] : saved;
    }

    function save(list as Array) as Void {
        Application.Storage.setValue("favorites", list);
    }

    function contains(list as Array, id as String) as Boolean {
        for (var i = 0; i < list.size(); i++) {
            if (list[i]["id"].equals(id)) {
                return true;
            }
        }
        return false;
    }

    function toggled(list as Array, stop as Dictionary) as Array {
        var result = [];
        for (var i = 0; i < list.size(); i++) {
            if (!list[i]["id"].equals(stop["id"])) {
                result.add(list[i]);
            }
        }
        if (result.size() == list.size()) {
            result.add({"id" => stop["id"], "name" => stop["name"]});
        }
        return result;
    }

    function merge(favs as Array, nearby as Array) as Array {
        var rows = [];
        for (var i = 0; i < favs.size(); i++) {
            rows.add({"id" => favs[i]["id"], "name" => favs[i]["name"], "distance_m" => null, "fav" => true});
        }
        for (var i = 0; i < nearby.size(); i++) {
            if (!contains(favs, nearby[i]["id"])) {
                rows.add({"id" => nearby[i]["id"], "name" => nearby[i]["name"], "distance_m" => nearby[i]["distance_m"], "fav" => false});
            }
        }
        return rows;
    }
}
