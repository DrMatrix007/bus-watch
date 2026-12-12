import Toybox.Lang;
import Toybox.Test;

(:test)
function jsonEscapesStrings(logger as Test.Logger) as Boolean {
    Test.assertEqual(StateLog.toJson("a\"b\\c\nd"), "\"a\\\"b\\\\c\\nd\"");
    return true;
}

(:test)
function jsonNestedValues(logger as Test.Logger) as Boolean {
    Test.assertEqual(StateLog.toJson({"ok" => true}), "{\"ok\":true}");
    Test.assertEqual(StateLog.toJson({"none" => null}), "{\"none\":null}");
    Test.assertEqual(StateLog.toJson({"rows" => [{"id" => "1"}, []]}), "{\"rows\":[{\"id\":\"1\"},[]]}");
    Test.assertEqual(StateLog.toJson({"n" => 3}), "{\"n\":3}");
    return true;
}

(:test)
function rowIndexFromTap(logger as Test.Logger) as Boolean {
    Test.assertEqual(Rows.indexAt(10, 10, 50, 0, 3), 0);
    Test.assertEqual(Rows.indexAt(59, 10, 50, 0, 3), 0);
    Test.assertEqual(Rows.indexAt(60, 10, 50, 0, 3), 1);
    Test.assert(Rows.indexAt(9, 10, 50, 0, 3) == null);
    Test.assert(Rows.indexAt(60, 10, 50, 0, 1) == null);
    Test.assert(Rows.indexAt(300, 10, 50, 0, 10) == null);
    Test.assertEqual(Rows.indexAt(60, 10, 50, 2, 10), 3);
    return true;
}

(:test)
function fetchResultOk(logger as Test.Logger) as Boolean {
    var result = Fetch.result(200, {"stops" => [{"id" => "1"}]}, "stops");
    Test.assertEqual(result[0], "ok");
    Test.assert(result[1] == null);
    Test.assertEqual(result[2].size(), 1);
    return true;
}

(:test)
function fetchResultEmpty(logger as Test.Logger) as Boolean {
    var result = Fetch.result(200, {"stops" => []}, "stops");
    Test.assertEqual(result[0], "empty");
    Test.assert(result[1] == null);
    Test.assertEqual(result[2].size(), 0);
    return true;
}

(:test)
function fetchResultHttpError(logger as Test.Logger) as Boolean {
    var codes = [500, 404, 0];
    for (var i = 0; i < codes.size(); i++) {
        var result = Fetch.result(codes[i], {"stops" => [{"id" => "1"}]}, "stops");
        Test.assertEqual(result[0], "error");
        Test.assertEqual(result[1], codes[i]);
        Test.assert(result[2] == null);
    }
    return true;
}

(:test)
function fetchResultMalformed(logger as Test.Logger) as Boolean {
    var bodies = [null, "text", [], {"other" => []}, {"stops" => "x"}];
    for (var i = 0; i < bodies.size(); i++) {
        var result = Fetch.result(200, bodies[i], "stops");
        Test.assertEqual(result[0], "error");
        Test.assertEqual(result[1], -1);
        Test.assert(result[2] == null);
    }
    return true;
}

(:test)
function etaText(logger as Test.Logger) as Boolean {
    Test.assertEqual(Rows.etaText(0), "now");
    Test.assertEqual(Rows.etaText(1), "1 min");
    Test.assertEqual(Rows.etaText(12), "12 min");
    return true;
}

(:test)
function distanceText(logger as Test.Logger) as Boolean {
    Test.assertEqual(Rows.distanceText(0), "0 m");
    Test.assertEqual(Rows.distanceText(999), "999 m");
    Test.assertEqual(Rows.distanceText(1000), "1.0 km");
    Test.assertEqual(Rows.distanceText(1200), "1.2 km");
    return true;
}

(:test)
function errorText(logger as Test.Logger) as Boolean {
    Test.assertEqual(Rows.errorText(-104), "Phone not connected");
    Test.assertEqual(Rows.errorText("no_position"), "No GPS");
    Test.assertEqual(Rows.errorText(500), "Error 500");
    Test.assertEqual(Rows.errorText(-1), "Error -1");
    return true;
}

