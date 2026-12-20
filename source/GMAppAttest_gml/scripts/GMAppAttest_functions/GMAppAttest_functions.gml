// GMAppAttest: for use with Apple's App Attest service (DeviceCheck, DCAppAttestService). Not made or endorsed by Apple.
//
// The game proves to ITS OWN SERVER that a request comes from a real copy of the game on a real Apple device:
//   1. app_attest_generate_key       once per install and player: a key in the Secure Enclave. Keep its key id.
//   2. app_attest_attest_key         once per key: with a one-time challenge from your server. Send the attestation and
//                                    the key id to the server, which checks it (server/app_attest_check.mjs) and keeps the key.
//   3. app_attest_generate_assertion for every request that matters: sign the request text, send text + assertion.
// The device can't check itself: only the server's check counts.
//
// Platforms: iOS / iPadOS 15+ (real devices; the simulator has no App Attest) and macOS 11+ (Macs with the Secure Enclave,
// apps signed by you). Everywhere else every call answers AppAttestError.Unsupported. On Android use Google Play Integrity
// (YoYo Games' GMEXT-GooglePlayIntegrity extension).
//
// Every asynchronous function returns an AppAttestError at once AND calls its callback exactly once, one frame or more
// later, also when it refused the request: callback(result) with result =
//   { success, error (AppAttestError), message, operation, key_id, data (base64), client_data_hash (base64),
//     platform_code, platform_domain }

enum AppAttestError
{
    Ok = 0,
    Unsupported = -1,       // no App Attest here: other platform, simulator, old OS, Mac without the Secure Enclave
    InvalidArgument = -2,   // wrong key id, client data or callback
    InvalidKey = -3,        // the key can't be used (unknown here, or the app was reinstalled): make a new key
    InvalidInput = -4,      // the system refused the data (also: a key attested a second time)
    ServerUnavailable = -5, // Apple's server can't be reached: try the attestation again later WITH THE SAME KEY
    SystemFailure = -6,     // an unknown failure of the system
    Busy = -7,              // 32 requests are open already
    Cancelled = -8,         // app_attest_cancel_all() came before the answer
    Unknown = -99
}

#macro APP_ATTEST_VERSION "1.0.0"
#macro APP_ATTEST_MAX_OPEN 32
#macro APP_ATTEST_MAX_CLIENT_DATA 1048576

/// @ignore
function __app_attest_state()
{
    static _s = { open: {}, next: 1, count: 0, last_code: 0, last_message: "", info: undefined, busy_keys: {}, waiting: [] };
    return _s;
}

/// @ignore
function __app_attest_native()
{
    static _native = (os_type == os_ios || os_type == os_macosx) && os_browser == browser_not_a_browser && extension_exists("GMAppAttest");
    return _native;
}

/// @ignore
function __app_attest_fail(_code, _message)
{
    var _s = __app_attest_state();
    _s.last_code = _code;
    _s.last_message = _message;
    return _code;
}

/// @ignore
function __app_attest_result(_op, _code, _message, _key_id = "", _hash = "")
{
    return { success: _code == AppAttestError.Ok, error: _code, message: _message, operation: _op, key_id: _key_id, data: "",
             client_data_hash: _hash, platform_code: 0, platform_domain: "" };
}

/// @ignore Calls the callback a frame later (never inside the call that asked)
function __app_attest_later(_callback, _result)
{
    call_later(1, time_source_units_frames, method({ cb: _callback, r: _result }, function() { cb(r); }));
}

