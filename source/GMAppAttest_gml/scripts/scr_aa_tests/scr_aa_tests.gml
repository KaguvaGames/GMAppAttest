// The self-test: every check of GMAppAttest that a program can do. new AppAttestTests(), then step() once per frame
// until it returns true. list holds { name, pass, detail }, info holds lines of text. Marked in each name:
//   [any]     the same on every platform: arguments, SHA-256, key file, exactly one answer per call
//   [stub]    platforms without App Attest (Windows, Linux, Android, HTML5, macOS/iOS without the extension)
//   [native]  macOS and iOS: the native layer (also where App Attest itself is missing, as in the simulator)
//   [device]  only where App Attest works: a real iPhone / iPad, or a Mac that supports it. Makes a key and uses it.

function AppAttestTests() constructor
{
    list = [];
    info = [];
    steps = [];
    index = -1;
    limit = 0;
    in_call = false;
    answers = {};
    native = __app_attest_native();
    supported = app_attest_is_supported();
    key_id = "";
    challenge = "";
    wait_until = 0;

    static check = function(_name, _pass, _detail = "")
    {
        array_push(list, { name: _name, pass: bool(_pass), detail: string(_detail) });
        return _pass;
    };
    static equal = function(_name, _got, _want)
    {
        var _a = string(_got);
        var _b = string(_want);
        return check(_name, _a == _b, (_a == _b) ? string_copy(_a, 1, 60) : $"got {string_copy(_a, 1, 300)}, want {string_copy(_b, 1, 300)}");
    };
    static note = function(_text) { array_push(info, _text); };
    static failed = function()
    {
        var _n = 0;
        for (var _i = 0; _i < array_length(list); _i++) if (!list[_i].pass) _n++;
        return _n;
    };
    static now_name = function() { return (index >= 0 && index < array_length(steps)) ? steps[index].name : ""; };
    static add = function(_name, _seconds, _run, _until = undefined) { array_push(steps, { name: _name, seconds: _seconds, run: _run, until: _until }); };

    /// A callback that keeps its results under a name, and notes a call that comes inside the request itself
    static answer = function(_name)
    {
        answers[$ _name] = [];
        var _t = self;
        return method({ t: _t, n: _name }, function(_result)
        {
            if (t.in_call) t.check($"{n}: not called inside the request itself", false);
            array_push(t.answers[$ n], _result);
        });
    };
    static answered = function(_name) { return is_undefined(answers[$ _name]) ? 0 : array_length(answers[$ _name]); };
    static first = function(_name) { return (answered(_name) > 0) ? answers[$ _name][0] : { success: false, error: -999, message: "no answer", data: "", key_id: "", client_data_hash: "", operation: "" }; };
    /// One answer, with this error, and the same fields as always
    static one = function(_name, _error)
    {
        var _r = first(_name);
        var _fields = is_struct(_r) && struct_exists(_r, "success") && struct_exists(_r, "operation") && struct_exists(_r, "data")
            && struct_exists(_r, "client_data_hash") && struct_exists(_r, "platform_code") && struct_exists(_r, "platform_domain");
        check($"{_name}: exactly one answer", answered(_name) == 1, answered(_name));
        check($"{_name}: all fields", _fields);
        return equal($"{_name}: {app_attest_error_name(_error)}", app_attest_error_name(_r.error), app_attest_error_name(_error));
    };

    static step = function()
    {
        if (index >= 0 && index < array_length(steps))
        {
            var _s = steps[index];
            if (!is_undefined(_s.until) && !_s.until())
            {
                if (current_time < limit) return false;
                check(_s.name + ": in time", false, $"waited {_s.seconds} s");
            }
        }
        index++;
        if (index >= array_length(steps)) return true;
        limit = current_time + steps[index].seconds * 1000;
        in_call = true;
        steps[index].run();
        in_call = false;
        return false;
    };

    // -------------------------------------------------------------------------------------------------------- [any]
    static sha_checks = function()
    {
        var _v = [
            ["", "47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU="], ["abc", "ungWv48Bz+pBQUDeXa4iI7ADYaOWF3qctBD/YfIAFa0="],
            [string_repeat("a", 55), "n0OQ+NMMLdkuyfCVtl4rmumwqSWlJY4kHJ8ekQ9zQxg="], [string_repeat("a", 56), "s1Q5pKxvCUi21vnjxq8PX1kM4g8b3nCQ73lwaG7Gc4o="],
            [string_repeat("a", 63), "fT50oF19sVvOStnsBljqmOPwbu7PFrTG//LaRX3cLzQ="], [string_repeat("a", 64), "/+BU/nrgy23GXDr5th1SCfQ5hR20PQulmXM33xVGaOs="],
            [string_repeat("a", 65), "Y1NhxIu56rFBmOduqKt/GkFoXWrWKqkUbTAdTxfrCuA="], [string_repeat("x", 1000), "RPg1RJSlugO6F5Ko0+nFNMR6kYGYD956P0SwbvKufH8="],
            ["Zoë 😀 日本", "JCl5/OhN+63fj9L8+znwbypr4ZUHQBRuPf9K3hcf33k="], ["example_server_challenge", "vyU6rKENwCz3ilXsxSD9SNeZr49I/M8uSo1oy273vhg="]];
        for (var _i = 0; _i < array_length(_v); _i++)
        {
            var _name = (string_length(_v[_i][0]) > 20) ? $"{string_length(_v[_i][0])} characters" : $"\"{_v[_i][0]}\"";
            equal($"[any] SHA-256 of {_name}", app_attest_sha256_base64(_v[_i][0]), _v[_i][1]);
            if (native) equal($"[native] the native SHA-256 of {_name} is the same", __app_attest_native_sha256(_v[_i][0]), _v[_i][1]);
        }
        var _t = get_timer();
        app_attest_sha256_base64(string_repeat("q", 4096));
        note($"GML SHA-256 of 4 KB: {(get_timer() - _t) / 1000} ms");
        equal("[any] base64 size: 32 bytes", __app_attest_base64_bytes("47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU="), 32);
        equal("[any] base64 size: not base64", __app_attest_base64_bytes("abc$"), -1);
        equal("[any] base64 size: = inside", __app_attest_base64_bytes("ab=c"), -1);
        equal("[any] base64 size: wrong length", __app_attest_base64_bytes("abcde"), -1);
        equal("[any] base64 size: 1 byte", __app_attest_base64_bytes("YQ=="), 1);
    };

    static info_checks = function()
    {
        var _i = app_attest_get_info();
        note($"info: {json_stringify(_i)}");
        check("[any] info has its fields", is_struct(_i) && is_bool(_i.supported) && is_string(_i.platform) && is_string(_i.reason) && _i.extension_version == APP_ATTEST_VERSION);
        equal("[any] is_supported is info.supported", app_attest_is_supported(), _i.supported);
        check("[any] a reason when not supported, none when supported", _i.supported == (_i.reason == ""), _i.reason);
        _i.supported = !_i.supported;
        check("[any] info is a copy", app_attest_get_info().supported != _i.supported);
        equal("[any] version", app_attest_get_version(), "1.0.0");
        equal("[any] error names", app_attest_error_name(AppAttestError.ServerUnavailable) + app_attest_error_name(-1234), "ServerUnavailableUnknown");
        if (!native) check("[stub] not supported here", !app_attest_is_supported());
        if (native && _i.simulator) check("[native] the simulator says not supported", !app_attest_is_supported());
        if (os_type == os_android && os_browser == browser_not_a_browser) check("[stub] Android points to Play Integrity", string_pos("Play Integrity", _i.reason) > 0, _i.reason);
    };

    static wrong_arguments = function()
    {
        var _BAD = AppAttestError.InvalidArgument;
        equal("[any] attest: key id not a string", app_attest_attest_key(5, "challenge", answer("bad_key_type")), _BAD);
        equal("[any] attest: empty key id", app_attest_attest_key("", "challenge", answer("bad_key_empty")), _BAD);
        equal("[any] attest: key id of 129 characters", app_attest_attest_key(string_repeat("A", 129), "challenge", answer("bad_key_long")), _BAD);
        equal("[any] attest: empty client data", app_attest_attest_key("AAAA", "", answer("bad_data_empty")), _BAD);
        equal("[any] assertion: client data not a string", app_attest_generate_assertion("AAAA", 12, answer("bad_data_type")), _BAD);
        equal("[any] assertion: client data over 1 MiB", app_attest_generate_assertion("AAAA", string_repeat("z", 1048577), answer("bad_data_long")), _BAD);
        equal("[any] hash: not base64", app_attest_attest_key_hash("AAAA", "not base64!", answer("bad_hash")), _BAD);
        equal("[any] hash: over 1024 bytes", app_attest_generate_assertion_hash("AAAA", __app_attest_b64_of(1025), answer("bad_hash_long")), _BAD);
        check("[any] the last error says what was wrong", string_pos("1024", app_attest_get_last_error()) > 0 && app_attest_get_last_error_code() == _BAD, app_attest_get_last_error());
        var _thrown = 0;
        try { app_attest_generate_key("no"); } catch (_e) { _thrown++; }
        try { app_attest_attest_key("AAAA", "c", undefined); } catch (_e) { _thrown++; }
        try { app_attest_generate_assertion("AAAA", "c", {}); } catch (_e) { _thrown++; }
        equal("[any] a callback that is no function throws", _thrown, 3);
        equal("[any] nothing was opened for wrong calls", app_attest_get_open_requests(), 0);
    };
    static wrong_answers = function()
    {
        var _names = ["bad_key_type", "bad_key_empty", "bad_key_long", "bad_data_empty", "bad_data_type", "bad_data_long", "bad_hash", "bad_hash_long"];
        for (var _i = 0; _i < array_length(_names); _i++) one(_names[_i], AppAttestError.InvalidArgument);
        equal("[any] the answer keeps the key id", first("bad_key_long").key_id, string_repeat("A", 129));
    };

    static key_file_checks = function()
    {
        var _before = file_exists(APP_ATTEST_KEY_FILE) ? "kept" : "";
        if (_before != "") file_rename(APP_ATTEST_KEY_FILE, APP_ATTEST_KEY_FILE + ".bak");
        equal("[any] key file: nothing kept", app_attest_key_load(), "");
        check("[any] key file: save", app_attest_key_save("zgSY9YSD+7TaDXssY6WlOPVS1K3Lmk+pFhlcSWE+ZV0="));
        equal("[any] key file: load", app_attest_key_load(), "zgSY9YSD+7TaDXssY6WlOPVS1K3Lmk+pFhlcSWE+ZV0=");
        check("[any] key file: not attested yet", !app_attest_key_is_attested());
        check("[any] key file: second player", app_attest_key_save("BBBB", true, "player 2"));
        check("[any] key file: both kept", app_attest_key_load() != "" && app_attest_key_load("player 2") == "BBBB" && app_attest_key_is_attested("player 2"));
        check("[any] key file: refuses a bad key id or name", !app_attest_key_save("") && !app_attest_key_save(5) && !app_attest_key_save("AAAA", false, ""));
        check("[any] key file: forget", app_attest_key_forget() && app_attest_key_load() == "" && app_attest_key_load("player 2") == "BBBB" && !app_attest_key_forget());
        var _f = file_text_open_write(APP_ATTEST_KEY_FILE); file_text_write_string(_f, "{broken"); file_text_close(_f);
        equal("[any] key file: a broken file reads as empty", app_attest_key_load("player 2"), "");
        check("[any] key file: and can be written again", app_attest_key_save("CCCC") && app_attest_key_load() == "CCCC");
        file_delete(APP_ATTEST_KEY_FILE);
        if (_before != "") file_rename(APP_ATTEST_KEY_FILE + ".bak", APP_ATTEST_KEY_FILE);
    };

    // ----------------------------------------------------------------------------------------- [stub] and [native]
    static unsupported_calls = function(_mark)
    {
        var _U = AppAttestError.Unsupported;
        equal(_mark + " generate key: Unsupported", app_attest_generate_key(answer("u_gen")), _U);
        equal(_mark + " attest: Unsupported", app_attest_attest_key("zgSY9YSD+7TaDXssY6WlOPVS1K3Lmk+pFhlcSWE+ZV0=", "challenge-1234567890", answer("u_att")), _U);
        equal(_mark + " assertion: Unsupported", app_attest_generate_assertion("zgSY9YSD+7TaDXssY6WlOPVS1K3Lmk+pFhlcSWE+ZV0=", "{\"challenge\":\"x\"}", answer("u_asr")), _U);
        equal(_mark + " attest with a hash: Unsupported", app_attest_attest_key_hash("AAAA", "47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=", answer("u_hash")), _U);
        check(_mark + " no answer inside the call", answered("u_gen") + answered("u_att") + answered("u_asr") + answered("u_hash") == 0);
        equal(_mark + " nothing stays open", app_attest_get_open_requests(), 0);
    };
    static unsupported_answers = function(_mark)
    {
        one("u_gen", AppAttestError.Unsupported);
        one("u_att", AppAttestError.Unsupported);
        one("u_asr", AppAttestError.Unsupported);
        one("u_hash", AppAttestError.Unsupported);
        equal(_mark + " the answer names the operation", first("u_att").operation + " " + first("u_asr").operation, "attest_key generate_assertion");
        if (native) equal("[native] the answer carries SHA-256 of the client data", first("u_att").client_data_hash, app_attest_sha256_base64("challenge-1234567890"));
    };

    // ---------------------------------------------------------------------------------------------------- [device]
    static device_key = function() { key_id = ""; app_attest_generate_key(answer("d_gen")); };
    static device_key_check = function()
    {
        var _r = first("d_gen");
        check("[device] generate key: success", _r.success, _r.message);
        check("[device] the key id is base64 of 32 bytes", __app_attest_base64_bytes(_r.key_id) == 32, _r.key_id);
        key_id = _r.key_id;
        note($"key id {key_id}");
    };
    static device_attest = function()
    {
        challenge = "gmappattest-selftest-challenge-" + string(current_time);
        app_attest_attest_key(key_id, challenge, answer("d_att"));
        app_attest_generate_key(answer("d_gen2"));
        check("[device] two requests open", app_attest_get_open_requests() == 2, app_attest_get_open_requests());
    };
    static device_attest_check = function()
    {
        var _r = first("d_att");
        if (!_r.success && _r.error == AppAttestError.ServerUnavailable) { note("attestation: Apple's server could not be reached (no network?)"); check("[device] attest: answered", true); return; }
        check("[device] attest: success", _r.success, _r.message);
        var _n = __app_attest_base64_bytes(_r.data, 40000);
        check("[device] the attestation is a few KB of base64", _n > 1000 && _n < 20000, _n);
        check("[device] it starts like Apple's CBOR map (o2Nm = {fmt...)", string_copy(_r.data, 1, 4) == "o2Nm", string_copy(_r.data, 1, 20));
        check("[device] a second key is another key", first("d_gen2").success && first("d_gen2").key_id != key_id);
        note($"attestation {string_length(_r.data)} characters");
    };
    static device_assert = function()
    {
        app_attest_generate_assertion(key_id, "{\"challenge\":\"abc\",\"action\":\"selftest\"}", answer("d_asr"));
        app_attest_generate_assertion("AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=", "x", answer("d_asr_unknown"));
    };
    static device_assert2 = function() { app_attest_generate_assertion(key_id, "{\"challenge\":\"abd\",\"action\":\"selftest\"}", answer("d_asr2")); };
    static device_attest_again = function() { app_attest_attest_key(key_id, "second attestation of the same key", answer("d_att_again")); };
    /// Three requests on one key at the same time: they take turns, so all succeed
    static device_overlap = function()
    {
        app_attest_generate_assertion(key_id, "overlap 1", answer("d_par1"));
        app_attest_generate_assertion(key_id, "overlap 2", answer("d_par2"));
        app_attest_generate_assertion(key_id, "overlap 3", answer("d_par3"));
        check("[device] three at once: all open", app_attest_get_open_requests() == 3, app_attest_get_open_requests());
    };
    static device_cancel_queue = function()
    {
        for (var _i = 1; _i <= 3; _i++) app_attest_generate_assertion(key_id, $"cancel {_i}", answer($"d_cq{_i}"));
        app_attest_cancel_all();
        equal("[device] cancel with requests waiting on a key: nothing open", app_attest_get_open_requests(), 0);
    };
    static device_cancel_queue_check = function()
    {
        var _ok = true;
        for (var _i = 1; _i <= 3; _i++) if (answered($"d_cq{_i}") != 1 || first($"d_cq{_i}").error != AppAttestError.Cancelled) _ok = false;
        check("[device] cancel with requests waiting on a key: each Cancelled once", _ok);
        app_attest_generate_assertion(key_id, "after cancel", answer("d_after"));
    };
    static device_overlap_check = function()
    {
        for (var _i = 1; _i <= 3; _i++)
        {
            var _a = first($"d_par{_i}");
            check($"[device] three at once: number {_i} succeeds", answered($"d_par{_i}") == 1 && _a.success, _a.message);
        }
    };
    static device_assert_check = function()
    {
        var _r = first("d_asr");
        check("[device] assertion: success", _r.success, _r.message);
        var _n = __app_attest_base64_bytes(_r.data);
        check("[device] the assertion is a short CBOR map", _n > 60 && _n < 1000, _n);
        check("[device] a second assertion differs", first("d_asr2").success && first("d_asr2").data != _r.data, first("d_asr2").message);
        check("[device] unknown key: refused", !first("d_asr_unknown").success, app_attest_error_name(first("d_asr_unknown").error) + " " + first("d_asr_unknown").message);
        note($"unknown key: {app_attest_error_name(first("d_asr_unknown").error)} {first("d_asr_unknown").platform_domain} {first("d_asr_unknown").platform_code}");
        note($"second attestation of a key: {app_attest_error_name(first("d_att_again").error)} {first("d_att_again").message}");
        // For server/check_log.mjs: the server check verifies what this device made
        note("VERIFY " + json_stringify({ key_id: key_id, challenge: challenge, attestation: first("d_att").data,
            client_data: "{\"challenge\":\"abc\",\"action\":\"selftest\"}", assertion: _r.data,
            client_data2: "{\"challenge\":\"abd\",\"action\":\"selftest\"}", assertion2: first("d_asr2").data, platform: app_attest_get_info().platform }));
    };

    // ----------------------------------------------------------------------------------------------- [native] more
    static cancel_start = function()
    {
        // on a device a real request; elsewhere the native layer refuses it, so cancel is tested on open requests only there
        app_attest_generate_key(answer("c_gen"));
        app_attest_generate_key(answer("c_gen2"));
        app_attest_cancel_all();
        equal("[any] cancel: nothing open", app_attest_get_open_requests(), 0);
    };
    static cancel_check = function()
    {
        check("[any] cancel: one answer each", answered("c_gen") == 1 && answered("c_gen2") == 1, $"{answered("c_gen")} {answered("c_gen2")}");
        if (supported) equal("[device] cancel: Cancelled", app_attest_error_name(first("c_gen").error), "Cancelled");
    };
    static busy_start = function()
    {
        for (var _i = 0; _i < APP_ATTEST_MAX_OPEN + 3; _i++) app_attest_generate_key(answer($"b{_i}"));
    };
    static busy_check = function()
    {
        var _ok = true, _busy = 0;
        for (var _i = 0; _i < APP_ATTEST_MAX_OPEN + 3; _i++)
        {
            if (answered($"b{_i}") != 1) _ok = false;
            else if (first($"b{_i}").error == AppAttestError.Busy) _busy++;
        }
        check("[any] 35 requests at once: one answer each", _ok);
        if (supported) equal("[device] 35 requests at once: 3 Busy", _busy, 3);
    };

    // -------------------------------------------------------------------------------------------------- the order

    var _me = self;   // inside a struct literal, self is that new struct
    add("[any] info", 1, function() { info_checks(); });
    add("[any] SHA-256", 1, function() { sha_checks(); });
    add("[any] key file", 1, function() { key_file_checks(); });
    add("[any] wrong arguments", 5, function() { wrong_arguments(); }, method({ t: _me, n: ["bad_key_type", "bad_key_empty", "bad_key_long", "bad_data_empty", "bad_data_type", "bad_data_long", "bad_hash", "bad_hash_long"] }, __app_attest_test_all_answered));
    add("[any] wrong arguments: answers", 1, function() { wrong_answers(); });
    if (!supported)
    {
        var _mark = native ? "[native]" : "[stub]";
        add(_mark + " unsupported", 5, method({ t: _me, m: _mark }, function() { t.unsupported_calls(m); }), method({ t: _me, n: ["u_gen", "u_att", "u_asr", "u_hash"] }, __app_attest_test_all_answered));
        add(_mark + " unsupported: answers", 1, method({ t: _me, m: _mark }, function() { t.unsupported_answers(m); }));
    }
    else
    {
        add("[device] generate key", 20, function() { device_key(); }, method({ t: _me, n: ["d_gen"] }, __app_attest_test_all_answered));
        add("[device] generate key: result", 1, function() { device_key_check(); });
        add("[device] attest", 60, function() { device_attest(); }, method({ t: _me, n: ["d_att", "d_gen2"] }, __app_attest_test_all_answered));
        add("[device] attest: result", 1, function() { device_attest_check(); });
        add("[device] assertions", 30, function() { device_assert(); }, method({ t: _me, n: ["d_asr", "d_asr_unknown"] }, __app_attest_test_all_answered));
        add("[device] second assertion", 30, function() { device_assert2(); }, method({ t: _me, n: ["d_asr2"] }, __app_attest_test_all_answered));
        add("[device] attest a key again", 60, function() { device_attest_again(); }, method({ t: _me, n: ["d_att_again"] }, __app_attest_test_all_answered));
        add("[device] assertions: result", 1, function() { device_assert_check(); });
        add("[device] three at once", 30, function() { device_overlap(); }, method({ t: _me, n: ["d_par1", "d_par2", "d_par3"] }, __app_attest_test_all_answered));
        add("[device] three at once: result", 1, function() { device_overlap_check(); });
        add("[device] cancel waiting", 5, function() { device_cancel_queue(); }, method({ t: _me, n: ["d_cq1", "d_cq2", "d_cq3"] }, __app_attest_test_all_answered));
        add("[device] cancel waiting: let the system finish", 4, function() { wait_until = current_time + 2000; }, function() { return current_time > wait_until; });
        add("[device] cancel waiting: result", 30, function() { device_cancel_queue_check(); }, method({ t: _me, n: ["d_after"] }, __app_attest_test_all_answered));
        add("[device] the key works after cancel", 1, function() { check("[device] the key works after cancel", first("d_after").success, first("d_after").message); });
    }
    add("[any] cancel", 5, function() { cancel_start(); }, method({ t: _me, n: ["c_gen", "c_gen2"] }, __app_attest_test_all_answered));
    add("[any] cancel: no late answers", 4, function() { wait_until = current_time + 1500; }, function() { return current_time > wait_until; });
    add("[any] cancel: result", 1, function() { cancel_check(); });
    add("[any] busy", 60, function() { busy_start(); }, method({ t: _me }, function() { for (var _i = 0; _i < APP_ATTEST_MAX_OPEN + 3; _i++) { var _a = t.answers[$ $"b{_i}"]; if (!is_array(_a) || array_length(_a) == 0) return false; } return true; }));
    add("[any] busy: result", 1, function() { busy_check(); });
    add("[any] nothing open at the end", 1, function() { equal("[any] nothing open at the end", app_attest_get_open_requests(), 0); });
}

/// @ignore Bound to { t: the tests, n: names }: true once every name has its answer
function __app_attest_test_all_answered()
{
    for (var _i = 0; _i < array_length(n); _i++)
    {
        var _a = t.answers[$ n[_i]];
        if (!is_array(_a) || array_length(_a) == 0) return false;
    }
    return true;
}

/// @ignore base64 of n zero bytes (for the tests)
function __app_attest_b64_of(_n)
{
    var _b = buffer_create(_n, buffer_fixed, 1);
    buffer_fill(_b, 0, buffer_u8, 0, _n);
    var _r = buffer_base64_encode(_b, 0, _n);
    buffer_delete(_b);
    return _r;
}
