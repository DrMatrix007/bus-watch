import Toybox.Application;
import Toybox.Cryptography;
import Toybox.Lang;

module SyncCode {
    const ALPHABET = "23456789abcdefghjkmnpqrstuvwxyz";

    function get() as String {
        var code = Application.Storage.getValue("syncCode");
        if (code == null) {
            code = Config.FIXED_SYNC_CODE.length() > 0 ? Config.FIXED_SYNC_CODE : generate();
            Application.Storage.setValue("syncCode", code);
        }
        return code;
    }

    function generate() as String {
        var bytes = Cryptography.randomBytes(10);
        var code = "";
        for (var i = 0; i < bytes.size(); i++) {
            var index = bytes[i] % ALPHABET.length();
            code += ALPHABET.substring(index, index + 1);
        }
        return code;
    }

    function formatted(code as String) as String {
        return code.substring(0, 5).toUpper() + "-" + code.substring(5, code.length()).toUpper();
    }
}
