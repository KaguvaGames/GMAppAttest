/// The demo of GMAppAttest, and its self-test (-autotest, GMAPPATTEST_AUTOTEST=1, ?autotest=1, or the Autotest configuration)
lines = [];          // the log: [text, colour]
key_id = app_attest_key_load();
attested = app_attest_key_is_attested();
attestation = "";    // the newest attestation (base64)
assertion = "";      // the newest assertion (base64)
busy = false;
server = DEMO_SERVER_URL;
if (server == "" && os_browser == browser_not_a_browser && (os_type == os_windows || os_type == os_macosx || os_type == os_linux))
    server = environment_get_variable("GMAPPATTEST_SERVER");
http_wait = -1;      // the request id of the open HTTP request
http_then = undefined; // function(status, struct) for its answer
coins = 0;

log = function(_text, _colour = DEMO_TEXT)
{
    array_insert(lines, 0, [_text, _colour]);
    if (array_length(lines) > 60) array_resize(lines, 60);
    show_debug_message("[GMAppAttest demo] " + _text);
};
failed_result = function(_r) { log($"{_r.operation}: {app_attest_error_name(_r.error)}. {_r.message}", DEMO_BAD); busy = false; };

/// POST JSON to the server; _then(status, answer struct or undefined)
post = function(_path, _body, _then)
{
    var _h = ds_map_create();
    _h[? "Content-Type"] = "application/json";
    http_wait = http_request(server + _path, "POST", _h, json_stringify(_body));
    ds_map_destroy(_h);
    http_then = _then;
};

// ------------------------------------------------------------------------------------------------------ the three steps
make_key = function()
{
    busy = true;
    var _e = app_attest_generate_key(function(_r)
    {
        busy = false;
        if (!_r.success) { failed_result(_r); return; }
        key_id = _r.key_id;
        attested = false;
        app_attest_key_save(key_id, false);
        log($"New key: {string_copy(key_id, 1, 16)}...", DEMO_GOOD);
    });
    if (_e != AppAttestError.Ok) log($"Make a key: {app_attest_error_name(_e)}", DEMO_SOFT);
};

attest = function()
{
    busy = true;
    var _go = function(_challenge)
    {
        var _e = app_attest_attest_key(key_id, _challenge, method({ challenge: _challenge }, function(_r)
        {
            with (obj_aa_demo)
            {
                if (!_r.success)
                {
                    failed_result(_r);
                    if (_r.error == AppAttestError.InvalidKey) { log("This key can't be used any more: make a new one", DEMO_BAD); app_attest_key_forget(); key_id = ""; }
                    return;
                }
                attestation = _r.data;
                log($"Attestation: {string_length(_r.data)} characters of base64", DEMO_GOOD);
                if (server == "") { busy = false; log("No server set: a game sends it with the key id to its server now", DEMO_SOFT); return; }
                post("/attest", { key_id: key_id, attestation: _r.data, challenge: other.challenge }, function(_status, _a)
                {
                    busy = false;
                    if (_status == 200) { attested = true; app_attest_key_save(key_id, true); log("The server checked the attestation and kept the key", DEMO_GOOD); }
                    else log($"The server refused: {_status} {is_struct(_a) ? (_a[$ "error"] ?? "") : ""}", DEMO_BAD);
                });
            }
        }));
        if (_e != AppAttestError.Ok) log($"Attest: {app_attest_error_name(_e)}", DEMO_SOFT);
    };
    if (server == "") _go("local-demo-challenge-" + string(irandom(999999999)) + string(current_time));
    else post("/challenge", {}, method({ go: _go }, function(_status, _a) { if (_status == 200 && is_struct(_a) && is_string(_a[$ "challenge"])) go(_a.challenge); else with (obj_aa_demo) { busy = false; log($"No challenge from the server ({_status})", DEMO_BAD); } }));
};

