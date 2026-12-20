// the space to draw in: as the window, or as the phone is held now
var _phone = os_browser == browser_not_a_browser && (os_type == os_android || os_type == os_ios);
var _web = os_browser != browser_not_a_browser;
var _ww = max(1, _web ? browser_width : window_get_width());
var _wh = max(1, _web ? browser_height : window_get_height());
if (_web && (window_get_width() != _ww || window_get_height() != _wh)) window_set_size(_ww, _wh);
var _k = min(_ww, _wh) / 720;
var _w = _ww / _k;
var _h = _wh / _k;
if (_phone) display_set_gui_maximise(_k, _k, 0, 0);
else if (display_get_gui_width() != round(_w) || display_get_gui_height() != round(_h)) display_set_gui_size(round(_w), round(_h));
draw_clear(DEMO_BACK);
if (!is_undefined(tests))
{
    demo_text(_w / 2, _h / 2 - 30, $"self-test running: {array_length(tests.list)} checks", 28, DEMO_SOFT, fa_center, _w - 40);
    demo_text(_w / 2, _h / 2 + 10, tests.now_name(), 22, DEMO_SOFT, fa_center, _w - 40);
    exit;
}
var _wide = _w > _h;
var _l = 16 + ((_phone && _wide) ? 80 : 0);
var _t = 12 + ((_phone && !_wide) ? 90 : 0);
var _r = _w - _l;
var _b = _h - 12 - (_phone ? 40 : 0);
var _info = app_attest_get_info();

demo_text(_l, _t, "GMAppAttest", 30);
demo_text(_r, _t + 4, _info.supported ? "App Attest works here" : "App Attest: not here", 22, _info.supported ? DEMO_GOOD : DEMO_BAD, fa_right);
var _y = _t + 48;

var _pw = _wide ? (_r - _l) * 0.5 - 8 : _r - _l;
var _ph = _wide ? _b - _y : (_b - _y) * 0.58;
var _lx = _wide ? _l + _pw + 16 : _l;
var _ly = _wide ? _y : _y + _ph + 12;
var _lw = _wide ? _r - _lx : _pw;
var _lh = _b - _ly;

// the log
demo_card(_lx, _ly, _lw, _lh);
demo_text(_lx + 14, _ly + 8, "Log (newest first)", 20, DEMO_SOFT, fa_left, _lw - 28);
for (var _i = 0; _i < min(array_length(lines), floor((_lh - 44) / 27)); _i++)
    demo_text(_lx + 14, _ly + 38 + _i * 27, lines[_i][0], 20, lines[_i][1], fa_left, _lw - 28);

// the steps
demo_card(_l, _y, _pw, _ph);
var _x = _l + 16;
var _in = _pw - 32;
var _yy = _y + 14;
demo_text(_x, _yy, _info.supported ? "Prove to your server that this is a real copy of the game." : _info.reason, 22, DEMO_SOFT, fa_left, _in);
_yy += 40;
var _can = _info.supported && !busy;
if (demo_button(_x, _yy, _in, 56, "1. Make a key", !busy, key_id == "")) make_key();
_yy += 66;
if (demo_button(_x, _yy, _in, 56, "2. Attest the key (once)", _can && key_id != "" && !attested, key_id != "" && !attested)) attest();
_yy += 66;
if (demo_button(_x, _yy, _in, 56, server == "" ? "3. Sign a request" : "3. Ask the server for a reward", _can && key_id != "", key_id != "" && (attested || server == ""))) sign_request();
_yy += 66;
if (demo_button(_x, _yy, _in, 46, "Forget the key", key_id != "" && !busy, false)) { app_attest_key_forget(); key_id = ""; attested = false; log("Key forgotten", DEMO_SOFT); }
_yy += 60;
demo_text(_x, _yy, "Key: " + ((key_id == "") ? "none" : string_copy(key_id, 1, 22) + "...") + (attested ? "  (accepted)" : ""), 22, DEMO_TEXT, fa_left, _in);
demo_text(_x, _yy + 30, $"Server: {(server == "") ? "none" : server}" + ((coins > 0) ? $"   coins {coins}" : ""), 22, DEMO_SOFT, fa_left, _in);
if (busy) demo_text(_x, _yy + 60, "waiting for Apple / the server...", 22, DEMO_BLUE, fa_left, _in);
