// The demo's screen: the three steps of App Attest as buttons, and a log.
// Everything is drawn in a space whose shorter side is 720; the longer side follows the window or the phone.
// With a server (DEMO_SERVER_URL, or the environment variable GMAPPATTEST_SERVER on desktops) the demo does the whole
// round trip with server/server.mjs: challenge -> attestation -> check, challenge -> assertion -> reward.
// Without one it stops after making the attestation / assertion and shows their size.

#macro DEMO_AUTOTEST false // the Autotest configuration turns it on for phones, which have no environment variables
#macro Autotest:DEMO_AUTOTEST true
#macro DEMO_SERVER_URL ""  // e.g. "https://your-server.example" (server/server.mjs). http:// works on desktops only
#macro DEMO_BACK #f3f5f9
#macro DEMO_CARD #ffffff
#macro DEMO_TEXT #1d2733
#macro DEMO_SOFT #5b6b7d
#macro DEMO_BLUE #1a5fd2
#macro DEMO_GOOD #1b8a4b
#macro DEMO_BAD #c0392b
#macro DEMO_GREY #9aa6b4

/// A text of a fixed height, made smaller when it is too wide
function demo_text(_x, _y, _text, _size, _colour = DEMO_TEXT, _align = fa_left, _max = 100000)
{
    draw_set_halign(_align);
    draw_set_valign(fa_top);
    var _s = _size / string_height("A");
    _s = min(_s, _max / max(1, string_width(_text)));
    draw_text_transformed_colour(_x, _y, _text, _s, _s, 0, _colour, _colour, _colour, _colour, 1);
    draw_set_halign(fa_left);
}

function demo_card(_x, _y, _w, _h, _colour = DEMO_CARD)
{
    draw_set_colour(_colour);
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, 14, 14, false);
    draw_set_colour(c_white);
}

/// A button. Returns true in the frame it is pressed.
function demo_button(_x, _y, _w, _h, _label, _on = true, _strong = true)
{
    demo_card(_x, _y, _w, _h, _on ? (_strong ? DEMO_BLUE : #dfe7f5) : #e3e7ec);
    demo_text(_x + _w / 2, _y + _h / 2 - 12, _label, 24, _on ? (_strong ? c_white : DEMO_BLUE) : DEMO_GREY, fa_center, _w - 16);
    return _on && mouse_check_button_pressed(mb_left) && point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), _x, _y, _x + _w, _y + _h);
}