/// @ignore Starts one native request. _start(_native_callback) returns "" or why it refused (the native side answers then).
function __app_attest_start(_op, _key_id, _hash, _callback, _start)
{
    var _s = __app_attest_state();
    if (!__app_attest_native())
    {
        var _why = $"App Attest is Apple's: not available on {app_attest_get_info().platform}";
        __app_attest_later(_callback, __app_attest_result(_op, AppAttestError.Unsupported, _why, _key_id, _hash));
        return __app_attest_fail(AppAttestError.Unsupported, _why);
    }
    if (_s.count >= APP_ATTEST_MAX_OPEN)
    {
        __app_attest_later(_callback, __app_attest_result(_op, AppAttestError.Busy, "32 requests are open already", _key_id, _hash));
        return __app_attest_fail(AppAttestError.Busy, "32 requests are open already");
    }
    var _id = string(_s.next++);
    _s.open[$ _id] = { callback: _callback, op: _op, key_id: _key_id, hash: _hash, refused: false };
    _s.count++;
    var _done = method({ id: _id, key: _key_id }, function(_json)
    {
        var _st = __app_attest_state();
        if (key != "" && _st.busy_keys[$ key] == id) __app_attest_next_on_key(key);
        var _req = _st.open[$ id];
        if (is_undefined(_req)) return; // answered as Cancelled already
        struct_remove(_st.open, id);
        if (!_req.refused) _st.count--;
        var _r;
        try { _r = json_parse(_json); }
        catch (_e) { _r = __app_attest_result(_req.op, AppAttestError.Unknown, "unreadable answer: " + string_copy(string(_json), 1, 200), _req.key_id, _req.hash); }
        if (!is_struct(_r)) _r = __app_attest_result(_req.op, AppAttestError.Unknown, "unreadable answer", _req.key_id, _req.hash);
        // the same fields on every path, whatever the native side sent
        var _clean = __app_attest_result(_req.op, AppAttestError.Unknown, "", _req.key_id, _req.hash);
        _clean.error = is_numeric(_r[$ "error"]) ? real(_r.error) : AppAttestError.Unknown;
        _clean.success = _clean.error == AppAttestError.Ok;
        _clean.message = is_string(_r[$ "message"]) ? _r.message : "";
        if (is_string(_r[$ "key_id"]) && _r.key_id != "") _clean.key_id = _r.key_id;
        _clean.data = is_string(_r[$ "data"]) ? _r.data : "";
        if (is_string(_r[$ "client_data_hash"]) && _r.client_data_hash != "") _clean.client_data_hash = _r.client_data_hash;
        _clean.platform_code = is_numeric(_r[$ "platform_code"]) ? real(_r.platform_code) : 0;
        _clean.platform_domain = is_string(_r[$ "platform_domain"]) ? _r.platform_domain : "";
        if (!_clean.success) { _st.last_code = _clean.error; _st.last_message = _clean.message; }
        _req.callback(_clean);
    });
    // The system refuses a second request on a key while one runs (DCError 0), so requests on one key take turns
    if (_key_id != "" && struct_exists(_s.busy_keys, _key_id))
    {
        array_push(_s.waiting, { id: _id, key: _key_id, start: _start, done: _done });
        _s.last_code = AppAttestError.Ok;
        _s.last_message = "";
        return AppAttestError.Ok;
    }
    if (_key_id != "") _s.busy_keys[$ _key_id] = _id;
    var _why = _start(_done);
    if (_why != "")
    {
        // refused at once: not open any more, and the key is free (only the answer is still on its way)
        __app_attest_refused(_id, _key_id);
        // the native side has answered through _done already (a frame later): only the return value is left
        var _code = string_pos("not supported", _why) > 0 ? AppAttestError.Unsupported : (string_pos("too many", _why) > 0 ? AppAttestError.Busy : AppAttestError.InvalidArgument);
        return __app_attest_fail(_code, _why);
    }
    _s.last_code = AppAttestError.Ok;
    _s.last_message = "";
    return AppAttestError.Ok;
}

/// @ignore The native side refused a request as it started: it answers a frame later, but nothing waits for the system
function __app_attest_refused(_id, _key)
{
    var _s = __app_attest_state();
    var _req = _s.open[$ _id];
    if (!is_undefined(_req) && !_req.refused) { _req.refused = true; _s.count--; }
    if (_key != "" && _s.busy_keys[$ _key] == _id) __app_attest_next_on_key(_key);
}

