if (keyboard_check_pressed(vk_escape) && os_browser == browser_not_a_browser && os_type != os_ios) game_end();
if (!autotest) exit;

// the self-test: log every check as it comes, then a picture of the demo
if (!is_undefined(tests))
{
    var _done = tests.step();
    for (; logged < array_length(tests.list); logged++)
    {
        var _c = tests.list[logged];
        log_line((_c.pass ? "PASS " : "FAIL ") + _c.name + ((_c.detail != "") ? $"  ({_c.detail})" : ""));
    }
    for (; info_logged < array_length(tests.info); info_logged++) log_line("INFO " + tests.info[info_logged]);
    if (!_done) exit;
    failed = tests.failed();
    total = array_length(tests.list);
    tests = undefined;
    key_id = app_attest_key_load();
    shot = 1;
    shot_timer = 0;
    exit;
}
if (current_time < hold_until) exit;
shot_timer++;
switch (shot)
{
    case 1:
        if (shot_timer == 2) make_key();
        if (shot_timer > 5 && !busy)
        {
            // with a server (GMAPPATTEST_SERVER) and App Attest: the whole round trip through the demo's buttons
            if (server != "" && app_attest_is_supported()) { shot = 2; shot_timer = 0; }
            else { shot = 6; shot_timer = 0; }
        }
        break;
    case 2: attest(); shot = 3; shot_timer = 0; break;
    case 3:
    case 4:
        if (busy && shot_timer < 900) break;
        if (shot == 3) e2e_check("[server] the server checked the attestation and kept the key", attested);
        coins_before = coins;
        sign_request();
        shot++;
        shot_timer = 0;
        break;
    case 5:
        if (busy && shot_timer < 900) break;
        e2e_check("[server] the server trusted two signed requests (+200 coins)", coins == 200, coins);
        shot = 6;
        shot_timer = 0;
        break;
    case 6:
        if (shot_timer == 30)
        {
            if (os_browser == browser_not_a_browser) shot_name = "1_demo";
            else { show_debug_message("GMAPPATTEST SHOT 1_demo"); hold_until = current_time + 3000; }
        }
        if (shot_timer == 50) { shot = 10; shot_timer = 0; }
        break;
    case 10:
        log_line($"checks: {total - failed} passed, {failed} failed, {total} total");
        log_line((failed == 0) ? "done RESULT=PASS" : "done RESULT=FAIL");
        shot = 11;
        shot_timer = 0;
        break;
    case 11:
        if (shot_timer == 10 && os_browser == browser_not_a_browser && os_type != os_ios) game_end();
        if (shot_timer > 10) autotest = false;
        break;
}
