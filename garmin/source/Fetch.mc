import Toybox.Communications;
import Toybox.Lang;

module Fetch {

    function request(path as String, params as Dictionary, callback as Method) as Void {
        var options = {:method => Communications.HTTP_REQUEST_METHOD_GET, :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON};
        Communications.makeWebRequest(Config.BASE_URL + path, params, options, callback);
    }

    function result(code as Number, data, key as String) as Array {
        if (code != 200) {
            return ["error", code, null];
        }
        var list = (data instanceof Dictionary) ? data[key] : null;
        if (!(list instanceof Array)) {
            return ["error", -1, null];
        }
        return [list.size() == 0 ? "empty" : "ok", null, list];
    }
}