/// @ignore The request on this key has its answer: start the next one waiting for the key
function __app_attest_next_on_key(_key)
{
    var _s = __app_attest_state();
    struct_remove(_s.busy_keys, _key);
    for (var _i = 0; _i < array_length(_s.waiting); _i++)
    {
        var _w = _s.waiting[_i];
        if (_w.key != _key) continue;
        array_delete(_s.waiting, _i, 1);
        _s.busy_keys[$ _key] = _w.id;
        if (_w.start(_w.done) != "") __app_attest_refused(_w.id, _key); // its answer comes through done, a frame later
        return;
    }
}

/// @ignore Checks shared by the functions that take a key id. Returns "" or what is wrong.
function __app_attest_check_key(_key_id)
{
    if (!is_string(_key_id)) return "the key id must be a string (from app_attest_generate_key)";
    if (_key_id == "" || string_length(_key_id) > 128) return "the key id is empty or longer than 128 characters";
    return "";
}

/// @ignore
function __app_attest_check_callback(_callback)
{
    if (!is_callable(_callback)) throw ("GMAppAttest: the callback must be a function or method");
}

// ------------------------------------------------------------------------------------------------------------- facts

/// Whether App Attest works here: a real iPhone / iPad (iOS 15+) or a Mac (11+) with the Secure Enclave.
/// @returns {Bool}
function app_attest_is_supported()
{
    return app_attest_get_info().supported;
}

/// What this system offers. { supported, platform ("ios", "macos", "windows", "android", "linux", "html5", ...),
/// os_version, simulator, reason (why not supported, "" when it is), extension_version }
/// @returns {Struct}
function app_attest_get_info()
{
    var _s = __app_attest_state();
    if (!is_undefined(_s.info)) return variable_clone(_s.info);
    var _platform = "other";
    if (os_browser != browser_not_a_browser) _platform = "html5";
    else switch (os_type)
    {
        case os_ios: _platform = "ios"; break;
        case os_macosx: _platform = "macos"; break;
        case os_windows: _platform = "windows"; break;
        case os_android: _platform = "android"; break;
        case os_linux: _platform = "linux"; break;
        case os_tvos: _platform = "tvos"; break;
    }
    var _i = { supported: false, platform: _platform, os_version: string(os_version), simulator: false, reason: "", extension_version: APP_ATTEST_VERSION };
    if (__app_attest_native())
    {
        var _n = undefined;
        try { _n = json_parse(__app_attest_native_info()); } catch (_e) { _n = undefined; }
        if (is_struct(_n))
        {
            _i.supported = bool(_n[$ "supported"] ?? false);
            _i.os_version = string(_n[$ "os_version"] ?? _i.os_version);
            _i.simulator = bool(_n[$ "simulator"] ?? false);
            if (!_i.supported)
            {
                if (_i.simulator) _i.reason = "the iOS simulator has no App Attest: use a real iPhone or iPad";
                else if (!bool(_n[$ "framework"] ?? false)) _i.reason = "this OS version has no App Attest (iOS 14 / macOS 11 or newer)";
                else _i.reason = (_platform == "macos") ? "this Mac or this app can't use App Attest (Secure Enclave, signing)" : "this device can't use App Attest";
            }
        }
        else _i.reason = "the native part of GMAppAttest did not answer";
    }
    else if (_platform == "android") _i.reason = "App Attest is Apple's. On Android use Google Play Integrity (YoYo Games' GMEXT-GooglePlayIntegrity)";
    else if (_platform == "ios" || _platform == "macos") _i.reason = "the GMAppAttest extension is not in this build";
    else _i.reason = $"App Attest is Apple's: not available on {_platform}";
    _s.info = _i;
    return variable_clone(_i);
}

// --------------------------------------------------------------------------------------------------------- requests