sign_request = function()
{
    busy = true;
    var _go = function(_challenge)
    {
        var _text = json_stringify({ challenge: _challenge, action: "daily_reward" });
        var _e = app_attest_generate_assertion(key_id, _text, method({ text: _text }, function(_r)
        {
            with (obj_aa_demo)
            {
                if (!_r.success) { failed_result(_r); return; }
                assertion = _r.data;
                log($"Assertion: {string_length(_r.data)} characters of base64", DEMO_GOOD);
                if (server == "") { busy = false; log("No server set: a game sends it with its request text", DEMO_SOFT); return; }
                post("/assert", { key_id: key_id, client_data: other.text, assertion: _r.data }, function(_status, _a)
                {
                    busy = false;
                    if (_status == 200) { coins += _a[$ "coins"] ?? 0; log($"The server trusted the request: +{_a[$ "coins"] ?? 0} coins", DEMO_GOOD); }
                    else log($"The server refused: {_status} {is_struct(_a) ? (_a[$ "error"] ?? "") : ""}", DEMO_BAD);
                });
            }
        }));
        if (_e != AppAttestError.Ok) log($"Sign: {app_attest_error_name(_e)}", DEMO_SOFT);
    };
    if (server == "") _go("local-demo-challenge-" + string(current_time));
    else post("/challenge", {}, method({ go: _go }, function(_status, _a) { if (_status == 200 && is_struct(_a) && is_string(_a[$ "challenge"])) go(_a.challenge); else with (obj_aa_demo) { busy = false; log($"No challenge from the server ({_status})", DEMO_BAD); } }));
};

// ------------------------------------------------------------------------------------------------------------ self-test
autotest = DEMO_AUTOTEST || environment_get_variable("GMAPPATTEST_AUTOTEST") != "";
for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("autotest", string(parameter_string(_i))) > 0) autotest = true;
tests = undefined;
log_name = "gmappattest_autotest_log.txt";
hold_until = 0;
shot_name = "";
shot = 0;
shot_timer = 0;
failed = 0;
total = 0;
logged = 0;
info_logged = 0;
coins_before = 0;
e2e_check = function(_name, _pass, _detail = "")
{
    total++;
    if (!_pass) failed++;
    log_line((_pass ? "PASS " : "FAIL ") + _name + ((string(_detail) != "") ? $"  ({_detail})" : ""));
};
log_line = function(_line)
{
    show_debug_message("[GMAppAttest autotest] " + _line);
    if (os_browser != browser_not_a_browser) return; // the browser test reads the console
    var _f = file_text_open_append(log_name);
    file_text_write_string(_f, _line);
    file_text_writeln(_f);
    file_text_close(_f);
};
window_set_caption("GMAppAttest demo");
var _info = app_attest_get_info();
log(_info.supported ? "App Attest works here" : _info.reason, _info.supported ? DEMO_GOOD : DEMO_SOFT);
if (key_id != "") log($"Kept key: {string_copy(key_id, 1, 16)}...{attested ? " (accepted by the server)" : ""}", DEMO_SOFT);
log(server == "" ? "No server set (DEMO_SERVER_URL)" : $"Server: {server}", DEMO_SOFT);
if (autotest)
{
    if (file_exists(log_name)) file_delete(log_name);
    log_line($"start GMAppAttest {app_attest_get_version()}, os {os_type} {os_version}, browser {os_browser}, native {__app_attest_native()}, info {json_stringify(_info)}");
    global.aa_log_line = log_line;
    exception_unhandled_handler(function(_e)
    {
        with (obj_aa_demo) if (!is_undefined(tests))
            for (; logged < array_length(tests.list); logged++) log_line((tests.list[logged].pass ? "PASS " : "FAIL ") + tests.list[logged].name + "  " + tests.list[logged].detail);
        global.aa_log_line("FAIL the game stopped: " + string(_e.longMessage));
        global.aa_log_line("done RESULT=FAIL");
        return 1;
    });
    tests = new AppAttestTests();
}