(:test)
function clampFirst(logger as Test.Logger) as Boolean {
    Test.assertEqual(Rows.clampFirst(8, 8), 3);
    Test.assertEqual(Rows.clampFirst(3, 3), 0);
    Test.assertEqual(Rows.clampFirst(-2, 8), 0);
    Test.assertEqual(Rows.clampFirst(2, 8), 2);
    return true;
}

(:test)
function favoritesContains(logger as Test.Logger) as Boolean {
    var list = [{"id" => "1", "name" => "A"}, {"id" => "2", "name" => "B"}];
    Test.assertEqual(Favorites.contains(list, "2"), true);
    Test.assertEqual(Favorites.contains(list, "3"), false);
    Test.assertEqual(Favorites.contains([], "1"), false);
    return true;
}

(:test)
function favoritesToggled(logger as Test.Logger) as Boolean {
    var list = [{"id" => "1", "name" => "A"}];
    var added = Favorites.toggled(list, {"id" => "2", "name" => "B", "distance_m" => 5});
    Test.assertEqual(added.size(), 2);
    Test.assertEqual(added[1]["id"], "2");
    Test.assertEqual(added[1]["name"], "B");
    Test.assert(added[1]["distance_m"] == null);
    Test.assertEqual(list.size(), 1);
    var removed = Favorites.toggled(added, {"id" => "1", "name" => "A"});
    Test.assertEqual(removed.size(), 1);
    Test.assertEqual(removed[0]["id"], "2");
    Test.assertEqual(added.size(), 2);
    var again = Favorites.toggled(Favorites.toggled(list, {"id" => "2", "name" => "B"}), {"id" => "2", "name" => "B"});
    Test.assertEqual(again.size(), 1);
    Test.assertEqual(again[0]["id"], "1");
    return true;
}

(:test)
function favoritesMergeOrder(logger as Test.Logger) as Boolean {
    var favs = [{"id" => "3", "name" => "C"}, {"id" => "1", "name" => "A"}];
    var nearby = [
        {"id" => "1", "name" => "A", "distance_m" => 10},
        {"id" => "2", "name" => "B", "distance_m" => 20},
        {"id" => "3", "name" => "C", "distance_m" => 30},
        {"id" => "4", "name" => "D", "distance_m" => 40}
    ];
    var rows = Favorites.merge(favs, nearby);
    Test.assertEqual(rows.size(), 4);
    Test.assertEqual(rows[0]["id"], "3");
    Test.assertEqual(rows[1]["id"], "1");
    Test.assertEqual(rows[2]["id"], "2");
    Test.assertEqual(rows[3]["id"], "4");
    Test.assertEqual(rows[0]["fav"], true);
    Test.assert(rows[0]["distance_m"] == null);
    Test.assertEqual(rows[2]["fav"], false);
    Test.assertEqual(rows[3]["distance_m"], 40);
    return true;
}

(:test)
function favoritesMergeEdges(logger as Test.Logger) as Boolean {
    Test.assertEqual(Favorites.merge([], []).size(), 0);
    var favs = [{"id" => "1", "name" => "A"}];
    var onlyFavs = Favorites.merge(favs, []);
    Test.assertEqual(onlyFavs.size(), 1);
    Test.assertEqual(onlyFavs[0]["fav"], true);
    var onlyNearby = Favorites.merge([], [{"id" => "2", "name" => "B", "distance_m" => 20}]);
    Test.assertEqual(onlyNearby.size(), 1);
    Test.assertEqual(onlyNearby[0]["fav"], false);
    return true;
}

(:test)
function syncCodeGenerate(logger as Test.Logger) as Boolean {
    var first = SyncCode.generate();
    var second = SyncCode.generate();
    Test.assertEqual(first.length(), 10);
    for (var i = 0; i < first.length(); i++) {
        Test.assert(SyncCode.ALPHABET.find(first.substring(i, i + 1)) != null);
    }
    Test.assert(!first.equals(second));
    return true;
}

(:test)
function syncCodeFormatted(logger as Test.Logger) as Boolean {
    Test.assertEqual(SyncCode.formatted("k7m2p9x4qr"), "K7M2P-9X4QR");
    return true;
}