/// Makes a new key in the Secure Enclave. result.key_id is its id: keep it (app_attest_key_save), there is no way to get
/// it again. One key per player and install; a reinstall loses the key.
/// @param {Function} callback  callback(result)
/// @returns {Real} AppAttestError
function app_attest_generate_key(_callback)
{
    __app_attest_check_callback(_callback);
    return __app_attest_start("generate_key", "", "", _callback, function(_done) { return __app_attest_native_generate_key(_done); });
}

/// Asks Apple to certify the key. client_data: the one-time challenge your server gave you (text). The extension signs
/// SHA-256 of its UTF-8 bytes; the server checks with the same challenge. result.data: the attestation (base64) for your server.
/// Only once per key. ServerUnavailable: try again later with the same key; any other error: make a new key.
/// @param {String} key_id
/// @param {String} client_data
/// @param {Function} callback  callback(result)
/// @returns {Real} AppAttestError
function app_attest_attest_key(_key_id, _client_data, _callback)
{
    return __app_attest_sign("attest_key", _key_id, _client_data, false, _callback);
}

/// Signs a request with the attested key. client_data: the exact text you send to your server (include a fresh challenge
/// from the server in it). result.data: the assertion (base64): send it together with the same text.
/// @param {String} key_id
/// @param {String} client_data
/// @param {Function} callback  callback(result)
/// @returns {Real} AppAttestError
function app_attest_generate_assertion(_key_id, _client_data, _callback)
{
    return __app_attest_sign("generate_assertion", _key_id, _client_data, false, _callback);
}

/// As app_attest_attest_key, but you give the client data hash yourself: base64 of 1 to 1024 bytes (normally a SHA-256).
/// @returns {Real} AppAttestError
function app_attest_attest_key_hash(_key_id, _client_data_hash_base64, _callback)
{
    return __app_attest_sign("attest_key", _key_id, _client_data_hash_base64, true, _callback);
}

/// As app_attest_generate_assertion, but with a client data hash you made yourself (base64 of 1 to 1024 bytes).
/// @returns {Real} AppAttestError
function app_attest_generate_assertion_hash(_key_id, _client_data_hash_base64, _callback)
{
    return __app_attest_sign("generate_assertion", _key_id, _client_data_hash_base64, true, _callback);
}

/// @ignore
function __app_attest_sign(_op, _key_id, _data, _is_hash, _callback)
{
    __app_attest_check_callback(_callback);
    var _key_text = is_string(_key_id) ? _key_id : "";
    var _bad = __app_attest_check_key(_key_id);
    if (_bad == "")
    {
        if (!is_string(_data)) _bad = _is_hash ? "the client data hash must be a base64 string" : "the client data must be a string";
        else if (_data == "") _bad = _is_hash ? "the client data hash is empty" : "the client data is empty: use the challenge from your server";
        else if (!_is_hash && string_byte_length(_data) > APP_ATTEST_MAX_CLIENT_DATA) _bad = "the client data is longer than 1 MiB";
        else if (_is_hash)
        {
            var _n = __app_attest_base64_bytes(_data);
            if (_n < 1 || _n > 1024) _bad = "the client data hash is not base64 of 1 to 1024 bytes";
        }
    }
    if (_bad != "")
    {
        __app_attest_later(_callback, __app_attest_result(_op, AppAttestError.InvalidArgument, _bad, _key_text));
        return __app_attest_fail(AppAttestError.InvalidArgument, _bad);
    }
    var _hash = _is_hash ? _data : "";
    if (!_is_hash && __app_attest_native()) _hash = __app_attest_native_sha256(_data);
    var _ctx = { key: _key_id, hash: _hash, attest: _op == "attest_key" };
    return __app_attest_start(_op, _key_id, _hash, _callback, method(_ctx, function(_done)
    {
        return attest ? __app_attest_native_attest_key(key, hash, _done) : __app_attest_native_generate_assertion(key, hash, _done);
    }));
}

