/// The answer of the demo's server
if (async_load[? "id"] != http_wait) exit;
var _status = async_load[? "status"];
if (_status == 1) exit; // still downloading
var _code = async_load[? "http_status"] ?? 0;
var _a = undefined;
try { _a = json_parse(async_load[? "result"] ?? ""); } catch (_e) { _a = undefined; }
http_wait = -1;
var _then = http_then;
http_then = undefined;
if (_status < 0) { busy = false; log("The server can't be reached", DEMO_BAD); exit; }
if (!is_undefined(_then)) _then(_code, _a);