/// Answers every open request at once (next frame) with AppAttestError.Cancelled. Answers of the system that come later
/// are dropped. Use it when the player leaves the screen that asked.
function app_attest_cancel_all()
{
    var _s = __app_attest_state();
    var _names = struct_get_names(_s.open);
    if (__app_attest_native()) __app_attest_native_shutdown(); // the native side drops what is still on its way
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        var _req = _s.open[$ _names[_i]];
        __app_attest_later(_req.callback, __app_attest_result(_req.op, AppAttestError.Cancelled, "cancelled by app_attest_cancel_all", _req.key_id, _req.hash));
    }
    _s.open = {};
    _s.count = 0;
    _s.busy_keys = {};
    _s.waiting = [];
}

/// How many requests wait for an answer of the system
/// @returns {Real}
function app_attest_get_open_requests() { return __app_attest_state().count; }

/// The AppAttestError of the last call that failed (Ok after a call that started well)
function app_attest_get_last_error_code() { return __app_attest_state().last_code; }

/// The text of the last failure ("" after a call that started well)
function app_attest_get_last_error() { return __app_attest_state().last_message; }

function app_attest_get_version() { return APP_ATTEST_VERSION; }

/// The name of an AppAttestError value
function app_attest_error_name(_code)
{
    switch (_code)
    {
        case AppAttestError.Ok: return "Ok";
        case AppAttestError.Unsupported: return "Unsupported";
        case AppAttestError.InvalidArgument: return "InvalidArgument";
        case AppAttestError.InvalidKey: return "InvalidKey";
        case AppAttestError.InvalidInput: return "InvalidInput";
        case AppAttestError.ServerUnavailable: return "ServerUnavailable";
        case AppAttestError.SystemFailure: return "SystemFailure";
        case AppAttestError.Busy: return "Busy";
        case AppAttestError.Cancelled: return "Cancelled";
    }
    return "Unknown";
}

// ----------------------------------------------------------------------------------------------- keeping the key id

#macro APP_ATTEST_KEY_FILE "gmappattest_keys.json"

/// @ignore
function __app_attest_keys_read()
{
    if (!file_exists(APP_ATTEST_KEY_FILE)) return {};
    var _b = buffer_load(APP_ATTEST_KEY_FILE);
    if (_b == -1) return {};
    var _t = buffer_get_size(_b) > 0 ? buffer_read(_b, buffer_text) : "";
    buffer_delete(_b);
    var _d = undefined;
    try { _d = json_parse(_t); } catch (_e) { _d = undefined; }
    return is_struct(_d) ? _d : {};
}

/// @ignore
function __app_attest_keys_write(_d)
{
    var _t = json_stringify(_d);
    var _b = buffer_create(string_byte_length(_t) + 1, buffer_fixed, 1);
    buffer_write(_b, buffer_text, _t);
    buffer_save_ext(_b, APP_ATTEST_KEY_FILE, 0, string_byte_length(_t));
    buffer_delete(_b);
}

/// Keeps a key id in the game's save area (key ids are not secret). name: one per player, e.g. the account id.
/// Also keeps whether your server accepted its attestation (attested), so the game knows to skip step 2.
/// @returns {Bool} true when kept
function app_attest_key_save(_key_id, _attested = false, _name = "default")
{
    if (__app_attest_check_key(_key_id) != "" || !is_string(_name) || _name == "") return false;
    var _d = __app_attest_keys_read();
    _d[$ _name] = { key_id: _key_id, attested: bool(_attested) };
    __app_attest_keys_write(_d);
    return true;
}

/// The kept key id, or "" when there is none
function app_attest_key_load(_name = "default")
{
    var _all = __app_attest_keys_read();
    var _e = _all[$ string(_name)];
    return (is_struct(_e) && is_string(_e[$ "key_id"])) ? _e.key_id : "";
}

/// Whether the kept key was marked as accepted by your server
function app_attest_key_is_attested(_name = "default")
{
    var _all = __app_attest_keys_read();
    var _e = _all[$ string(_name)];
    return is_struct(_e) && bool(_e[$ "attested"] ?? false);
}

/// Forgets the kept key id (after InvalidKey, or when the player logs out). The key itself stays in the Secure Enclave
/// until the app is removed: Apple has no call to delete it.
function app_attest_key_forget(_name = "default")
{
    var _d = __app_attest_keys_read();
    if (!struct_exists(_d, string(_name))) return false;
    struct_remove(_d, string(_name));
    __app_attest_keys_write(_d);
    return true;
}

// ------------------------------------------------------------------------------------------------------------ SHA-256

/// SHA-256 of the UTF-8 text, as base64: the client data hash that app_attest_attest_key and app_attest_generate_assertion
/// sign. Pure GML, the same on every platform (also where App Attest is missing).
/// @returns {String}
function app_attest_sha256_base64(_text)
{
    var _s = string(_text);
    // UTF-8 bytes. buffer_text writes other bytes for characters outside the BMP in HTML5, so text that is not plain
    // ASCII is encoded here from its code points (a UTF-16 surrogate pair counts as one).
    var _u = buffer_create(max(1, string_byte_length(_s)), buffer_grow, 1);
    if (string_byte_length(_s) == string_length(_s)) { if (string_length(_s) > 0) buffer_write(_u, buffer_text, _s); }
    else
    {
        var _n = string_length(_s);
        for (var _i = 1; _i <= _n; _i++)
        {
            var _c = string_ord_at(_s, _i);
            if (_c >= 0xD800 && _c < 0xDC00 && _i < _n)
            {
                var _lo = string_ord_at(_s, _i + 1);
                if (_lo >= 0xDC00 && _lo < 0xE000) { _c = 0x10000 + ((_c - 0xD800) << 10) + (_lo - 0xDC00); _i++; }
            }
            if (_c < 0x80) buffer_write(_u, buffer_u8, _c);
            else if (_c < 0x800) { buffer_write(_u, buffer_u8, 0xC0 | (_c >> 6)); buffer_write(_u, buffer_u8, 0x80 | (_c & 0x3F)); }
            else if (_c < 0x10000) { buffer_write(_u, buffer_u8, 0xE0 | (_c >> 12)); buffer_write(_u, buffer_u8, 0x80 | ((_c >> 6) & 0x3F)); buffer_write(_u, buffer_u8, 0x80 | (_c & 0x3F)); }
            else { buffer_write(_u, buffer_u8, 0xF0 | (_c >> 18)); buffer_write(_u, buffer_u8, 0x80 | ((_c >> 12) & 0x3F)); buffer_write(_u, buffer_u8, 0x80 | ((_c >> 6) & 0x3F)); buffer_write(_u, buffer_u8, 0x80 | (_c & 0x3F)); }
        }
    }
    var _len = buffer_tell(_u);
    var _blocks = ((_len + 9 + 63) div 64);
    var _b = buffer_create(_blocks * 64, buffer_fixed, 1);
    buffer_fill(_b, 0, buffer_u8, 0, _blocks * 64);
    for (var _i = 0; _i < _len; _i++) buffer_poke(_b, _i, buffer_u8, buffer_peek(_u, _i, buffer_u8));
    buffer_delete(_u);
    buffer_poke(_b, _len, buffer_u8, 0x80);
    var _bits = _len * 8;
    for (var _i = 0; _i < 8; _i++) buffer_poke(_b, _blocks * 64 - 1 - _i, buffer_u8, (_bits div power(2, 8 * _i)) mod 256);
    static _k = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
        0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
        0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2];
    var _h = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    var _w = array_create(64, 0);
    var _m = 0xFFFFFFFF;
    for (var _blk = 0; _blk < _blocks; _blk++)
    {
        var _o = _blk * 64;
        for (var _t = 0; _t < 16; _t++)
            _w[_t] = ((buffer_peek(_b, _o + _t * 4, buffer_u8) << 24) | (buffer_peek(_b, _o + _t * 4 + 1, buffer_u8) << 16)
                    | (buffer_peek(_b, _o + _t * 4 + 2, buffer_u8) << 8) | buffer_peek(_b, _o + _t * 4 + 3, buffer_u8)) & _m;
        for (var _t = 16; _t < 64; _t++)
        {
            var _x = _w[_t - 15], _y = _w[_t - 2];
            var _s0 = (((_x >> 7) | (_x << 25)) ^ ((_x >> 18) | (_x << 14)) ^ (_x >> 3)) & _m;
            var _s1 = (((_y >> 17) | (_y << 15)) ^ ((_y >> 19) | (_y << 13)) ^ (_y >> 10)) & _m;
            _w[_t] = (_w[_t - 16] + _s0 + _w[_t - 7] + _s1) & _m;
        }
        var _a = _h[0], _bb = _h[1], _c = _h[2], _d = _h[3], _e = _h[4], _f = _h[5], _g = _h[6], _hh = _h[7];
        for (var _t = 0; _t < 64; _t++)
        {
            var _S1 = (((_e >> 6) | (_e << 26)) ^ ((_e >> 11) | (_e << 21)) ^ ((_e >> 25) | (_e << 7))) & _m;
            var _ch = ((_e & _f) ^ ((~_e) & _m & _g)) & _m;
            var _t1 = (_hh + _S1 + _ch + _k[_t] + _w[_t]) & _m;
            var _S0 = (((_a >> 2) | (_a << 30)) ^ ((_a >> 13) | (_a << 19)) ^ ((_a >> 22) | (_a << 10))) & _m;
            var _maj = ((_a & _bb) ^ (_a & _c) ^ (_bb & _c)) & _m;
            var _t2 = (_S0 + _maj) & _m;
            _hh = _g; _g = _f; _f = _e; _e = (_d + _t1) & _m; _d = _c; _c = _bb; _bb = _a; _a = (_t1 + _t2) & _m;
        }
        _h[0] = (_h[0] + _a) & _m; _h[1] = (_h[1] + _bb) & _m; _h[2] = (_h[2] + _c) & _m; _h[3] = (_h[3] + _d) & _m;
        _h[4] = (_h[4] + _e) & _m; _h[5] = (_h[5] + _f) & _m; _h[6] = (_h[6] + _g) & _m; _h[7] = (_h[7] + _hh) & _m;
    }
    buffer_delete(_b);
    var _out = buffer_create(32, buffer_fixed, 1);
    for (var _i = 0; _i < 8; _i++)
    {
        buffer_write(_out, buffer_u8, (_h[_i] >> 24) & 255);
        buffer_write(_out, buffer_u8, (_h[_i] >> 16) & 255);
        buffer_write(_out, buffer_u8, (_h[_i] >> 8) & 255);
        buffer_write(_out, buffer_u8, _h[_i] & 255);
    }
    var _r = buffer_base64_encode(_out, 0, 32);
    buffer_delete(_out);
    return _r;
}

/// @ignore How many bytes a base64 text holds, or -1 when it is not base64
function __app_attest_base64_bytes(_t, _max_chars = 4000)
{
    var _n = string_length(_t);
    if (_n == 0 || _n mod 4 != 0 || _n > _max_chars) return -1;
    var _pad = 0;
    for (var _i = 1; _i <= _n; _i++)
    {
        var _c = ord(string_char_at(_t, _i));
        var _ok = (_c >= 65 && _c <= 90) || (_c >= 97 && _c <= 122) || (_c >= 48 && _c <= 57) || _c == 43 || _c == 47;
        if (_c == 61) { if (_i < _n - 1) return -1; _pad++; }
        else if (!_ok || _pad > 0) return -1;
    }
    return (_n div 4) * 3 - _pad;
}
