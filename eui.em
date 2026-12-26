// eui.em - an immediate-mode UI kit for enma scripts (Perception PCX), after Esia Cipher.
//
// Self-contained: it only uses render::*, key_down, get_mouse_pos, get_scroll_delta and now_us.
// No process access, no memory access, no network.
//
// Use it from your own script (includes are resolved from the scripts folder):
//
//   #include "eui/eui.em"
//
//   void draw(int64 widget) {
//       eui::begin_frame();
//       if (eui::begin_host_hub("My tool")) {
//           if (eui::hub_tab("General", "settings", "What this page is for")) {
//               eui::group("Display");
//               eui::row("Vertical sync", "Frames wait for the display's refresh.");
//               eui::toggle("##vsync", vsync);
//               eui::row("Scale", "");
//               eui::slider_float("##scale", scale, 0.5, 2.0, 2);
//           }
//       }
//       eui::end_hub();
//       eui::end_frame();
//   }
//
//   int64 main() {
//       eui::theme_cipher(0);
//       return eui::host_create("My tool", 920, 640, reinterpret_cast<int64>(draw)) ? 1 : 0;
//   }
//   int64 unload() { eui::host_destroy(); return 0; }
//
// host_create() registers the window in the PCX menu's taskbar and follows the menu's
// visibility. For a plain window in a routine of your own use begin_window() / end_window().
// eui_demo.em shows every widget.
//
// Widget identity comes from the label, scoped to the window and page. Use "Label##suffix"
// to give two widgets the same visible text but different ids, "##name" for no visible label,
// and "Label###name" to keep the id while the visible label changes.
//
// Widgets: button / button_kind / small_button / icon_button, toggle, checkbox /
// checkbox_flags / radio, selectable, slider_float / slider_int / vslider_float,
// drag_float / drag_int, progress_bar / spinner, text_input / text_input_ex / text_multiline,
// input_float / input_int, combo, segmented, pill_tabs, header, tree_node, keybind,
// color_edit / color_picker / color_button, list_box, begin_table, plot_lines / plot_bars,
// context menus (begin_context_menu), modal dialogs (begin_modal), notifications (notify),
// a watermark, tooltips.
// Layout: group(), row() + a control, same_line(), next_width(), begin_disabled().
//
// Call eui::shutdown() from unload() (host_destroy() does it for you): it releases the
// shader painter's GPU objects and the icons' textures.
//
// Known limits: overlapping windows do not occlude each other's input; text input is ASCII
// only (polled from virtual keys) and the multi-line field types at its end only; one font
// weight; no glass materials.
//
// MIT license - see LICENSE. Layout, metrics, themes and motion follow Esia Cipher (MIT);
// the icons are Lucide's (ISC) - see THIRD_PARTY.md.

namespace eui {

// ----------------------------------------------------------------------------
// Theme
// ----------------------------------------------------------------------------

struct Theme {
    color window_bg, title_bg, widget_bg, widget_hover, border;
    color text, text_muted, accent, accent_text;
    color sidebar, accent2;         // the hub's sidebar; a second hue for gradients and the mark
    color surface, raised;          // cards and fields; menus, popups and dialogs
    color success, warning, danger, info;
    bool dark = true;
    float64 window_rounding = 8.0;  // a window's corners (controls use rounding)
    float64 rounding = 6.0;
    float64 padding = 12.0;
    float64 gap = 8.0;
    float64 row_height = 28.0;
    float64 title_height = 34.0;
    float64 font_px = 15.0;
};

Theme theme;
bool theme_chosen = false;

color hex_color(uint64 v) {
    return color(static_cast<uint8>((v >> 16) & 255), static_cast<uint8>((v >> 8) & 255), static_cast<uint8>(v & 255), 255);
}

// Status colors, tuned per light / dark so they read on either (Cipher's).
void theme_status() {
    theme.success = hex_color(theme.dark ? 0x3DD68C : 0x0E9F5E);
    theme.warning = hex_color(theme.dark ? 0xF5B83D : 0xC27C00);
    theme.danger = hex_color(theme.dark ? 0xFF5D6C : 0xD62839);
    theme.info = hex_color(theme.dark ? 0x5BA8FF : 0x1F6FEB);
}

void theme_dark() {
    theme_chosen = true;
    theme.sidebar = color(18, 20, 24, 255);
    theme.accent2 = color(125, 211, 252, 255);
    theme.window_bg = color(24, 26, 31, 245);
    theme.title_bg = color(32, 35, 42, 255);
    theme.widget_bg = color(42, 46, 55, 255);
    theme.widget_hover = color(54, 59, 70, 255);
    theme.border = color(64, 70, 83, 255);
    theme.text = color(232, 235, 241, 255);
    theme.text_muted = color(150, 157, 171, 255);
    theme.accent = color(96, 165, 250, 255);
    theme.accent_text = color(12, 18, 28, 255);
    theme.surface = color(33, 36, 43, 255);
    theme.raised = color(38, 42, 50, 255);
    theme.dark = true;
    theme_status();
}

void theme_light() {
    theme_chosen = true;
    theme.sidebar = color(236, 238, 242, 255);
    theme.accent2 = color(14, 116, 144, 255);
    theme.window_bg = color(246, 247, 249, 250);
    theme.title_bg = color(234, 236, 240, 255);
    theme.widget_bg = color(224, 227, 233, 255);
    theme.widget_hover = color(210, 214, 222, 255);
    theme.border = color(190, 195, 205, 255);
    theme.text = color(28, 31, 38, 255);
    theme.text_muted = color(104, 111, 125, 255);
    theme.accent = color(37, 99, 235, 255);
    theme.accent_text = color(255, 255, 255, 255);
    theme.surface = color(238, 240, 244, 255);
    theme.raised = color(255, 255, 255, 255);
    theme.dark = false;
    theme_status();
}

// Esia Cipher's eight themes: canvas, sidebar, surface, raised, ink, accent, accent ink, accent 2.
const int64 THEME_COUNT = 8;
const std::string THEME_NAMES[8] = {"Graphite", "Porcelain", "Matrix", "Neon", "Amber", "Glacier", "Crimson", "Aurora"};
const uint64 THEME_HEX[64] = {
    0x212121, 0x171717, 0x2A2A2A, 0x2F2F2F, 0xECECEC, 0xECECEC, 0x0D0D0D, 0x8AB4FF,
    0xFFFFFF, 0xF9F9F9, 0xF3F3F3, 0xFFFFFF, 0x0D0D0D, 0x0D0D0D, 0xFFFFFF, 0x3E63DD,
    0x07110B, 0x050C08, 0x0C1A12, 0x102219, 0xD8FFE5, 0x00F06A, 0x00160A, 0x7DFFB3,
    0x0E0A16, 0x0A0711, 0x171126, 0x1D152E, 0xF3EBFF, 0xFF3FD8, 0x1C0018, 0x2EE6FF,
    0x120D05, 0x0D0903, 0x1C150A, 0x231A0C, 0xFFEBC2, 0xFFB000, 0x1A1000, 0xFF6A3D,
    0x0B1220, 0x080E19, 0x111B2D, 0x162236, 0xE6F0FF, 0x5AA9FF, 0x001326, 0x7CF5FF,
    0x140A0B, 0x0E0607, 0x1E1012, 0x251416, 0xFFE8EA, 0xFF3B55, 0x1A0005, 0xFF9F43,
    0x0F0D1A, 0x0B0914, 0x171428, 0x1D1932, 0xEEEAFF, 0x9D7BFF, 0x0D0620, 0x3EE6C1
};

color theme_blend(color a, color b, float64 t) {
    return color(static_cast<uint8>(a.r + (static_cast<float64>(b.r) - a.r) * t + 0.5),
                 static_cast<uint8>(a.g + (static_cast<float64>(b.g) - a.g) * t + 0.5),
                 static_cast<uint8>(a.b + (static_cast<float64>(b.b) - a.b) * t + 0.5), 255);
}

// One of Cipher's themes (0..7, see THEME_NAMES), with Cipher's metrics. Its layers from back to
// front: canvas (the window) < sidebar < surface (cards, fields) < raised (menus, popups, dialogs).
// Text and lines are the ink at fixed strengths: 0.92 primary, 0.64 secondary, 0.10 hairlines.
void theme_cipher(int64 index) {
    if (index < 0 || index >= THEME_COUNT) index = 0;
    theme_chosen = true;
    uint64 at = static_cast<uint64>(index) * 8;
    color canvas = hex_color(THEME_HEX[at]), surface = hex_color(THEME_HEX[at + 2]), raised = hex_color(THEME_HEX[at + 3]);
    color ink = hex_color(THEME_HEX[at + 4]);
    theme.window_bg = canvas;
    theme.title_bg = canvas;
    theme.sidebar = hex_color(THEME_HEX[at + 1]);
    theme.surface = surface;
    theme.raised = raised;
    theme.dark = index != 1;  // Porcelain is the light one
    theme_status();
    theme.widget_bg = theme_blend(raised, ink, 0.04);
    theme.widget_hover = theme_blend(raised, ink, 0.12);
    theme.border = theme_blend(canvas, ink, 0.10);
    theme.text = theme_blend(canvas, ink, 0.92);
    theme.text_muted = theme_blend(canvas, ink, 0.64);
    theme.accent = hex_color(THEME_HEX[at + 5]);
    theme.accent_text = hex_color(THEME_HEX[at + 6]);
    theme.accent2 = hex_color(THEME_HEX[at + 7]);
    theme.rounding = 12.0;
    theme.window_rounding = 24.0;
    theme.padding = 12.0;
    theme.gap = 8.0;
    theme.row_height = 30.0;
    theme.title_height = 48.0;
    theme.font_px = 15.5;
}

// ----------------------------------------------------------------------------
// Frame / input state
// ----------------------------------------------------------------------------

const uint64 SALT_VEL = 0xe726d6c39e2df556ULL, SALT_GROUP = 0x61240e936de4ec01ULL, SALT_SHOWN = 0x701f5c4b401f5cf5ULL, SALT_IND = 0xfb965de95e398c02ULL;
const uint64 GOLDEN = 0x9e3779b97f4a7c15ULL;
const uint64 SALT_X = 0x01ce58482ccba472ULL, SALT_Y = 0xe55c6c8e4702794bULL, SALT_SCROLL = 0x8b303251829d3cb1ULL, SALT_ANIM = 0x4d7eff78b11e75afULL,
             SALT_OPEN = 0xd89473f7828e56adULL, SALT_CONTENT = 0xf06ce9d594670f71ULL;

int64 font = 0;
bool themed = false;

vec2 mouse;
bool mouse_down = false, mouse_was_down = false, mouse_pressed = false, mouse_released = false;
float64 scroll_delta = 0.0, dt = 0.016;
uint64 now = 0, last_frame = 0;

uint64 active_id = 0;   // widget holding the mouse button
uint64 focus_id = 0;    // text input with keyboard focus
uint64 listen_id = 0;   // keybind waiting for a key
bool input_blocked = false;  // a popup or a dialog is covering the widgets underneath
bool disabled = false;       // between begin_disabled() and end_disabled()
uint64 modal_id = 0;         // the open modal dialog
int64 overlay_routine_id = -1;  // the routine that draws notifications and the watermark (overlay_start)
uint64 overlay_last = 0;
bool right_down = false, right_was_down = false, right_pressed = false, mouse_double = false;
uint64 last_press = 0;
float64 mouse_dx = 0.0, last_mouse_x = 0.0;
float64 last_x = 0, last_y = 0, last_w = 0, last_h = 0;  // the last inline item
bool same_pending = false;
float64 same_gap = 8.0;

// The clock every animation runs on.
float64 time_scale = 1.0, clock_s = 0.0, real_dt = 0.016;
bool paused = false, step_pending = false;

bool keys_polling = false;
bool key_prev[256], key_edge[256];

std::unordered_map<uint64, float64> store;

// A row() leaves its control slot pending; the next widget takes it instead of a full-width row.
bool row_pending = false;
float64 row_slot_x = 0, row_slot_w = 0, row_slot_cy = 0;
int64 row_index = 0;

// current window
uint64 win_id = 0;
float64 win_x = 0, win_y = 0, win_w = 0, win_h = 0;
float64 cur_x = 0, cur_y = 0, cur_w = 0, content_top = 0;
float64 clip_top = 0, clip_bottom = 0;
bool in_window = false, win_drawn = false;
float64 drag_off_x = 0, drag_off_y = 0;

// optional host frame in the PCX menu (see host_create)
layer_t host_layer;
frame_t host_frame;
widget_t host_widget;
bool host_registered = false, use_host = false;

// the popup (drawn in end_frame so it sits above everything): a combo's list (kind 0),
// a menu (1) or a color picker (2)
bool popup_open = false, popup_opened_now = false, popup_has_result = false, sub_shown = false;
uint64 popup_id = 0, popup_result_id = 0;
int64 popup_selected = 0, popup_result = 0, popup_kind = 0, popup_sub = -1;
float64 popup_x = 0, popup_y = 0, popup_w = 0, popup_h = 0, popup_draw_w = 0;
float64 sub_x = 0, sub_y = 0, sub_w = 0, sub_h = 0;
std::vector<std::string> popup_items, popup_keys, popup_icons;
std::vector<int64> popup_flags, popup_parents;
color pick_color;
int64 ramp_across = 0, ramp_down = 0;

// ----------------------------------------------------------------------------
// Helpers
// ----------------------------------------------------------------------------

float64 clampf(float64 v, float64 lo, float64 hi) { return v < lo ? lo : (v > hi ? hi : v); }

color mix(color a, color b, float64 t) {
    t = clampf(t, 0.0, 1.0);
    return color(static_cast<uint8>(a.r + (static_cast<float64>(b.r) - a.r) * t + 0.5),
                 static_cast<uint8>(a.g + (static_cast<float64>(b.g) - a.g) * t + 0.5),
                 static_cast<uint8>(a.b + (static_cast<float64>(b.b) - a.b) * t + 0.5),
                 static_cast<uint8>(a.a + (static_cast<float64>(b.a) - a.a) * t + 0.5));
}

uint64 hash(const std::string& s, uint64 seed) {
    uint64 h = 0xcbf29ce484222325ULL ^ seed;
    for (uint64 i = 0; i < s.size(); i += 1) {
        h ^= static_cast<uint64>(s[i]) & 0xff;
        h *= 0x100000001b3ULL;
    }
    return h == 0 ? 1 : h;
}

// "Text##id" -> "Text"
std::string visible(const std::string& label) {
    for (uint64 i = 0; i + 1 < label.size(); i += 1)
        if (label[i] == '#' && label[i + 1] == '#') return label.substr(0, i);
    return label;
}

float64 sget(uint64 key, float64 init) {
    if (store.count(key) == 0) { store[key] = init; return init; }
    return store[key];
}
void sset(uint64 key, float64 v) { store[key] = v; }

// Damped spring, integrated in closed form so it behaves the same at any frame rate and
// keeps its velocity when the target changes mid-flight (no jumps on interrupt or reverse).
//   response: seconds per undamped oscillation (smaller = faster)
//   damping:  1.0 = no overshoot, below 1.0 = a little bounce
// Springs are kept by id for as long as they are asked for. A script whose labels change (a list
// of names that come and go) makes new ids all the time, so springs nobody has asked for in two
// minutes are dropped: one at rest starts again from its target, which is where it was.
// The two minutes are counted on live_us, which only runs while frames are drawn: a menu that
// was closed for an hour has not aged its springs.
std::unordered_map<uint64, uint64> spring_seen;  // spring -> when it was last asked for (live_us)
uint64 spring_swept = 0, live_us = 0;

void spring_sweep() {
    if (live_us < spring_swept + 10000000) return;  // every ten seconds
    spring_swept = live_us;
    std::vector<uint64> stale;
    for (auto item : spring_seen)
        if (live_us > item.second + 120000000) stale.push_back(item.first);
    for (uint64 i = 0; i < stale.size(); i += 1) {
        store.erase(stale[i]);
        store.erase(stale[i] ^ SALT_ANIM ^ SALT_VEL);
        spring_seen.erase(stale[i]);
    }
}

float64 spring(uint64 id, float64 target, float64 response, float64 damping) {
    uint64 kv = id ^ SALT_ANIM, kvel = id ^ SALT_VEL;
    spring_seen[kv] = live_us;
    float64 x = sget(kv, target) - target, vel = sget(kvel, 0.0);
    if (fabs(x) < 0.0005 && fabs(vel) < 0.0005) { sset(kv, target); sset(kvel, 0.0); return target; }
    float64 w = 6.283185307 / response, nx, nv;
    if (damping >= 1.0) {
        float64 c = vel + w * x, e = exp(-w * dt);
        nx = (x + c * dt) * e;
        nv = (vel - c * w * dt) * e;
    } else {
        float64 a = damping * w, wd = w * sqrt(1.0 - damping * damping), e = exp(-a * dt);
        float64 b = (vel + a * x) / wd, cs = cos(wd * dt), sn = sin(wd * dt);
        nx = e * (x * cs + b * sn);
        nv = e * ((b * wd - a * x) * cs - (a * b + x * wd) * sn);
    }
    sset(kv, target + nx);
    sset(kvel, nv);
    return target + nx;
}
void spring_reset(uint64 id, float64 v) {
    spring_seen[id ^ SALT_ANIM] = live_us;
    sset(id ^ SALT_ANIM, v);
    sset(id ^ SALT_VEL, 0.0);
}

// Motion presets.
float64 spring_snappy(uint64 id, float64 target) { return spring(id, target, 0.22, 1.0); }  // hover, press
float64 spring_smooth(uint64 id, float64 target) { return spring(id, target, 0.34, 1.0); }  // selection moving
float64 spring_bouncy(uint64 id, float64 target) { return spring(id, target, 0.42, 0.72); } // things arriving

// 0 -> 1 the first time it is asked for (and again after spring_reset(key, 0)).
float64 appear(uint64 key) {
    if (store.count(key ^ SALT_ANIM) == 0) spring_reset(key, 0.0);
    return clampf(spring(key, 1.0, 0.30, 1.0), 0.0, 1.0);
}

// Per-widget state easing used by the widgets (speed is kept for source compatibility).
float64 anim(uint64 id, float64 target, float64 speed) { return spring_snappy(id, target); }

std::string format_number(float64 v, int64 decimals) {
    bool negative = v < 0;
    if (negative) v = -v;
    uint64 scale = 1;
    for (int64 i = 0; i < decimals; i += 1) scale *= 10;
    uint64 n = static_cast<uint64>(v * static_cast<float64>(scale) + 0.5);
    std::string out = std::to_string(n / scale);
    if (decimals > 0) {
        std::string frac = std::to_string(n % scale);
        while (static_cast<int64>(frac.size()) < decimals) frac = "0" + frac;
        out += "." + frac;
    }
    return negative && n != 0 ? "-" + out : out;
}

// Every draw goes through these so global_alpha can fade whole surfaces.
float64 global_alpha = 1.0;
color faded(color c) {
    if (global_alpha >= 0.999) return c;
    return color(c.r, c.g, c.b, static_cast<uint8>(c.a * clampf(global_alpha, 0.0, 1.0)));
}
void fill(float64 x, float64 y, float64 w, float64 h, color c, float64 rounding) {
    x = floor(x + 0.5);
    y = floor(y + 0.5);  // whole pixels: a 1 px hairline at a fractional position can vanish
    render::draw_rect_filled(vec2(x, y), vec2(w, h), faded(c), rounding, 15);
}
void outline(float64 x, float64 y, float64 w, float64 h, color c, float64 rounding) {
    x = floor(x + 0.5);
    y = floor(y + 0.5);
    render::draw_rect(vec2(x, y), vec2(w, h), faded(c), 1.0, rounding, 15);
}
void line(vec2 a, vec2 b, color c, float64 thickness) { render::draw_line(a, b, faded(c), thickness); }
void circle(vec2 center, float64 radius, color c, float64 thickness, bool filled) {
    render::draw_circle(center, radius, faded(c), thickness, filled);
}
vec2 text_size(const std::string& s) { return render::get_text_size(font, s, theme.font_px); }
void text(const std::string& s, float64 x, float64 y, color c) {
    render::draw_text(s, vec2(floor(x + 0.5), floor(y + 0.5)), faded(c), font, 0, color(0, 0, 0, 0), 0.0, theme.font_px);
}
// Draws text vertically centred in a row of height h.
void text_in_row(const std::string& s, float64 x, float64 y, float64 h, color c) {
    text(s, x, y + (h - text_size(s).y) * 0.5, c);
}

bool in_rect(float64 x, float64 y, float64 w, float64 h) {
    return mouse.x >= x && mouse.x < x + w && mouse.y >= y && mouse.y < y + h;
}
bool hovered(float64 x, float64 y, float64 w, float64 h) {
    if (input_blocked || disabled || !in_rect(x, y, w, h)) return false;
    if (in_window && (mouse.y < clip_top || mouse.y >= clip_bottom)) return false;
    return true;
}

// Standard press-and-release-inside click. Sets hot/held for drawing.
bool click_behavior(uint64 id, float64 x, float64 y, float64 w, float64 h, bool& hot, bool& held) {
    hot = hovered(x, y, w, h);
    if (hot && mouse_pressed && active_id == 0) active_id = id;
    held = active_id == id && mouse_down;
    bool clicked = false;
    if (active_id == id && mouse_released) { clicked = hot; active_id = 0; }
    return clicked;
}

// The wheel's movement in notches (up is positive). Windows counts 120 to a notch, and that may be
// what the host passes on; smaller values are taken as notches already. A frame scrolls three at most.
float64 wheel_notches(float64 raw) {
    float64 n = fabs(raw) >= 30.0 ? raw / 120.0 : raw;
    return clampf(n, -3.0, 3.0);
}

// A scroll bar in the track (x, y, 3 wide, h high): drag it, or press the track to bring it there.
// `shown` is where the content stands, `scroll` where it is going; returns the new `scroll`.
float64 bar_grab = 0.0;  // where on the bar the pointer took hold
float64 scroll_bar(uint64 id, float64 x, float64 y, float64 h, float64 share, float64 min_h, float64 max_scroll, float64 shown, float64 scroll, color c) {
    float64 bar_h = h * share;
    if (bar_h < min_h) bar_h = min_h;
    float64 room = h - bar_h;
    if (max_scroll <= 0.0 || room <= 0.0) return scroll;
    float64 bar_y = y + room * clampf(shown / max_scroll, 0.0, 1.0);
    bool hot = hovered(x - 5.0, y, 12.0, h);
    if (hot && mouse_pressed && active_id == 0) {
        active_id = id;
        bar_grab = mouse.y >= bar_y && mouse.y < bar_y + bar_h ? mouse.y - bar_y : bar_h * 0.5;
    }
    bool held = active_id == id && mouse_down;
    if (held) {
        scroll = clampf((mouse.y - bar_grab - y) / room, 0.0, 1.0) * max_scroll;
        bar_y = y + room * (scroll / max_scroll);
    }
    float64 lit = clampf(spring_snappy(id, held || (hot && active_id == 0) ? 1.0 : 0.0), 0.0, 1.0);
    float64 wide = 3.0 + 2.0 * lit;
    fill(x + 1.5 - wide * 0.5, bar_y, wide, bar_h, with_alpha(c, static_cast<float64>(c.a) / 255.0 * (1.0 + 0.9 * lit)), wide * 0.5);
    return scroll;
}

// Where scrolled content stands this frame: it glides to the place kept under `key`, as the lists do.
float64 scroll_glide(uint64 key) { return spring_snappy(key ^ (2 * GOLDEN), sget(key, 0.0)); }

// The end of a scrolling area: the wheel (when `wheel`) and the bar move the place kept under `key`.
void scroll_end(uint64 key, bool wheel, float64 max_scroll, float64 bar_x, float64 bar_y, float64 bar_h, float64 share, color c) {
    float64 scroll = sget(key, 0.0);
    if (wheel) scroll -= scroll_delta * 40.0;
    scroll = clampf(scroll, 0.0, max_scroll);
    if (max_scroll > 0.0) {
        float64 dragged = scroll_bar(key ^ GOLDEN, bar_x, bar_y, bar_h, share, 24.0, max_scroll, sget(key ^ (2 * GOLDEN) ^ SALT_ANIM, scroll), scroll, c);
        if (dragged != scroll) { scroll = dragged; spring_reset(key ^ (2 * GOLDEN), scroll); }  // it follows the pointer at once
    }
    sset(key, scroll);
}

bool key_hit(int64 code) { return code >= 0 && code < 256 && keys_polling && key_edge[code]; }

std::string key_name(int64 code) {
    if (code == 0) return "None";
    if ((code >= 0x30 && code <= 0x39) || (code >= 0x41 && code <= 0x5a)) return std::string(1, static_cast<char>(code));
    if (code >= 0x70 && code <= 0x7b) return "F" + std::to_string(code - 0x6f);
    if (code >= 0x60 && code <= 0x69) return "Num" + std::to_string(code - 0x60);
    if (code == 0x02) return "Mouse2";
    if (code == 0x04) return "Mouse3";
    if (code == 0x05) return "Mouse4";
    if (code == 0x06) return "Mouse5";
    if (code == 0x09) return "Tab";
    if (code == 0x0d) return "Enter";
    if (code == 0x10) return "Shift";
    if (code == 0x11) return "Ctrl";
    if (code == 0x12) return "Alt";
    if (code == 0x14) return "Caps";
    if (code == 0x20) return "Space";
    if (code == 0x2d) return "Insert";
    if (code == 0x2e) return "Delete";
    if (code == 0x24) return "Home";
    if (code == 0x23) return "End";
    if (code == 0x21) return "PgUp";
    if (code == 0x22) return "PgDn";
    if (code == 0x25) return "Left";
    if (code == 0x26) return "Up";
    if (code == 0x27) return "Right";
    if (code == 0x28) return "Down";
    return "Key " + std::to_string(code);
}

// ----------------------------------------------------------------------------
// Shader painter (after Esia's Painter / Style): one signed-distance-field shader
// draws a rounded rectangle with per-corner radii, a solid / linear / radial
// fill, an inner stroke, a soft drop shadow, a little noise and - optionally -
// frosted glass (the captured screen behind it, blurred).
//
//   eui::Style s = eui::style_solid(color(30, 32, 38, 255), 8.0);
//   s.paint = 1; s.fill_b = color(20, 22, 26, 255);      // linear gradient, top to bottom
//   s.stroke = color(70, 76, 90, 255); s.stroke_w = 1.0;
//   s.shadow = color(0, 0, 0, 120); s.shadow_blur = 24.0; s.shadow_y = 8.0;
//   eui::paint_rect(x, y, w, h, s);
//
// If the shader cannot be created, or paint_enabled is false, paint_rect falls back to
// render::draw_rect_filled / draw_rect (no shadow, no gradient). Shapes drawn through the
// shader are not affected by render::clip_push, so the kit only uses it for unclipped
// surfaces (window frames and popups).
// ----------------------------------------------------------------------------

struct Style {
    color fill_a, fill_b;       // fill_b is the gradient's far color
    int64 paint = 0;            // 0 solid, 1 linear, 2 radial
    float64 angle = 90.0;       // linear: degrees, 90 = top to bottom
    float64 r_tl = 0, r_tr = 0, r_br = 0, r_bl = 0;
    color stroke;
    float64 stroke_w = 0.0;     // drawn inside the edge
    color shadow;
    float64 shadow_blur = 0.0, shadow_x = 0.0, shadow_y = 0.0;
    float64 noise = 0.0;        // 0..~0.05 of grain
    float64 glass = 0.0;        // > 0: blur step in pixels of the backdrop under the fill
};

Style style_solid(color c, float64 radius) {
    Style s;
    s.fill_a = c;
    s.fill_b = c;
    s.stroke = color(0, 0, 0, 0);
    s.shadow = color(0, 0, 0, 0);
    s.r_tl = radius; s.r_tr = radius; s.r_br = radius; s.r_bl = radius;
    return s;
}

bool paint_enabled = true;    // false: always use the plain fallback
bool glass = false;           // true: window frames are frosted glass (experimental)
float64 glass_blur = 3.0;     // blur step in pixels (the kernel is 7 x 7 taps)
bool paint_tried = false;
int64 paint_shader = 0, paint_buffer = 0, paint_sampler = 0, paint_blend = 0, paint_backdrop = 0;
std::unordered_map<uint64, int64> icon_tiles;  // rasterized icons, by icon and pixel size
int64 icon_budget = 0;  // icon tiles that may still be built this frame
int64 paint_white = 0;  // 1 x 1 texture bound when there is no backdrop, so a texture is always set
uint64 paint_frame = 0, backdrop_frame = 0;

void shutdown() {
    if (paint_shader != 0) { render::destroy_shader(paint_shader); paint_shader = 0; }
    if (paint_buffer != 0) { render::destroy_vertex_buffer(paint_buffer); paint_buffer = 0; }
    if (paint_sampler != 0) { render::destroy_sampler(paint_sampler); paint_sampler = 0; }
    if (paint_blend != 0) { render::destroy_blend_state(paint_blend); paint_blend = 0; }
    if (paint_white != 0) { render::destroy_texture(paint_white); paint_white = 0; }
    if (ramp_across != 0) render::destroy_texture(ramp_across);
    if (ramp_down != 0) render::destroy_texture(ramp_down);
    ramp_across = 0;
    ramp_down = 0;
    for (auto item : icon_tiles)
        if (item.second != 0) render::destroy_texture(item.second);
    icon_tiles.clear();
    paint_backdrop = 0;
    backdrop_frame = 0;
    paint_tried = false;
}

bool paint_ready() { return paint_enabled && paint_shader != 0; }

void paint_setup() {
    if (paint_tried) return;
    paint_tried = true;
    std::string io = "float4 a:TEXCOORD0;float4 r:TEXCOORD1;float4 s:TEXCOORD2;float4 g:TEXCOORD3;float2 v:TEXCOORD4;float4 c0:COLOR0;float4 c1:COLOR1;float4 c2:COLOR2;float4 c3:COLOR3;};";
    std::string vs = "struct V{float2 p:POSITION;" + io + "struct O{float4 p:SV_POSITION;" + io;
    vs += "O main(V i){O o;o.p=float4(i.p,0,1);o.a=i.a;o.r=i.r;o.s=i.s;o.g=i.g;o.v=i.v;o.c0=i.c0;o.c1=i.c1;o.c2=i.c2;o.c3=i.c3;return o;}";
    // a: local position (px from the center) xy, half size zw.  r: radii (br, tr, bl, tl).
    // s: stroke width, shadow blur, shadow offset xy.  g: glass step, noise, paint kind, angle (rad).
    // v: 1 / view size.  c0, c1: fill.  c2: stroke.  c3: shadow.
    std::string ps = "Texture2D scene:register(t0);SamplerState smp:register(s0);struct I{float4 p:SV_POSITION;" + io;
    ps += "float box(float2 p,float2 b,float4 r){r.xy=p.x>0.0?r.xy:r.zw;r.x=p.y>0.0?r.x:r.y;float2 q=abs(p)-b+r.x;return min(max(q.x,q.y),0.0)+length(max(q,0.0))-r.x;}";
    ps += "float grain(float2 p){return frac(sin(dot(p,float2(12.9898,78.233)))*43758.5453);}";
    ps += "float4 main(I i):SV_TARGET{float2 p=i.a.xy,hs=i.a.zw;float d=box(p,hs,i.r);float cover=saturate(0.5-d);";
    ps += "float t=0.0;if(i.g.z>1.5){t=saturate(length(p/hs));}else if(i.g.z>0.5){float2 dir=float2(cos(i.g.w),sin(i.g.w));t=saturate(dot(p,dir)/(abs(dir.x)*hs.x+abs(dir.y)*hs.y)*0.5+0.5);}";
    ps += "float4 f=lerp(i.c0,i.c1,t);";
    ps += "if(i.g.x>0.0&&cover>0.0){float2 uv=i.p.xy*i.v;float3 acc=float3(0,0,0);for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++)acc+=scene.SampleLevel(smp,uv+float2(x,y)*i.v*i.g.x,0).rgb;f.rgb=lerp(acc/49.0,f.rgb,f.a);f.a=1.0;}";
    ps += "f.rgb+=(grain(floor(i.p.xy))-0.5)*i.g.y;";
    ps += "float sw=i.s.x;float sm=sw>0.0?saturate(0.5-(abs(d+sw*0.5)-sw*0.5))*i.c2.a:0.0;";
    ps += "float3 inside=lerp(f.rgb,i.c2.rgb,sm);float ia=(f.a+(1.0-f.a)*sm)*cover;";
    ps += "float sh=0.0;if(i.s.y>0.0){float ds=box(p-i.s.zw,hs,i.r);sh=i.c3.a*(1.0-smoothstep(-i.s.y,i.s.y,ds));}";
    ps += "float oa=ia+sh*(1.0-ia);clip(oa-0.002);return float4((inside*ia+i.c3.rgb*sh*(1.0-ia))/oa,oa);}";
    paint_shader = render::create_shader(vs, ps,
        "POSITION:0:FLOAT2,TEXCOORD:0:FLOAT4,TEXCOORD:1:FLOAT4,TEXCOORD:2:FLOAT4,TEXCOORD:3:FLOAT4,TEXCOORD:4:FLOAT2,COLOR:0:FLOAT4,COLOR:1:FLOAT4,COLOR:2:FLOAT4,COLOR:3:FLOAT4");
    paint_buffer = render::create_vertex_buffer(144, 6, true);
    paint_sampler = render::create_sampler(1, 1, 1);
    paint_blend = render::create_blend_state(2, 3, 0, 1, 3, 0);
    std::vector<uint8> white;
    for (int64 i = 0; i < 4; i += 1) white.push_back(255);
    paint_white = render::create_texture(1, 1, white);
    if (paint_shader == 0 || paint_buffer == 0 || paint_sampler == 0 || paint_blend == 0 || paint_white == 0) {
        println("[eui] shader painter unavailable, using plain rectangles: " + render::get_last_render_error());
        shutdown();
        paint_tried = true;
    }
}

void push_color(std::vector<float32>& q, color c, float64 alpha) {
    q.push_back(static_cast<float32>(c.r / 255.0));
    q.push_back(static_cast<float32>(c.g / 255.0));
    q.push_back(static_cast<float32>(c.b / 255.0));
    q.push_back(static_cast<float32>(c.a / 255.0 * alpha));
}

bool paint_cut = false;  // true inside a scrolling area: shapes are cut to these bounds
float64 paint_cut_top = 0.0, paint_cut_bottom = 0.0;

void paint_rect(float64 x, float64 y, float64 w, float64 h, const Style& s) {
    if (w <= 0.0 || h <= 0.0) return;
    if (!paint_ready()) {
        float64 radius = s.r_tl > s.r_br ? s.r_tl : s.r_br;
        fill(x, y, w, h, s.fill_a, radius);
        if (s.stroke_w > 0.0) outline(x, y, w, h, s.stroke, radius);
        return;
    }
    vec2 view = render::get_view_size();
    if (view.x <= 0.0 || view.y <= 0.0) return;
    float64 hw = w * 0.5, hh = h * 0.5, cx = x + hw, cy = y + hh;
    float64 limit = hw < hh ? hw : hh;
    float64 margin = 2.0;
    if (s.shadow_blur > 0.0) margin += s.shadow_blur + fabs(s.shadow_x) + fabs(s.shadow_y);
    float64 xs[6], ys[6];
    // render::clip_push does not reach the shader: inside a window's or a page's scrolling
    // area the quad itself is cut to it (its corners carry their place in the shape, so what
    // is left of it is drawn as it was)
    float64 y_lo = y - margin, y_hi = y + h + margin;
    if (paint_cut) {
        if (y_lo < paint_cut_top) y_lo = paint_cut_top;
        if (y_hi > paint_cut_bottom) y_hi = paint_cut_bottom;
        if (y_hi <= y_lo) return;
    }
    xs[0] = x - margin;     ys[0] = y_lo;
    xs[1] = x + w + margin; ys[1] = y_lo;
    xs[2] = x + w + margin; ys[2] = y_hi;
    xs[3] = xs[0]; ys[3] = ys[0];
    xs[4] = xs[2]; ys[4] = ys[2];
    xs[5] = x - margin;     ys[5] = y_hi;
    float64 alpha = clampf(global_alpha, 0.0, 1.0);
    bool glassy = s.glass > 0.0 && paint_backdrop != 0;
    std::vector<float32> quad;
    for (int64 i = 0; i < 6; i += 1) {
        quad.push_back(static_cast<float32>(xs[i] * 2.0 / view.x - 1.0));
        quad.push_back(static_cast<float32>(1.0 - ys[i] * 2.0 / view.y));
        quad.push_back(static_cast<float32>(xs[i] - cx));
        quad.push_back(static_cast<float32>(ys[i] - cy));
        quad.push_back(static_cast<float32>(hw));
        quad.push_back(static_cast<float32>(hh));
        quad.push_back(static_cast<float32>(clampf(s.r_br, 0.0, limit)));
        quad.push_back(static_cast<float32>(clampf(s.r_tr, 0.0, limit)));
        quad.push_back(static_cast<float32>(clampf(s.r_bl, 0.0, limit)));
        quad.push_back(static_cast<float32>(clampf(s.r_tl, 0.0, limit)));
        quad.push_back(static_cast<float32>(s.stroke_w));
        quad.push_back(static_cast<float32>(s.shadow_blur));
        quad.push_back(static_cast<float32>(s.shadow_x));
        quad.push_back(static_cast<float32>(s.shadow_y));
        quad.push_back(static_cast<float32>(glassy && alpha > 0.98 ? s.glass : 0.0));
        quad.push_back(static_cast<float32>(s.noise));
        quad.push_back(static_cast<float32>(s.paint));
        quad.push_back(static_cast<float32>(s.angle * 0.01745329252));
        quad.push_back(static_cast<float32>(1.0 / view.x));
        quad.push_back(static_cast<float32>(1.0 / view.y));
        push_color(quad, s.fill_a, alpha);
        push_color(quad, s.fill_b, alpha);
        push_color(quad, s.stroke, alpha);
        push_color(quad, s.shadow, alpha);
    }
    std::vector<float32> constants;
    render::custom_set_viewport(0, 0, view.x, view.y);
    render::custom_draw(paint_shader, paint_buffer, quad, 6, 0, paint_blend, paint_sampler, glassy ? paint_backdrop : paint_white, 0, 0, constants, 0);
    render::custom_restore_state();
}

// A window's body and title bar: gradient, hairline stroke, drop shadow, grain; glass when enabled.
void frame_surface(float64 x, float64 y, float64 w, float64 h, float64 title_h, float64 radius) {
    bool glassy = glass && paint_ready();
    if (glassy && backdrop_frame != paint_frame) {
        paint_backdrop = render::capture_backbuffer(0);
        backdrop_frame = paint_frame;
    }
    color base = theme.window_bg;
    Style body = style_solid(base, radius);
    body.paint = 1;
    body.fill_b = mix(base, color(0, 0, 0, base.a), 0.14);
    if (glassy) {
        body.fill_a = color(base.r, base.g, base.b, 150);
        body.fill_b = color(body.fill_b.r, body.fill_b.g, body.fill_b.b, 170);
        body.glass = glass_blur;
    }
    body.stroke = theme.border;
    body.stroke_w = 1.0;
    body.shadow = color(0, 0, 0, 120);
    body.shadow_blur = 26.0;
    body.shadow_y = 10.0;
    body.noise = 0.012;
    paint_rect(x, y, w, h, body);

    float64 inner = radius > 1.0 ? radius - 1.0 : 0.0;
    Style bar = style_solid(glassy ? color(theme.title_bg.r, theme.title_bg.g, theme.title_bg.b, 110) : theme.title_bg, 0.0);
    bar.r_tl = inner;
    bar.r_tr = inner;
    if (h <= title_h + 1.0) { bar.r_bl = inner; bar.r_br = inner; }
    paint_rect(x + 1.0, y + 1.0, w - 2.0, title_h - 1.0, bar);
}

// ----------------------------------------------------------------------------
// Frame
// ----------------------------------------------------------------------------

void begin_frame() {
    if (!themed) {
        if (!theme_chosen) theme_dark();
        themed = true;
    }
    if (font == 0) font = render::get_font18();
    paint_setup();
    paint_frame += 1;
    icon_budget = 16;
    seq_count = 0;
    ed_escaped = false;
    tree_marks.clear();  // a tree_node left without its tree_pop must not pile up

    now = now_us();
    real_dt = last_frame == 0 ? 0.016 : clampf(static_cast<float64>(now - last_frame) / 1000000.0, 0.0, 0.1);
    last_frame = now;
    live_us += static_cast<uint64>(real_dt * 1000000.0);
    spring_sweep();
    dt = real_dt * clampf(time_scale, 0.05, 4.0);
    if (paused) {
        dt = step_pending ? 1.0 / 60.0 : 0.0;
        step_pending = false;
    }
    clock_s += dt;

    mouse = get_mouse_pos();
    mouse_down = key_down(vk::lbutton);
    mouse_pressed = mouse_down && !mouse_was_down;
    mouse_released = !mouse_down && mouse_was_down;
    mouse_was_down = mouse_down;
    mouse_dx = mouse.x - last_mouse_x;
    last_mouse_x = mouse.x;
    mouse_double = mouse_pressed && now - last_press < 350000;
    if (mouse_pressed) last_press = mouse_double ? 0 : now;
    right_down = key_down(0x02);
    right_pressed = right_down && !right_was_down;
    right_was_down = right_down;
    disabled = false;
    same_pending = false;
    row_pending = false;
    scroll_delta = wheel_notches(get_scroll_delta());
    if (!mouse_down && !mouse_released) active_id = 0;

    // The keyboard is only polled while something wants it.
    bool want_keys = focus_id != 0 || listen_id != 0;
    if (want_keys) {
        for (int64 k = 0; k < 256; k += 1) {
            bool down = key_down(k);
            key_edge[k] = keys_polling && down && !key_prev[k];
            key_prev[k] = down;
        }
    }
    keys_polling = want_keys;

    input_blocked = popup_open && (in_rect(popup_x, popup_y, popup_draw_w, popup_h) || (sub_shown && in_rect(sub_x, sub_y, sub_w, sub_h)));
    if (modal_id != 0) input_blocked = true;
    popup_opened_now = false;
    in_window = false;
}

// ----------------------------------------------------------------------------
// Window + layout
// ----------------------------------------------------------------------------

// Draggable, scrollable window. Always pair with end_window(), even when it returns false.
bool begin_window(const std::string& title, float64 x, float64 y, float64 w, float64 h) {
    win_id = hash(title, 0);
    win_drawn = false;
    if (font == 0) return false;
    if (use_host) {
        vec2 pos = host_frame.get_pos(), size = host_frame.get_size();
        win_x = pos.x; win_y = pos.y; win_w = size.x; win_h = size.y;
    } else {
        win_x = sget(win_id ^ SALT_X, x);
        win_y = sget(win_id ^ SALT_Y, y);
        win_w = w;
        win_h = h;
    }

    float64 th = theme.title_height;
    if (!input_blocked && in_rect(win_x, win_y, win_w, th) && mouse_pressed && active_id == 0) {
        active_id = win_id;
        drag_off_x = mouse.x - win_x;
        drag_off_y = mouse.y - win_y;
    }
    if (active_id == win_id && mouse_down) {
        vec2 view = render::get_view_size();
        win_x = clampf(mouse.x - drag_off_x, 0.0, view.x - win_w > 0.0 ? view.x - win_w : 0.0);
        win_y = clampf(mouse.y - drag_off_y, 0.0, view.y - th > 0.0 ? view.y - th : 0.0);
        if (use_host) host_frame.set_pos(vec2(win_x, win_y));
        else {
            sset(win_id ^ SALT_X, win_x);
            sset(win_id ^ SALT_Y, win_y);
        }
    }

    frame_surface(win_x, win_y, win_w, win_h, th, theme.window_rounding);
    text_in_row(visible(title), win_x + theme.padding, win_y, th, theme.text);

    clip_top = win_y + th;
    clip_bottom = win_y + win_h - 1.0;
    render::clip_push(vec2(win_x, clip_top), vec2(win_w, clip_bottom - clip_top));
    paint_cut = true; paint_cut_top = clip_top; paint_cut_bottom = clip_bottom;
    cur_x = win_x + theme.padding;
    cur_w = win_w - theme.padding * 2.0 - 6.0;
    content_top = clip_top + theme.padding - floor(scroll_glide(win_id ^ SALT_SCROLL) + 0.5);
    cur_y = content_top;
    in_window = true;
    win_drawn = true;
    return true;
}

void end_window() {
    if (!win_drawn) return;
    render::clip_pop();
    paint_cut = false;
    float64 view_h = clip_bottom - clip_top;
    float64 content_h = theme.padding + cur_y - content_top + theme.padding;  // with the space above it
    float64 max_scroll = content_h > view_h ? content_h - view_h : 0.0;
    scroll_end(win_id ^ SALT_SCROLL, !input_blocked && in_rect(win_x, clip_top, win_w, view_h), max_scroll,
               win_x + win_w - 6.0, clip_top + 2.0, view_h - 4.0, view_h / content_h, theme.border);
    in_window = false;
    win_drawn = false;
}

// ----------------------------------------------------------------------------
// PCX menu host: makes the window open and close together with the PCX menu.
//
//   main():    eui::host_create("My Tool", 380, 470, reinterpret_cast<int64>(my_draw));
//   my_draw(int64 widget):  begin_frame(); if (begin_host_window("My Tool")) {...} end_window(); end_frame();
//   unload():  eui::host_destroy();
//
// The window is registered in the PCX taskbar and is only drawn while it is visible there.
// ----------------------------------------------------------------------------

void overlay_start();
void overlay_stop();

bool host_create(const std::string& title, float64 w, float64 h, int64 draw_callback) {
    overlay_start();
    vec2 view = render::get_view_size();
    vec2 pos = vec2(view.x > w ? (view.x - w) * 0.5 : 40.0, view.y > h ? (view.y - h) * 0.5 : 40.0);
    host_layer = create_layer(title, false, false);
    host_frame = create_frame(title, pos, vec2(w, h), host_layer);
    host_widget = create_widget(host_frame, title, draw_callback, true);
    host_widget.set_pos(vec2(0, 0));
    host_widget.set_size(vec2(w, h));
    host_widget.set_active(true);
    host_registered = host_layer.register_in_taskbar(title.c_str());
    host_layer.set_visible(false);
    return host_registered;
}

void host_destroy() {
    if (host_registered) host_layer.unregister_from_taskbar();
    host_registered = false;
    overlay_stop();
    shutdown();
}

bool host_visible() { return host_registered && host_frame.is_visible(); }

// Like begin_window, but position, size and visibility come from the host frame.
bool begin_host_window(const std::string& title) {
    if (!host_visible()) {
        win_drawn = false;
        active_id = 0; focus_id = 0; listen_id = 0; popup_open = false;
        return false;
    }
    use_host = true;
    bool open = begin_window(title, 0, 0, 0, 0);
    use_host = false;
    return open;
}

// Reserves one full-width row and advances the cursor.
void next_row(float64 h, float64& x, float64& y, float64& w) {
    x = cur_x;
    y = cur_y;
    w = cur_w;
    cur_y += h + theme.gap;
}

// Ids are scoped to the window and, in a hub, to the page: two pages are drawn at once while
// one fades into the other, and a label they share must not share its state.
uint64 id_scope = 0;

// "Label###id": only the part from ### on makes the id, so the label may change.
uint64 widget_id(const std::string& label) {
    for (uint64 i = 0; i + 2 < label.size(); i += 1)
        if (label[i] == '#' && label[i + 1] == '#' && label[i + 2] == '#') return hash(label.substr(i), win_id ^ id_scope);
    return hash(label, win_id ^ id_scope);
}

bool take_row(float64 h, float64& x, float64& y, float64& w) {
    if (row_pending) {
        row_pending = false;
        x = row_slot_x;
        w = row_slot_w;
        y = row_slot_cy - h * 0.5;
        return true;
    }
    next_row(h, x, y, w);
    return false;
}

// ----------------------------------------------------------------------------
// Widgets
// ----------------------------------------------------------------------------

void spacing(float64 h) { cur_y += h; }

void separator() {
    float64 x, y, w;
    next_row(1.0, x, y, w);
    fill(x, y, w, 1.0, theme.border, 0.0);
}

void label(const std::string& s) {
    float64 x, y, w;
    next_row(text_size(s).y, x, y, w);
    text(s, x, y, theme.text);
}

void label_muted(const std::string& s) {
    float64 x, y, w;
    next_row(text_size(s).y, x, y, w);
    text(s, x, y, theme.text_muted);
}

// A switch. With a label it is a row of its own; after row() it sits at the row's right, and the
// whole row presses it.
bool toggle(const std::string& label_text, bool& value) {
    uint64 id = widget_id(label_text);
    if (!row_pending && visible(label_text).size() != 0) row(label_text, "");
    float64 x, y, w, h, tx, ty, hx, hy, hw, hh;
    if (take_control(38.0, x, y, w, h)) {
        hx = row_hx; hy = row_hy; hw = row_hw; hh = row_hh;
        tx = x + w - 38.0 - 4.0;
        ty = y + h * 0.5 - 11.0;
    } else {
        hw = cur_w - 12.0;
        hh = 36.0;
        place(hw, hh, hx, hy);
        tx = hx + hw - 38.0;
        ty = hy + 7.0;
    }
    bool hot, held;
    bool changed = click_behavior(id, hx, hy, hw, hh, hot, held);
    if (changed) value = !value;
    float64 on = spring_smooth(id, value ? 1.0 : 0.0), k = clampf(on, 0.0, 1.0);
    float64 hover = spring_snappy(id ^ SALT_IND, hot ? 1.0 : 0.0), press = spring_snappy(kid(id, 2), held ? 1.0 : 0.0);
    fill(tx, ty, 38.0, 22.0, mix(ink_a(0.10 + 0.05 * hover), with_alpha(theme.accent, 1.0), k), 11.0);
    if (k < 0.98) outline(tx, ty, 38.0, 22.0, ink_a(0.14 * (1.0 - k)), 11.0);
    // the knob: 16 across, stretching while pressed, sliding with the spring
    float64 kw = 16.0 + 4.0 * press, x0 = tx + 3.0, x1 = tx + 38.0 - 3.0 - kw, kx = x0 + (x1 - x0) * on;
    float64 lum = (0.2126 * static_cast<float64>(theme.accent.r) + 0.7152 * static_cast<float64>(theme.accent.g) + 0.0722 * static_cast<float64>(theme.accent.b)) / 255.0;
    color white = color(255, 255, 255, 255);
    color knob = lum > 0.6 ? mix(white, theme.accent_text, k) : white;
    Style st = style_solid(mix(with_alpha(theme.text, 1.0), knob, k), 8.0);
    st.shadow = color(0, 0, 0, 64);
    st.shadow_blur = 3.0;
    st.shadow_y = 1.0;
    paint_rect(kx, ty + 3.0, kw, 16.0, st);
    return changed;
}

// Segmented tab strip. Returns true when the selection changed.
bool tabs(const std::string& name, const std::vector<std::string>& labels, int64& index) {
    float64 x, y, w, h = theme.row_height + 4.0;
    bool rowed = take_row(h, x, y, w);
    if (labels.size() == 0) return false;
    fill(x, y, w, h, theme.widget_bg, theme.rounding);
    float64 cell = w / static_cast<float64>(labels.size());
    bool changed = false;
    for (uint64 i = 0; i < labels.size(); i += 1) {
        uint64 id = hash(name, win_id) ^ ((i + 1) * 0x9e3779b97f4a7c15ULL);
        float64 cx = x + cell * static_cast<float64>(i);
        bool hot, held;
        if (click_behavior(id, cx, y, cell, h, hot, held) && index != static_cast<int64>(i)) {
            index = static_cast<int64>(i);
            changed = true;
        }
        bool selected = index == static_cast<int64>(i);
        float64 on = anim(id, selected ? 1.0 : (hot ? 0.25 : 0.0), 16.0);
        if (on > 0.02) fill(cx + 3.0, y + 3.0, cell - 6.0, h - 6.0, mix(theme.widget_bg, theme.accent, on), theme.rounding - 2.0);
        text_in_row(labels[i], cx + (cell - text_size(labels[i]).x) * 0.5, y, h, mix(theme.text_muted, theme.accent_text, selected ? on : 0.0));
    }
    return changed;
}

// Collapsible section header: a box with a chevron that turns down as it opens. Returns true
// while the section is open.
bool header(const std::string& label_text, bool open_by_default) {
    uint64 id = widget_id(label_text);
    float64 x = cur_x, y = cur_y, w = cur_w, h = 42.0;
    cur_y += h + 6.0;
    row_pending = false;
    row_index = 0;
    bool open = sget(id ^ SALT_OPEN, open_by_default ? 1.0 : 0.0) > 0.5;
    bool hot, held;
    if (click_behavior(id, x, y, w, h, hot, held)) {
        open = !open;
        sset(id ^ SALT_OPEN, open ? 1.0 : 0.0);
    }
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), turn = clampf(spring_smooth(id ^ SALT_IND, open ? 1.0 : 0.0), 0.0, 1.0);
    float64 press = spring_snappy(id ^ SALT_SHOWN, held ? 1.0 : 0.0), in = w * 0.005 * press;
    fill(x + in, y, w - in * 2.0, h, with_alpha(theme.text, 0.03 + 0.035 * hover + 0.015 * turn), theme.rounding);
    outline(x + in, y, w - in * 2.0, h, with_alpha(theme.text, 0.06 + 0.04 * turn), theme.rounding);
    color c = mix(with_alpha(theme.text, 0.55 + 0.3 * hover), theme.accent, turn);
    float64 cx = x + 21.0, cy = y + h * 0.5;
    if (turn < 0.98) icon("chevron-right", cx, cy, 18.0, with_alpha(c, static_cast<float64>(c.a) / 255.0 * (1.0 - turn)));
    if (turn > 0.02) icon("chevron-down", cx, cy, 18.0, with_alpha(c, static_cast<float64>(c.a) / 255.0 * turn));
    text_in_row(visible(label_text), x + 40.0, y, h, with_alpha(theme.text, 0.92));
    return open;
}

// Key picker: click, then press a key. Escape clears the binding. Stores a virtual-key code.
bool keybind(const std::string& label_text, int64& key) {
    uint64 id = widget_id(label_text);
    float64 x, y, w, h = theme.row_height;
    bool rowed = take_row(h, x, y, w);
    float64 bw = 96.0, bx = x + w - bw;
    bool hot, held, changed = false;
    bool listening = listen_id == id;
    if (click_behavior(id, bx, y, bw, h, hot, held) && !listening) listen_id = id;
    else if (listening && keys_polling) {
        if (key_hit(0x1b)) { key = 0; listen_id = 0; changed = true; }
        else {
            for (int64 k = 2; k < 256; k += 1) {
                if (!key_hit(k)) continue;
                key = k;
                listen_id = 0;
                changed = true;
                break;
            }
        }
    }
    listening = listen_id == id;
    if (!rowed) text_in_row(visible(label_text), x, y, h, theme.text);
    fill(bx, y, bw, h, hot || listening ? theme.widget_hover : theme.widget_bg, theme.rounding);
    outline(bx, y, bw, h, listening ? theme.accent : theme.border, theme.rounding);
    std::string shown = listening ? "..." : key_name(key);
    text_in_row(shown, bx + (bw - text_size(shown).x) * 0.5, y, h, listening ? theme.accent : theme.text);
    return changed;
}

// ----------------------------------------------------------------------------
// Layout helpers usable in any window
// ----------------------------------------------------------------------------

float64 group_x = 0, group_w = 0, group_top = 0;
uint64 group_key = 0;

// Titled card around the widgets up to end_group(). Its height is measured one frame late.
void begin_group(const std::string& title) {
    group_key = widget_id(title) ^ SALT_GROUP;
    float64 h = sget(group_key ^ SALT_CONTENT, 0.0);
    group_x = cur_x;
    group_w = cur_w;
    group_top = cur_y;
    if (h > 0.0) {
        fill(cur_x, cur_y, cur_w, h, mix(theme.window_bg, theme.widget_bg, 0.45), theme.rounding);
        outline(cur_x, cur_y, cur_w, h, theme.border, theme.rounding);
    }
    float64 head = theme.row_height + 6.0;
    fill(cur_x + 12.0, cur_y + (head - 14.0) * 0.5, 3.0, 14.0, theme.accent, 1.5);
    text_in_row(visible(title), cur_x + 22.0, cur_y, head, theme.text);
    cur_y += head + 2.0;
    cur_x += 12.0;
    cur_w -= 24.0;
}

void end_group() {
    cur_y += 12.0 - theme.gap;
    sset(group_key ^ SALT_CONTENT, cur_y - group_top);
    cur_x = group_x;
    cur_w = group_w;
    cur_y += theme.gap;
}

bool col_active = false;
float64 col_x = 0, col_w = 0, col_top = 0, col_bottom = 0;

// Side-by-side columns: column(0.0, 0.5) ... column(0.5, 1.0) ... end_columns().
// from/to are fractions of the available width.
void column(float64 from, float64 to) {
    if (!col_active) {
        col_active = true;
        col_x = cur_x;
        col_w = cur_w;
        col_top = cur_y;
        col_bottom = cur_y;
    }
    if (cur_y > col_bottom) col_bottom = cur_y;
    float64 half_gap = theme.gap * 0.5;
    cur_x = col_x + col_w * from + (from > 0.0 ? half_gap : 0.0);
    cur_w = col_w * (to - from) - (from > 0.0 ? half_gap : 0.0) - (to < 1.0 ? half_gap : 0.0);
    cur_y = col_top;
}

void end_columns() {
    if (!col_active) return;
    if (cur_y > col_bottom) col_bottom = cur_y;
    cur_x = col_x;
    cur_w = col_w;
    cur_y = col_bottom;
    col_active = false;
}

// Empty framed area with a centred caption, for previews and not-yet-built panels.
void placeholder(const std::string& caption, float64 height) {
    float64 x, y, w;
    next_row(height, x, y, w);
    fill(x, y, w, height, mix(theme.window_bg, theme.widget_bg, 0.45), theme.rounding);
    outline(x, y, w, height, theme.border, theme.rounding);
    vec2 size = text_size(caption);
    text(caption, x + (w - size.x) * 0.5, y + (height - size.y) * 0.5, theme.text_muted);
}

// Label on the left, segmented control with a sliding thumb on the right.
bool segmented(const std::string& label_text, const std::vector<std::string>& items, int64& index) {
    uint64 base = widget_id(label_text);
    float64 x, y, w, h = theme.row_height;
    bool rowed = take_row(h, x, y, w);
    if (!rowed) text_in_row(visible(label_text), x, y, h, theme.text);
    if (items.size() == 0) return false;
    float64 bw = rowed ? w : w * 0.5, bx = x + w - bw, cell = bw / static_cast<float64>(items.size());
    fill(bx, y, bw, h, theme.widget_bg, theme.rounding);
    outline(bx, y, bw, h, theme.border, theme.rounding);
    bool changed = false;
    for (uint64 i = 0; i < items.size(); i += 1) {
        bool hot, held;
        if (click_behavior(base ^ ((i + 1) * GOLDEN), bx + cell * static_cast<float64>(i), y, cell, h, hot, held) && index != static_cast<int64>(i)) {
            index = static_cast<int64>(i);
            changed = true;
        }
    }
    float64 thumb = spring_smooth(base ^ SALT_IND, cell * static_cast<float64>(index));
    fill(bx + thumb + 2.0, y + 2.0, cell - 4.0, h - 4.0, theme.widget_hover, theme.rounding - 2.0);
    for (uint64 i = 0; i < items.size(); i += 1) {
        float64 cx = bx + cell * static_cast<float64>(i);
        bool selected = index == static_cast<int64>(i);
        text_in_row(items[i], cx + (cell - text_size(items[i]).x) * 0.5, y, h, selected ? theme.text : theme.text_muted);
    }
    return changed;
}

// ----------------------------------------------------------------------------
// Element rows (layout after Esia Cipher's Group / Row):
//
//   eui::group("Playback");                         // small caption with a hairline
//   eui::row("Volume", "Master output level");      // title + description on the left...
//   eui::slider_int("##volume", volume, 0, 100);    // ...and the next widget on the right
//
// The widget after row() is placed in the row's control slot (at most 42 % of the
// row) and does not draw its own label, so give it a "##id" label.
// ----------------------------------------------------------------------------

color with_alpha(color c, float64 a) { return color(c.r, c.g, c.b, static_cast<uint8>(255.0 * clampf(a, 0.0, 1.0))); }

void text_px(const std::string& s, float64 x, float64 y, color c, float64 px) {
    render::draw_text(s, vec2(floor(x + 0.5), floor(y + 0.5)), faded(c), font, 0, color(0, 0, 0, 0), 0.0, px);
}

std::string upper(const std::string& s);
float64 spaced_text(const std::string& s, float64 x, float64 y, color c, float64 px, float64 spacing);

void group(const std::string& caption_text) {
    std::string caption = upper(caption_text);
    float64 x = cur_x, y = cur_y, w = cur_w, h = 38.0;
    cur_y += h + 6.0;
    row_pending = false;
    row_index = 0;
    float64 px = 12.5;
    vec2 size = render::get_text_size(font, caption, px);
    float64 cy = floor(y + h - 11.0);
    float64 end = spaced_text(caption, x + 12.0, cy - size.y * 0.5, with_alpha(theme.text, 0.50), px, 0.9);
    float64 lx = x + 12.0 + end + 12.0;
    if (lx < x + w) fill(lx, cy, x + w - lx, 1.0, with_alpha(theme.text, 0.07), 0.0);
}

// Greedy word wrap to max_w pixels.
std::vector<std::string> wrap(const std::string& s, float64 max_w, float64 px) {
    std::vector<std::string> lines;
    std::string current = "", word = "";
    for (uint64 i = 0; i <= s.size(); i += 1) {
        bool at_end = i == s.size();
        if (!at_end && s[i] != ' ') { word += s.substr(i, 1); continue; }
        if (word.size() == 0) continue;
        std::string trial = current.size() == 0 ? word : current + " " + word;
        if (current.size() != 0 && render::get_text_size(font, trial, px).x > max_w) {
            lines.push_back(current);
            current = word;
        } else current = trial;
        word = "";
    }
    if (current.size() != 0) lines.push_back(current);
    return lines;
}

void row(const std::string& title, const std::string& desc) {
    bool has_desc = desc.size() != 0;
    float64 x = cur_x, y = cur_y, w = cur_w;
    float64 small = theme.font_px - 2.0, title_h = text_size("Ag").y;
    float64 text_max = w * 0.58 - 36.0;
    if (text_max < 80.0) text_max = 80.0;
    std::vector<std::string> lines;
    float64 line_h = 0.0;
    if (has_desc) {
        lines = wrap(desc, text_max, small);
        line_h = render::get_text_size(font, "Ag", small).y + 2.0;
    }
    float64 h = 42.0;
    if (has_desc) {
        float64 need = 12.0 + title_h + 3.0 + line_h * static_cast<float64>(lines.size()) + 12.0;
        if (need > h) h = need;
    }
    cur_y += h + 6.0;
    uint64 id = hash(title, win_id ^ (static_cast<uint64>(row_index + 1) * GOLDEN));
    bool over = active_id == 0 && hovered(x, y, w, h);
    float64 hover = spring_snappy(id, over ? 1.0 : 0.0);
    if (hover > 0.004) fill(x, y, w, h, with_alpha(theme.text, 0.03 * hover), theme.rounding);
    if (row_index > 0) fill(x + 12.0, y - 3.0, w - 24.0, 1.0, with_alpha(theme.text, 0.06), 0.0);
    if (has_desc) {
        text(visible(title), x + 12.0, y + 12.0, theme.text);
        for (uint64 i = 0; i < lines.size(); i += 1)
            text_px(lines[i], x + 12.0, y + 12.0 + title_h + 3.0 + line_h * static_cast<float64>(i), theme.text_muted, small);
    } else text_in_row(visible(title), x + 12.0, y, h, theme.text);
    row_index += 1;
    row_pending = true;
    row_slot_w = w * 0.42;
    row_slot_x = x + w - 6.0 - row_slot_w;
    row_slot_cy = y + h * 0.5;
    row_hx = x; row_hy = y; row_hw = w; row_hh = h;
}

// ----------------------------------------------------------------------------
// Icons: 111 icons from Lucide (lucide.dev), flattened to polylines on Lucide's
// 24-unit grid and rasterized on first use into a cached texture per pixel size. The curves were taken from Esia Cipher's generated table.
//
//   eui::icon("settings", cx, cy, 18.0, eui::theme.text);      // centred on (cx, cy)
//   int64 i = eui::icon_index("settings");  eui::icon_at(i, cx, cy, 18.0, c);   // cached lookup
//
// Lucide's license (ISC):
//   Copyright (c) Lucide Icons and Contributors
//   Permission to use, copy, modify, and/or distribute this software for any purpose with or
//   without fee is hereby granted, provided that the above copyright notice and this permission
//   notice appear in all copies. THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL
//   WARRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY
//   AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR
//   CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
//   WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN
//   CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
//   Some Lucide icons derive from Feather (MIT, Copyright (c) 2013-2023 Cole Bemis); see
//   https://lucide.dev/license for the list.
// ----------------------------------------------------------------------------

const int64 ICON_COUNT = 111;
const std::string ICON_NAMES[111] = {
    "settings", "sliders-horizontal", "user", "users", "house", "search", "bell", "eye",
    "eye-off", "keyboard", "mouse", "palette", "layout-dashboard", "layout-grid", "monitor", "sun",
    "moon", "check", "x", "plus", "minus", "chevron-down", "chevron-up", "chevron-left",
    "chevron-right", "info", "circle-alert", "triangle-alert", "star", "heart", "lock", "lock-open",
    "folder", "file", "save", "trash", "download", "upload", "refresh-cw", "play",
    "pause", "volume-2", "wifi", "globe", "clock", "calendar", "type", "image",
    "code", "terminal", "copy", "pencil", "link", "zap", "shield", "cpu",
    "database", "list", "menu", "funnel", "wrench", "package", "layers", "box",
    "square", "circle", "maximize-2", "minimize-2", "power", "bookmark", "tag", "mail",
    "message-square", "move-horizontal", "pipette", "table", "chart-line", "droplets", "orbit", "activity",
    "shapes", "rows-3", "toggle-right", "square-check", "list-checks", "sliders-vertical", "columns-3", "hash",
    "file-text", "chevrons-up-down", "mouse-pointer-click", "panel-top", "list-tree", "text-cursor-input", "circle-check", "circle-x",
    "party-popper", "sparkles", "arrow-left", "arrow-right", "arrow-up", "arrow-down", "ellipsis", "rocket",
    "step-forward", "rewind", "bell-ring", "radar", "folder-open", "arrow-up-down", "gauge"
};
const int64 ICON_START[111] = {
    0, 409, 455, 638, 901, 998, 1201, 1406, 1707, 1948, 2058, 2269, 2615, 2796, 2977, 3057,
    3215, 3447, 3455, 3466, 3477, 3483, 3491, 3499, 3507, 3515, 3723, 3931, 4011, 4145, 4357, 4506,
    4649, 4741, 4828, 4940, 5030, 5080, 5130, 5315, 5385, 5476, 5638, 5785, 6087, 6292, 6377, 6413,
    6565, 6580, 6593, 6712, 6793, 7024, 7136, 7330, 7505, 7873, 7904, 7920, 7994, 8188, 8281, 8387,
    8475, 8545, 8743, 8768, 8793, 8946, 9022, 9131, 9218, 9294, 9314, 9470, 9555, 9586, 9871, 10285,
    10347, 10547, 10627, 10926, 11003, 11033, 11079, 11159, 11180, 11282, 11297, 11371, 11446, 11502, 11652, 11857,
    12065, 12311, 12498, 12511, 12524, 12537, 12550, 12662, 12975, 13050, 13177, 13444, 13833, 13955, 13980
};
// per icon: stroke count, then per stroke: point count (negative: a filled dot), x0, y0, x1, y1...
const float64 ICON_DATA[14133] = {
    2.0, 157.0, 9.67, 4.14, 9.75, 3.7, 9.91, 3.3, 10.14, 2.94, 10.43, 2.63, 10.76, 2.37, 11.14, 2.18, 11.56, 2.06, 12.0, 2.02,
    12.44, 2.06, 12.86, 2.18, 13.24, 2.37, 13.57, 2.63, 13.86, 2.94, 14.09, 3.3, 14.25, 3.7, 14.33, 4.14, 14.41, 4.58, 14.58, 4.99,
    14.82, 5.37, 15.12, 5.69, 15.49, 5.96, 15.9, 6.14, 16.34, 6.25, 16.78, 6.27, 17.22, 6.2, 17.65, 6.05, 18.07, 5.91, 18.49, 5.84,
    18.92, 5.86, 19.33, 5.95, 19.72, 6.12, 20.07, 6.35, 20.38, 6.65, 20.64, 7.01, 20.83, 7.41, 20.93, 7.83, 20.96, 8.26, 20.9, 8.68,
    20.78, 9.08, 20.58, 9.46, 20.31, 9.79, 19.98, 10.09, 19.64, 10.38, 19.36, 10.73, 19.16, 11.12, 19.03, 11.55, 18.98, 12.0, 19.03, 12.45,
    19.15, 12.88, 19.36, 13.27, 19.64, 13.62, 19.98, 13.91, 20.31, 14.21, 20.58, 14.54, 20.78, 14.92, 20.9, 15.32, 20.96, 15.74, 20.93, 16.17,
    20.83, 16.59, 20.64, 16.99, 20.38, 17.35, 20.07, 17.65, 19.72, 17.88, 19.33, 18.05, 18.92, 18.14, 18.49, 18.16, 18.07, 18.09, 17.65, 17.95,
    17.22, 17.8, 16.78, 17.73, 16.34, 17.75, 15.9, 17.86, 15.49, 18.04, 15.12, 18.3, 14.82, 18.63, 14.58, 19.0, 14.41, 19.42, 14.33, 19.86,
    14.25, 20.3, 14.09, 20.7, 13.86, 21.06, 13.57, 21.37, 13.24, 21.63, 12.86, 21.82, 12.44, 21.94, 12.0, 21.98, 11.56, 21.94, 11.14, 21.82,
    10.76, 21.63, 10.43, 21.37, 10.14, 21.06, 9.91, 20.7, 9.75, 20.3, 9.67, 19.86, 9.59, 19.42, 9.42, 19.0, 9.19, 18.63, 8.88, 18.3,
    8.51, 18.04, 8.1, 17.86, 7.66, 17.75, 7.22, 17.73, 6.78, 17.8, 6.35, 17.95, 5.93, 18.09, 5.51, 18.16, 5.08, 18.14, 4.67, 18.05,
    4.28, 17.88, 3.93, 17.65, 3.62, 17.35, 3.36, 16.99, 3.17, 16.59, 3.07, 16.17, 3.04, 15.74, 3.1, 15.32, 3.22, 14.92, 3.42, 14.54,
    3.69, 14.21, 4.02, 13.91, 4.36, 13.62, 4.64, 13.27, 4.85, 12.88, 4.97, 12.45, 5.02, 12.0, 4.97, 11.55, 4.85, 11.12, 4.64, 10.73,
    4.36, 10.38, 4.02, 10.09, 3.69, 9.79, 3.42, 9.46, 3.22, 9.08, 3.1, 8.68, 3.05, 8.26, 3.07, 7.83, 3.17, 7.41, 3.36, 7.01,
    3.62, 6.65, 3.93, 6.35, 4.28, 6.12, 4.67, 5.96, 5.08, 5.86, 5.51, 5.85, 5.93, 5.91, 6.35, 6.05, 6.78, 6.2, 7.22, 6.27,
    7.66, 6.25, 8.1, 6.14, 8.51, 5.96, 8.88, 5.69, 9.18, 5.37, 9.42, 4.99, 9.59, 4.58, 9.67, 4.14, 46.0, 15.0, 12.0, 14.97,
    12.44, 14.87, 12.87, 14.72, 13.26, 14.52, 13.63, 14.26, 13.97, 13.97, 14.26, 13.63, 14.52, 13.26, 14.72, 12.87, 14.87, 12.44, 14.97, 12.0,
    15.0, 11.56, 14.97, 11.13, 14.87, 10.74, 14.72, 10.37, 14.52, 10.03, 14.26, 9.74, 13.97, 9.48, 13.63, 9.28, 13.26, 9.13, 12.87, 9.03,
    12.44, 9.0, 12.0, 9.03, 11.56, 9.13, 11.13, 9.28, 10.74, 9.48, 10.37, 9.74, 10.03, 10.03, 9.74, 10.37, 9.48, 10.74, 9.28, 11.13,
    9.13, 11.56, 9.03, 12.0, 9.0, 12.44, 9.03, 12.87, 9.13, 13.26, 9.28, 13.63, 9.48, 13.97, 9.74, 14.26, 10.03, 14.52, 10.37, 14.72,
    10.74, 14.87, 11.13, 14.97, 11.56, 15.0, 12.0, 15.0, 12.0, 9.0, 2.0, 10.0, 5.0, 3.0, 5.0, 2.0, 12.0, 19.0, 3.0, 19.0,
    2.0, 14.0, 3.0, 14.0, 7.0, 2.0, 16.0, 17.0, 16.0, 21.0, 2.0, 21.0, 12.0, 12.0, 12.0, 2.0, 21.0, 19.0, 16.0, 19.0,
    2.0, 21.0, 5.0, 14.0, 5.0, 2.0, 8.0, 10.0, 8.0, 14.0, 2.0, 8.0, 12.0, 3.0, 12.0, 2.0, 32.0, 19.0, 21.0, 19.0,
    19.0, 18.97, 18.53, 18.89, 18.08, 18.77, 17.65, 18.59, 17.24, 18.38, 16.85, 18.12, 16.5, 17.83, 16.17, 17.5, 15.88, 17.15, 15.62, 16.76,
    15.41, 16.35, 15.23, 15.92, 15.11, 15.47, 15.03, 15.0, 15.0, 9.0, 15.0, 8.53, 15.03, 8.08, 15.11, 7.65, 15.23, 7.24, 15.41, 6.85,
    15.62, 6.5, 15.88, 6.17, 16.17, 5.88, 16.5, 5.62, 16.85, 5.41, 17.24, 5.23, 17.65, 5.11, 18.08, 5.03, 18.53, 5.0, 19.0, 5.0,
    21.0, 58.0, 16.0, 7.0, 15.97, 7.47, 15.89, 7.92, 15.77, 8.35, 15.59, 8.76, 15.38, 9.15, 15.12, 9.5, 14.83, 9.83, 14.5, 10.12,
    14.15, 10.38, 13.76, 10.59, 13.35, 10.77, 12.92, 10.89, 12.47, 10.97, 12.0, 11.0, 11.53, 10.97, 11.08, 10.89, 10.65, 10.77, 10.24, 10.59,
    9.85, 10.38, 9.5, 10.12, 9.17, 9.83, 8.88, 9.5, 8.62, 9.15, 8.41, 8.76, 8.23, 8.35, 8.11, 7.92, 8.03, 7.47, 8.0, 7.0,
    8.03, 6.53, 8.11, 6.08, 8.23, 5.65, 8.41, 5.24, 8.62, 4.85, 8.88, 4.5, 9.17, 4.17, 9.5, 3.88, 9.85, 3.62, 10.24, 3.41,
    10.65, 3.23, 11.08, 3.11, 11.53, 3.03, 12.0, 3.0, 12.47, 3.03, 12.92, 3.11, 13.35, 3.23, 13.76, 3.41, 14.15, 3.62, 14.5, 3.88,
    14.83, 4.17, 15.12, 4.5, 15.38, 4.85, 15.59, 5.24, 15.77, 5.65, 15.89, 6.08, 15.97, 6.53, 16.0, 7.0, 16.0, 7.0, 4.0, 32.0,
    16.0, 21.0, 16.0, 19.0, 15.97, 18.53, 15.89, 18.08, 15.77, 17.65, 15.59, 17.24, 15.38, 16.85, 15.12, 16.5, 14.83, 16.17, 14.5, 15.88,
    14.15, 15.62, 13.76, 15.41, 13.35, 15.23, 12.92, 15.11, 12.47, 15.03, 12.0, 15.0, 6.0, 15.0, 5.53, 15.03, 5.08, 15.11, 4.65, 15.23,
    4.24, 15.41, 3.85, 15.62, 3.5, 15.88, 3.17, 16.17, 2.88, 16.5, 2.62, 16.85, 2.41, 17.24, 2.23, 17.65, 2.11, 18.08, 2.03, 18.53,
    2.0, 19.0, 2.0, 21.0, 25.0, 16.0, 3.13, 16.43, 3.27, 16.83, 3.45, 17.21, 3.67, 17.56, 3.93, 17.88, 4.23, 18.16, 4.55, 18.41,
    4.91, 18.61, 5.29, 18.78, 5.69, 18.9, 6.11, 18.97, 6.55, 19.0, 7.0, 18.97, 7.45, 18.9, 7.89, 18.78, 8.31, 18.61, 8.71, 18.41,
    9.09, 18.16, 9.45, 17.88, 9.77, 17.56, 10.07, 17.21, 10.33, 16.83, 10.55, 16.43, 10.73, 16.0, 10.87, 14.0, 22.0, 21.0, 22.0, 19.0,
    21.97, 18.55, 21.9, 18.11, 21.78, 17.69, 21.61, 17.29, 21.41, 16.91, 21.16, 16.55, 20.88, 16.23, 20.56, 15.93, 20.21, 15.67, 19.84, 15.45,
    19.43, 15.27, 19.0, 15.13, 58.0, 13.0, 7.0, 12.97, 7.47, 12.89, 7.92, 12.77, 8.35, 12.59, 8.76, 12.38, 9.15, 12.12, 9.5, 11.83,
    9.83, 11.5, 10.12, 11.15, 10.38, 10.76, 10.59, 10.35, 10.77, 9.92, 10.89, 9.47, 10.97, 9.0, 11.0, 8.53, 10.97, 8.08, 10.89, 7.65,
    10.77, 7.24, 10.59, 6.85, 10.38, 6.5, 10.12, 6.17, 9.83, 5.88, 9.5, 5.62, 9.15, 5.41, 8.76, 5.23, 8.35, 5.11, 7.92, 5.03,
    7.47, 5.0, 7.0, 5.03, 6.53, 5.11, 6.08, 5.23, 5.65, 5.41, 5.24, 5.62, 4.85, 5.88, 4.5, 6.17, 4.17, 6.5, 3.88, 6.85,
    3.62, 7.24, 3.41, 7.65, 3.23, 8.08, 3.11, 8.53, 3.03, 9.0, 3.0, 9.47, 3.03, 9.92, 3.11, 10.35, 3.23, 10.76, 3.41, 11.15,
    3.62, 11.5, 3.88, 11.83, 4.17, 12.12, 4.5, 12.38, 4.85, 12.59, 5.24, 12.77, 5.65, 12.89, 6.08, 12.97, 6.53, 13.0, 7.0, 13.0,
    7.0, 2.0, 12.0, 15.0, 21.0, 15.0, 13.0, 14.92, 12.61, 14.71, 12.29, 14.39, 12.08, 14.0, 12.0, 10.0, 12.0, 9.61, 12.08, 9.29,
    12.29, 9.08, 12.61, 9.0, 13.0, 9.0, 21.0, 35.0, 3.0, 10.0, 3.05, 9.57, 3.19, 9.16, 3.41, 8.79, 3.71, 8.47, 10.71, 2.47,
    11.05, 2.24, 11.42, 2.09, 11.8, 2.01, 12.2, 2.01, 12.58, 2.09, 12.95, 2.24, 13.29, 2.47, 20.29, 8.47, 20.59, 8.79, 20.81, 9.16,
    20.95, 9.57, 21.0, 10.0, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0,
    5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 10.0, 2.0, 2.0,
    21.0, 21.0, 16.66, 16.66, 98.0, 19.0, 11.0, 18.98, 11.55, 18.93, 12.09, 18.84, 12.61, 18.71, 13.13, 18.56, 13.63, 18.37, 14.11, 18.15,
    14.58, 17.91, 15.04, 17.63, 15.47, 17.33, 15.89, 17.01, 16.28, 16.66, 16.66, 16.28, 17.01, 15.89, 17.33, 15.47, 17.63, 15.04, 17.91, 14.58,
    18.15, 14.11, 18.37, 13.63, 18.56, 13.13, 18.71, 12.61, 18.84, 12.09, 18.93, 11.55, 18.98, 11.0, 19.0, 10.45, 18.98, 9.91, 18.93, 9.39,
    18.84, 8.87, 18.71, 8.37, 18.56, 7.89, 18.37, 7.42, 18.15, 6.96, 17.91, 6.53, 17.63, 6.11, 17.33, 5.72, 17.01, 5.34, 16.66, 4.99,
    16.28, 4.67, 15.89, 4.37, 15.47, 4.09, 15.04, 3.85, 14.58, 3.63, 14.11, 3.44, 13.63, 3.29, 13.13, 3.16, 12.61, 3.07, 12.09, 3.02,
    11.55, 3.0, 11.0, 3.02, 10.45, 3.07, 9.91, 3.16, 9.39, 3.29, 8.87, 3.44, 8.37, 3.63, 7.89, 3.85, 7.42, 4.09, 6.96, 4.37,
    6.53, 4.67, 6.11, 4.99, 5.72, 5.34, 5.34, 5.72, 4.99, 6.11, 4.67, 6.53, 4.37, 6.96, 4.09, 7.42, 3.85, 7.89, 3.63, 8.37,
    3.44, 8.87, 3.29, 9.39, 3.16, 9.91, 3.07, 10.45, 3.02, 11.0, 3.0, 11.55, 3.02, 12.09, 3.07, 12.61, 3.16, 13.13, 3.29, 13.63,
    3.44, 14.11, 3.63, 14.58, 3.85, 15.04, 4.09, 15.47, 4.37, 15.89, 4.67, 16.28, 4.99, 16.66, 5.34, 17.01, 5.72, 17.33, 6.11, 17.63,
    6.53, 17.91, 6.96, 18.15, 7.42, 18.37, 7.89, 18.56, 8.37, 18.71, 8.87, 18.84, 9.39, 18.93, 9.91, 18.98, 10.45, 19.0, 11.0, 19.0,
    11.0, 2.0, 11.0, 10.27, 21.0, 10.52, 21.34, 10.83, 21.62, 11.18, 21.83, 11.58, 21.96, 12.0, 22.0, 12.42, 21.96, 12.82, 21.83, 13.17,
    21.62, 13.48, 21.34, 13.73, 21.0, 90.0, 3.26, 15.32, 3.06, 15.65, 3.0, 16.03, 3.09, 16.4, 3.31, 16.72, 3.62, 16.93, 4.0, 17.0,
    20.0, 17.0, 20.38, 16.93, 20.69, 16.72, 20.91, 16.41, 21.0, 16.03, 20.94, 15.66, 20.74, 15.33, 20.5, 15.08, 20.27, 14.84, 20.04, 14.58,
    19.81, 14.31, 19.58, 14.02, 19.37, 13.71, 19.16, 13.38, 18.96, 13.03, 18.78, 12.64, 18.61, 12.22, 18.46, 11.76, 18.33, 11.26, 18.21, 10.71,
    18.12, 10.11, 18.06, 9.47, 18.01, 8.76, 18.0, 8.0, 17.98, 7.53, 17.93, 7.07, 17.84, 6.62, 17.72, 6.19, 17.57, 5.77, 17.39, 5.36,
    17.18, 4.97, 16.94, 4.6, 16.68, 4.25, 16.39, 3.92, 16.08, 3.61, 15.75, 3.32, 15.4, 3.06, 15.03, 2.82, 14.64, 2.61, 14.23, 2.43,
    13.81, 2.28, 13.38, 2.16, 12.93, 2.07, 12.47, 2.02, 12.0, 2.0, 11.53, 2.02, 11.07, 2.07, 10.62, 2.16, 10.19, 2.28, 9.77, 2.43,
    9.36, 2.61, 8.97, 2.82, 8.6, 3.06, 8.25, 3.32, 7.92, 3.61, 7.61, 3.92, 7.32, 4.25, 7.06, 4.6, 6.82, 4.97, 6.61, 5.36,
    6.43, 5.77, 6.28, 6.19, 6.16, 6.62, 6.07, 7.07, 6.02, 7.53, 6.0, 8.0, 5.99, 8.76, 5.94, 9.47, 5.88, 10.11, 5.79, 10.71,
    5.67, 11.26, 5.54, 11.76, 5.39, 12.22, 5.22, 12.64, 5.04, 13.03, 4.84, 13.38, 4.63, 13.71, 4.42, 14.02, 4.19, 14.31, 3.96, 14.58,
    3.73, 14.83, 3.5, 15.08, 3.26, 15.32, 2.0, 103.0, 2.06, 12.35, 2.01, 12.12, 2.01, 11.88, 2.06, 11.65, 2.28, 11.16, 2.52, 10.68,
    2.79, 10.21, 3.07, 9.76, 3.38, 9.33, 3.7, 8.91, 4.05, 8.52, 4.41, 8.14, 4.79, 7.78, 5.18, 7.44, 5.59, 7.12, 6.02, 6.82,
    6.46, 6.54, 6.91, 6.28, 7.38, 6.04, 7.86, 5.83, 8.34, 5.64, 8.84, 5.47, 9.35, 5.33, 9.87, 5.21, 10.39, 5.12, 10.92, 5.05,
    11.46, 5.01, 12.0, 5.0, 12.54, 5.01, 13.08, 5.05, 13.61, 5.12, 14.13, 5.21, 14.65, 5.33, 15.16, 5.47, 15.66, 5.64, 16.14, 5.83,
    16.62, 6.04, 17.09, 6.28, 17.54, 6.54, 17.98, 6.82, 18.41, 7.12, 18.82, 7.44, 19.21, 7.78, 19.59, 8.14, 19.95, 8.52, 20.3, 8.91,
    20.62, 9.33, 20.93, 9.76, 21.21, 10.21, 21.48, 10.68, 21.72, 11.16, 21.94, 11.65, 21.99, 11.88, 21.99, 12.12, 21.94, 12.35, 21.72, 12.84,
    21.48, 13.32, 21.21, 13.79, 20.93, 14.24, 20.62, 14.67, 20.3, 15.09, 19.95, 15.48, 19.59, 15.86, 19.21, 16.22, 18.82, 16.56, 18.41, 16.88,
    17.98, 17.18, 17.54, 17.46, 17.09, 17.72, 16.62, 17.96, 16.14, 18.17, 15.66, 18.36, 15.16, 18.53, 14.65, 18.67, 14.13, 18.79, 13.61, 18.88,
    13.08, 18.95, 12.54, 18.99, 12.0, 19.0, 11.46, 18.99, 10.92, 18.95, 10.39, 18.88, 9.87, 18.79, 9.35, 18.67, 8.84, 18.53, 8.34, 18.36,
    7.86, 18.17, 7.38, 17.96, 6.91, 17.72, 6.46, 17.46, 6.02, 17.18, 5.59, 16.88, 5.18, 16.56, 4.79, 16.22, 4.41, 15.86, 4.05, 15.48,
    3.7, 15.09, 3.38, 14.67, 3.07, 14.24, 2.79, 13.79, 2.52, 13.32, 2.28, 12.84, 2.06, 12.35, 46.0, 15.0, 12.0, 14.97, 12.44, 14.87,
    12.87, 14.72, 13.26, 14.52, 13.63, 14.26, 13.97, 13.97, 14.26, 13.63, 14.52, 13.26, 14.72, 12.87, 14.87, 12.44, 14.97, 12.0, 15.0, 11.56,
    14.97, 11.13, 14.87, 10.74, 14.72, 10.37, 14.52, 10.03, 14.26, 9.74, 13.97, 9.48, 13.63, 9.28, 13.26, 9.13, 12.87, 9.03, 12.44, 9.0,
    12.0, 9.03, 11.56, 9.13, 11.13, 9.28, 10.74, 9.48, 10.37, 9.74, 10.03, 10.03, 9.74, 10.37, 9.48, 10.74, 9.28, 11.13, 9.13, 11.56,
    9.03, 12.0, 9.0, 12.44, 9.03, 12.87, 9.13, 13.26, 9.28, 13.63, 9.48, 13.97, 9.74, 14.26, 10.03, 14.52, 10.37, 14.72, 10.74, 14.87,
    11.13, 14.97, 11.56, 15.0, 12.0, 15.0, 12.0, 4.0, 34.0, 10.73, 5.07, 11.33, 5.02, 11.92, 5.0, 12.51, 5.01, 13.1, 5.05, 13.68,
    5.13, 14.25, 5.23, 14.81, 5.37, 15.36, 5.54, 15.9, 5.73, 16.43, 5.95, 16.94, 6.2, 17.44, 6.48, 17.93, 6.78, 18.4, 7.11, 18.85,
    7.46, 19.28, 7.84, 19.69, 8.24, 20.09, 8.66, 20.46, 9.11, 20.8, 9.58, 21.13, 10.07, 21.42, 10.58, 21.69, 11.1, 21.94, 11.65, 21.99,
    11.88, 21.99, 12.12, 21.94, 12.35, 21.74, 12.79, 21.53, 13.22, 21.3, 13.64, 21.05, 14.05, 20.78, 14.45, 20.49, 14.84, 23.0, 14.09, 14.16,
    13.75, 14.44, 13.38, 14.66, 12.99, 14.83, 12.59, 14.94, 12.18, 14.99, 11.77, 14.99, 11.36, 14.93, 10.96, 14.81, 10.57, 14.64, 10.21, 14.41,
    9.88, 14.12, 9.59, 13.79, 9.36, 13.43, 9.19, 13.04, 9.07, 12.64, 9.01, 12.23, 9.01, 11.82, 9.06, 11.41, 9.17, 11.01, 9.34, 10.62,
    9.56, 10.25, 9.84, 9.91, 59.0, 17.48, 17.5, 17.07, 17.73, 16.66, 17.94, 16.24, 18.13, 15.81, 18.3, 15.37, 18.46, 14.93, 18.59, 14.49,
    18.71, 14.04, 18.8, 13.59, 18.88, 13.14, 18.94, 12.68, 18.98, 12.23, 19.0, 11.77, 19.0, 11.31, 18.98, 10.85, 18.94, 10.4, 18.88, 9.94,
    18.8, 9.49, 18.7, 9.04, 18.58, 8.59, 18.45, 8.15, 18.29, 7.72, 18.11, 7.3, 17.92, 6.89, 17.71, 6.49, 17.48, 6.1, 17.24, 5.72,
    16.98, 5.36, 16.7, 5.0, 16.41, 4.66, 16.11, 4.34, 15.79, 4.02, 15.45, 3.72, 15.11, 3.44, 14.75, 3.17, 14.38, 2.91, 13.99, 2.68,
    13.6, 2.45, 13.19, 2.25, 12.78, 2.06, 12.35, 2.01, 12.12, 2.01, 11.88, 2.06, 11.65, 2.25, 11.23, 2.45, 10.81, 2.67, 10.4, 2.91,
    10.01, 3.16, 9.63, 3.43, 9.25, 3.72, 8.89, 4.02, 8.55, 4.33, 8.21, 4.66, 7.89, 5.01, 7.58, 5.36, 7.29, 5.73, 7.02, 6.11,
    6.75, 6.51, 6.51, 2.0, 2.0, 2.0, 22.0, 22.0, 9.0, 2.0, 10.0, 8.0, 10.01, 8.0, 2.0, 12.0, 12.0, 12.01, 12.0, 2.0,
    14.0, 8.0, 14.01, 8.0, 2.0, 16.0, 12.0, 16.01, 12.0, 2.0, 18.0, 8.0, 18.01, 8.0, 2.0, 6.0, 8.0, 6.01, 8.0, 2.0,
    7.0, 16.0, 17.0, 16.0, 2.0, 8.0, 12.0, 8.01, 12.0, 34.0, 4.0, 4.0, 20.0, 4.0, 20.46, 4.05, 20.88, 4.2, 21.25, 4.44,
    21.56, 4.75, 21.8, 5.12, 21.95, 5.54, 22.0, 6.0, 22.0, 18.0, 21.95, 18.46, 21.8, 18.88, 21.56, 19.25, 21.25, 19.56, 20.88, 19.8,
    20.46, 19.95, 20.0, 20.0, 4.0, 20.0, 3.54, 19.95, 3.12, 19.8, 2.75, 19.56, 2.44, 19.25, 2.2, 18.88, 2.05, 18.46, 2.0, 18.0,
    2.0, 6.0, 2.05, 5.54, 2.2, 5.12, 2.44, 4.75, 2.75, 4.44, 3.12, 4.2, 3.54, 4.05, 4.0, 4.0, 4.0, 4.0, 2.0, 102.0,
    12.0, 2.0, 12.0, 2.0, 12.48, 2.02, 12.95, 2.06, 13.41, 2.14, 13.86, 2.25, 14.3, 2.39, 14.73, 2.55, 15.14, 2.74, 15.53, 2.96,
    15.91, 3.2, 16.28, 3.46, 16.62, 3.74, 16.95, 4.05, 17.26, 4.38, 17.54, 4.72, 17.8, 5.09, 18.04, 5.47, 18.26, 5.86, 18.45, 6.27,
    18.61, 6.7, 18.75, 7.14, 18.86, 7.59, 18.94, 8.05, 18.98, 8.52, 19.0, 9.0, 19.0, 15.0, 18.98, 15.48, 18.94, 15.95, 18.86, 16.41,
    18.75, 16.86, 18.61, 17.3, 18.45, 17.73, 18.26, 18.14, 18.04, 18.53, 17.8, 18.91, 17.54, 19.28, 17.26, 19.62, 16.95, 19.95, 16.62, 20.26,
    16.28, 20.54, 15.91, 20.8, 15.53, 21.04, 15.14, 21.26, 14.73, 21.45, 14.3, 21.61, 13.86, 21.75, 13.41, 21.86, 12.95, 21.94, 12.48, 21.98,
    12.0, 22.0, 12.0, 22.0, 11.52, 21.98, 11.05, 21.94, 10.59, 21.86, 10.14, 21.75, 9.7, 21.61, 9.27, 21.45, 8.86, 21.26, 8.47, 21.04,
    8.09, 20.8, 7.72, 20.54, 7.38, 20.26, 7.05, 19.95, 6.74, 19.62, 6.46, 19.28, 6.2, 18.91, 5.96, 18.53, 5.74, 18.14, 5.55, 17.73,
    5.39, 17.3, 5.25, 16.86, 5.14, 16.41, 5.06, 15.95, 5.02, 15.48, 5.0, 15.0, 5.0, 9.0, 5.02, 8.52, 5.06, 8.05, 5.14, 7.59,
    5.25, 7.14, 5.39, 6.7, 5.55, 6.27, 5.74, 5.86, 5.96, 5.47, 6.2, 5.09, 6.46, 4.72, 6.74, 4.38, 7.05, 4.05, 7.38, 3.74,
    7.72, 3.46, 8.09, 3.2, 8.47, 2.96, 8.86, 2.74, 9.27, 2.55, 9.7, 2.39, 10.14, 2.25, 10.59, 2.14, 11.05, 2.06, 11.52, 2.02,
    12.0, 2.0, 12.0, 2.0, 2.0, 12.0, 6.0, 12.0, 10.0, 5.0, 114.0, 12.0, 22.0, 11.32, 21.98, 10.64, 21.91, 9.98, 21.8, 9.34,
    21.64, 8.72, 21.45, 8.11, 21.21, 7.52, 20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93, 19.07, 4.49, 18.6, 4.08,
    18.11, 3.71, 17.59, 3.37, 17.05, 3.06, 16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09, 13.36, 2.02, 12.68, 2.0,
    12.0, 2.02, 11.32, 2.09, 10.64, 2.2, 9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37, 6.95, 3.71, 6.41, 4.08,
    5.89, 4.49, 5.4, 4.93, 4.93, 5.4, 4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11, 2.79, 8.72, 2.55, 9.34,
    2.36, 9.98, 2.2, 10.64, 2.09, 11.32, 2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.08, 14.02, 2.18, 14.66, 2.32, 15.28, 2.5, 15.89,
    2.71, 16.48, 2.95, 17.05, 3.23, 17.59, 3.54, 18.11, 3.88, 18.6, 4.24, 19.07, 4.64, 19.51, 5.06, 19.92, 5.5, 20.29, 5.97, 20.63,
    6.46, 20.94, 6.97, 21.21, 7.5, 21.45, 8.04, 21.64, 8.61, 21.8, 9.19, 21.91, 9.78, 21.98, 10.38, 22.0, 11.0, 21.98, 11.46, 21.92,
    11.9, 21.82, 12.33, 21.69, 12.74, 21.52, 13.14, 21.32, 13.52, 21.09, 13.88, 20.82, 14.22, 20.54, 14.54, 20.22, 14.82, 19.88, 15.09, 19.52,
    15.32, 19.14, 15.52, 18.74, 15.69, 18.33, 15.82, 17.9, 15.92, 17.46, 15.98, 17.0, 16.0, 14.75, 16.0, 14.36, 16.04, 14.0, 16.17, 13.67,
    16.37, 13.4, 16.64, 13.18, 16.97, 13.05, 17.33, 13.0, 17.72, 13.03, 18.1, 13.15, 18.46, 13.35, 18.8, 13.65, 19.2, 13.85, 19.54, 13.97,
    19.9, 14.0, 20.28, 13.95, 20.67, 13.82, 21.03, 13.6, 21.36, 13.33, 21.63, 13.0, 21.83, 12.64, 21.96, 12.25, 22.0, 12.0, 22.0, -14.0,
    14.0, 6.5, 13.93, 6.75, 13.75, 6.93, 13.5, 7.0, 13.25, 6.93, 13.07, 6.75, 13.0, 6.5, 13.07, 6.25, 13.25, 6.07, 13.5, 6.0,
    13.75, 6.07, 13.93, 6.25, 14.0, 6.5, 14.0, 6.5, -14.0, 18.0, 10.5, 17.93, 10.75, 17.75, 10.93, 17.5, 11.0, 17.25, 10.93, 17.07,
    10.75, 17.0, 10.5, 17.07, 10.25, 17.25, 10.07, 17.5, 10.0, 17.75, 10.07, 17.93, 10.25, 18.0, 10.5, 18.0, 10.5, -14.0, 7.0, 12.5,
    6.93, 12.75, 6.75, 12.93, 6.5, 13.0, 6.25, 12.93, 6.07, 12.75, 6.0, 12.5, 6.07, 12.25, 6.25, 12.07, 6.5, 12.0, 6.75, 12.07,
    6.93, 12.25, 7.0, 12.5, 7.0, 12.5, -14.0, 9.0, 7.5, 8.93, 7.75, 8.75, 7.93, 8.5, 8.0, 8.25, 7.93, 8.07, 7.75, 8.0,
    7.5, 8.07, 7.25, 8.25, 7.07, 8.5, 7.0, 8.75, 7.07, 8.93, 7.25, 9.0, 7.5, 9.0, 7.5, 4.0, 22.0, 4.0, 3.0, 9.0,
    3.0, 9.39, 3.08, 9.71, 3.29, 9.92, 3.61, 10.0, 4.0, 10.0, 11.0, 9.92, 11.39, 9.71, 11.71, 9.39, 11.92, 9.0, 12.0, 4.0,
    12.0, 3.61, 11.92, 3.29, 11.71, 3.08, 11.39, 3.0, 11.0, 3.0, 4.0, 3.08, 3.61, 3.29, 3.29, 3.61, 3.08, 4.0, 3.0, 4.0,
    3.0, 22.0, 15.0, 3.0, 20.0, 3.0, 20.39, 3.08, 20.71, 3.29, 20.92, 3.61, 21.0, 4.0, 21.0, 7.0, 20.92, 7.39, 20.71, 7.71,
    20.39, 7.92, 20.0, 8.0, 15.0, 8.0, 14.61, 7.92, 14.29, 7.71, 14.08, 7.39, 14.0, 7.0, 14.0, 4.0, 14.08, 3.61, 14.29, 3.29,
    14.61, 3.08, 15.0, 3.0, 15.0, 3.0, 22.0, 15.0, 12.0, 20.0, 12.0, 20.39, 12.08, 20.71, 12.29, 20.92, 12.61, 21.0, 13.0, 21.0,
    20.0, 20.92, 20.39, 20.71, 20.71, 20.39, 20.92, 20.0, 21.0, 15.0, 21.0, 14.61, 20.92, 14.29, 20.71, 14.08, 20.39, 14.0, 20.0, 14.0,
    13.0, 14.08, 12.61, 14.29, 12.29, 14.61, 12.08, 15.0, 12.0, 15.0, 12.0, 22.0, 4.0, 16.0, 9.0, 16.0, 9.39, 16.08, 9.71, 16.29,
    9.92, 16.61, 10.0, 17.0, 10.0, 20.0, 9.92, 20.39, 9.71, 20.71, 9.39, 20.92, 9.0, 21.0, 4.0, 21.0, 3.61, 20.92, 3.29, 20.71,
    3.08, 20.39, 3.0, 20.0, 3.0, 17.0, 3.08, 16.61, 3.29, 16.29, 3.61, 16.08, 4.0, 16.0, 4.0, 16.0, 4.0, 22.0, 4.0, 3.0,
    9.0, 3.0, 9.39, 3.08, 9.71, 3.29, 9.92, 3.61, 10.0, 4.0, 10.0, 9.0, 9.92, 9.39, 9.71, 9.71, 9.39, 9.92, 9.0, 10.0,
    4.0, 10.0, 3.61, 9.92, 3.29, 9.71, 3.08, 9.39, 3.0, 9.0, 3.0, 4.0, 3.08, 3.61, 3.29, 3.29, 3.61, 3.08, 4.0, 3.0,
    4.0, 3.0, 22.0, 15.0, 3.0, 20.0, 3.0, 20.39, 3.08, 20.71, 3.29, 20.92, 3.61, 21.0, 4.0, 21.0, 9.0, 20.92, 9.39, 20.71,
    9.71, 20.39, 9.92, 20.0, 10.0, 15.0, 10.0, 14.61, 9.92, 14.29, 9.71, 14.08, 9.39, 14.0, 9.0, 14.0, 4.0, 14.08, 3.61, 14.29,
    3.29, 14.61, 3.08, 15.0, 3.0, 15.0, 3.0, 22.0, 15.0, 14.0, 20.0, 14.0, 20.39, 14.08, 20.71, 14.29, 20.92, 14.61, 21.0, 15.0,
    21.0, 20.0, 20.92, 20.39, 20.71, 20.71, 20.39, 20.92, 20.0, 21.0, 15.0, 21.0, 14.61, 20.92, 14.29, 20.71, 14.08, 20.39, 14.0, 20.0,
    14.0, 15.0, 14.08, 14.61, 14.29, 14.29, 14.61, 14.08, 15.0, 14.0, 15.0, 14.0, 22.0, 4.0, 14.0, 9.0, 14.0, 9.39, 14.08, 9.71,
    14.29, 9.92, 14.61, 10.0, 15.0, 10.0, 20.0, 9.92, 20.39, 9.71, 20.71, 9.39, 20.92, 9.0, 21.0, 4.0, 21.0, 3.61, 20.92, 3.29,
    20.71, 3.08, 20.39, 3.0, 20.0, 3.0, 15.0, 3.08, 14.61, 3.29, 14.29, 3.61, 14.08, 4.0, 14.0, 4.0, 14.0, 3.0, 34.0, 4.0,
    3.0, 20.0, 3.0, 20.46, 3.05, 20.88, 3.2, 21.25, 3.44, 21.56, 3.75, 21.8, 4.12, 21.95, 4.54, 22.0, 5.0, 22.0, 15.0, 21.95,
    15.46, 21.8, 15.88, 21.56, 16.25, 21.25, 16.56, 20.88, 16.8, 20.46, 16.95, 20.0, 17.0, 4.0, 17.0, 3.54, 16.95, 3.12, 16.8, 2.75,
    16.56, 2.44, 16.25, 2.2, 15.88, 2.05, 15.46, 2.0, 15.0, 2.0, 5.0, 2.05, 4.54, 2.2, 4.12, 2.44, 3.75, 2.75, 3.44, 3.12,
    3.2, 3.54, 3.05, 4.0, 3.0, 4.0, 3.0, 2.0, 8.0, 21.0, 16.0, 21.0, 2.0, 12.0, 17.0, 12.0, 21.0, 9.0, 58.0, 16.0,
    12.0, 15.97, 12.47, 15.89, 12.92, 15.77, 13.35, 15.59, 13.76, 15.38, 14.15, 15.12, 14.5, 14.83, 14.83, 14.5, 15.12, 14.15, 15.38, 13.76,
    15.59, 13.35, 15.77, 12.92, 15.89, 12.47, 15.97, 12.0, 16.0, 11.53, 15.97, 11.08, 15.89, 10.65, 15.77, 10.24, 15.59, 9.85, 15.38, 9.5,
    15.12, 9.17, 14.83, 8.88, 14.5, 8.62, 14.15, 8.41, 13.76, 8.23, 13.35, 8.11, 12.92, 8.03, 12.47, 8.0, 12.0, 8.03, 11.53, 8.11,
    11.08, 8.23, 10.65, 8.41, 10.24, 8.62, 9.85, 8.88, 9.5, 9.17, 9.17, 9.5, 8.88, 9.85, 8.62, 10.24, 8.41, 10.65, 8.23, 11.08,
    8.11, 11.53, 8.03, 12.0, 8.0, 12.47, 8.03, 12.92, 8.11, 13.35, 8.23, 13.76, 8.41, 14.15, 8.62, 14.5, 8.88, 14.83, 9.17, 15.12,
    9.5, 15.38, 9.85, 15.59, 10.24, 15.77, 10.65, 15.89, 11.08, 15.97, 11.53, 16.0, 12.0, 16.0, 12.0, 2.0, 12.0, 2.0, 12.0, 4.0,
    2.0, 12.0, 20.0, 12.0, 22.0, 2.0, 4.93, 4.93, 6.34, 6.34, 2.0, 17.66, 17.66, 19.07, 19.07, 2.0, 2.0, 12.0, 4.0, 12.0,
    2.0, 20.0, 12.0, 22.0, 12.0, 2.0, 6.34, 17.66, 4.93, 19.07, 2.0, 19.07, 4.93, 17.66, 6.34, 1.0, 115.0, 20.98, 12.48, 20.93,
    13.08, 20.84, 13.67, 20.71, 14.24, 20.55, 14.8, 20.36, 15.34, 20.13, 15.87, 19.86, 16.38, 19.57, 16.86, 19.25, 17.33, 18.9, 17.77, 18.53,
    18.19, 18.13, 18.59, 17.7, 18.96, 17.26, 19.3, 16.79, 19.62, 16.3, 19.91, 15.8, 20.16, 15.27, 20.39, 14.73, 20.58, 14.18, 20.74, 13.61,
    20.86, 13.03, 20.94, 12.44, 20.99, 11.84, 21.0, 11.24, 20.97, 10.65, 20.9, 10.07, 20.79, 9.51, 20.65, 8.96, 20.47, 8.42, 20.26, 7.91,
    20.02, 7.41, 19.75, 6.93, 19.44, 6.48, 19.11, 6.04, 18.75, 5.63, 18.37, 5.25, 17.96, 4.89, 17.52, 4.56, 17.07, 4.25, 16.59, 3.98,
    16.09, 3.74, 15.58, 3.53, 15.04, 3.35, 14.49, 3.21, 13.93, 3.1, 13.35, 3.03, 12.76, 3.0, 12.16, 3.01, 11.56, 3.06, 10.97, 3.14,
    10.39, 3.26, 9.82, 3.42, 9.27, 3.61, 8.73, 3.84, 8.2, 4.09, 7.7, 4.38, 7.21, 4.7, 6.74, 5.04, 6.3, 5.41, 5.87, 5.81,
    5.47, 6.23, 5.1, 6.67, 4.75, 7.14, 4.43, 7.62, 4.14, 8.13, 3.87, 8.65, 3.64, 9.2, 3.45, 9.75, 3.29, 10.33, 3.16, 10.91,
    3.07, 11.51, 3.02, 11.84, 3.14, 12.0, 3.45, 11.91, 3.82, 11.68, 4.22, 11.49, 4.63, 11.33, 5.05, 11.2, 5.48, 11.1, 5.92, 11.04,
    6.36, 11.01, 6.8, 11.01, 7.24, 11.04, 7.68, 11.11, 8.11, 11.2, 8.54, 11.33, 8.96, 11.49, 9.38, 11.69, 9.78, 11.91, 10.17, 12.16,
    10.54, 12.44, 10.9, 12.76, 11.24, 13.1, 11.55, 13.45, 11.84, 13.83, 12.09, 14.22, 12.31, 14.62, 12.5, 15.03, 12.67, 15.46, 12.79, 15.89,
    12.89, 16.32, 12.96, 16.76, 12.99, 17.2, 12.99, 17.64, 12.96, 18.08, 12.9, 18.52, 12.8, 18.95, 12.67, 19.37, 12.51, 19.78, 12.32, 20.18,
    12.09, 20.55, 12.0, 20.86, 12.15, 20.98, 12.48, 1.0, 3.0, 20.0, 6.0, 9.0, 17.0, 4.0, 12.0, 2.0, 2.0, 18.0, 6.0, 6.0,
    18.0, 2.0, 6.0, 6.0, 18.0, 18.0, 2.0, 2.0, 5.0, 12.0, 19.0, 12.0, 2.0, 12.0, 5.0, 12.0, 19.0, 1.0, 2.0, 5.0,
    12.0, 19.0, 12.0, 1.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 9.0, 1.0, 3.0, 18.0, 15.0, 12.0, 9.0, 6.0, 15.0, 1.0,
    3.0, 15.0, 18.0, 9.0, 12.0, 15.0, 6.0, 1.0, 3.0, 9.0, 18.0, 15.0, 12.0, 9.0, 6.0, 3.0, 98.0, 22.0, 12.0, 21.98,
    12.68, 21.91, 13.36, 21.8, 14.02, 21.64, 14.66, 21.45, 15.28, 21.21, 15.89, 20.94, 16.48, 20.63, 17.05, 20.29, 17.59, 19.92, 18.11, 19.51,
    18.6, 19.07, 19.07, 18.6, 19.51, 18.11, 19.92, 17.59, 20.29, 17.05, 20.63, 16.48, 20.94, 15.89, 21.21, 15.28, 21.45, 14.66, 21.64, 14.02,
    21.8, 13.36, 21.91, 12.68, 21.98, 12.0, 22.0, 11.32, 21.98, 10.64, 21.91, 9.98, 21.8, 9.34, 21.64, 8.72, 21.45, 8.11, 21.21, 7.52,
    20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93, 19.07, 4.49, 18.6, 4.08, 18.11, 3.71, 17.59, 3.37, 17.05, 3.06,
    16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09, 13.36, 2.02, 12.68, 2.0, 12.0, 2.02, 11.32, 2.09, 10.64, 2.2,
    9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37, 6.95, 3.71, 6.41, 4.08, 5.89, 4.49, 5.4, 4.93, 4.93, 5.4,
    4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11, 2.79, 8.72, 2.55, 9.34, 2.36, 9.98, 2.2, 10.64, 2.09, 11.32,
    2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.09, 14.02, 2.2, 14.66, 2.36, 15.28, 2.55, 15.89, 2.79, 16.48, 3.06, 17.05, 3.37, 17.59,
    3.71, 18.11, 4.08, 18.6, 4.49, 19.07, 4.93, 19.51, 5.4, 19.92, 5.89, 20.29, 6.41, 20.63, 6.95, 20.94, 7.52, 21.21, 8.11, 21.45,
    8.72, 21.64, 9.34, 21.8, 9.98, 21.91, 10.64, 21.98, 11.32, 22.0, 12.0, 22.0, 12.0, 2.0, 12.0, 16.0, 12.0, 12.0, 2.0, 12.0,
    8.0, 12.01, 8.0, 3.0, 98.0, 22.0, 12.0, 21.98, 12.68, 21.91, 13.36, 21.8, 14.02, 21.64, 14.66, 21.45, 15.28, 21.21, 15.89, 20.94,
    16.48, 20.63, 17.05, 20.29, 17.59, 19.92, 18.11, 19.51, 18.6, 19.07, 19.07, 18.6, 19.51, 18.11, 19.92, 17.59, 20.29, 17.05, 20.63, 16.48,
    20.94, 15.89, 21.21, 15.28, 21.45, 14.66, 21.64, 14.02, 21.8, 13.36, 21.91, 12.68, 21.98, 12.0, 22.0, 11.32, 21.98, 10.64, 21.91, 9.98,
    21.8, 9.34, 21.64, 8.72, 21.45, 8.11, 21.21, 7.52, 20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93, 19.07, 4.49,
    18.6, 4.08, 18.11, 3.71, 17.59, 3.37, 17.05, 3.06, 16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09, 13.36, 2.02,
    12.68, 2.0, 12.0, 2.02, 11.32, 2.09, 10.64, 2.2, 9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37, 6.95, 3.71,
    6.41, 4.08, 5.89, 4.49, 5.4, 4.93, 4.93, 5.4, 4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11, 2.79, 8.72,
    2.55, 9.34, 2.36, 9.98, 2.2, 10.64, 2.09, 11.32, 2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.09, 14.02, 2.2, 14.66, 2.36, 15.28,
    2.55, 15.89, 2.79, 16.48, 3.06, 17.05, 3.37, 17.59, 3.71, 18.11, 4.08, 18.6, 4.49, 19.07, 4.93, 19.51, 5.4, 19.92, 5.89, 20.29,
    6.41, 20.63, 6.95, 20.94, 7.52, 21.21, 8.11, 21.45, 8.72, 21.64, 9.34, 21.8, 9.98, 21.91, 10.64, 21.98, 11.32, 22.0, 12.0, 22.0,
    12.0, 2.0, 12.0, 8.0, 12.0, 12.0, 2.0, 12.0, 16.0, 12.01, 16.0, 3.0, 34.0, 21.73, 18.0, 13.73, 4.0, 13.48, 3.65, 13.17,
    3.37, 12.81, 3.16, 12.41, 3.03, 11.99, 2.98, 11.57, 3.03, 11.17, 3.16, 10.81, 3.37, 10.5, 3.65, 10.25, 4.0, 2.25, 18.0, 2.08,
    18.39, 1.99, 18.8, 1.99, 19.21, 2.08, 19.62, 2.25, 20.01, 2.51, 20.35, 2.82, 20.63, 3.18, 20.83, 3.58, 20.96, 4.0, 21.0, 20.0,
    21.0, 20.42, 20.96, 20.82, 20.83, 21.17, 20.62, 21.48, 20.34, 21.73, 20.0, 21.9, 19.61, 21.99, 19.21, 21.99, 18.79, 21.9, 18.39, 21.73,
    18.0, 2.0, 12.0, 9.0, 12.0, 13.0, 2.0, 12.0, 17.0, 12.01, 17.0, 1.0, 66.0, 11.52, 2.3, 11.64, 2.14, 11.81, 2.04, 12.0,
    2.0, 12.19, 2.04, 12.36, 2.14, 12.48, 2.3, 14.79, 6.97, 15.0, 7.32, 15.28, 7.62, 15.61, 7.86, 15.98, 8.03, 16.38, 8.13, 21.55,
    8.89, 21.73, 8.95, 21.88, 9.08, 21.97, 9.25, 22.0, 9.44, 21.95, 9.63, 21.84, 9.79, 18.11, 13.43, 17.84, 13.75, 17.64, 14.1, 17.51,
    14.49, 17.46, 14.9, 17.49, 15.31, 18.38, 20.45, 18.37, 20.65, 18.3, 20.83, 18.16, 20.97, 17.99, 21.06, 17.79, 21.07, 17.61, 21.01, 12.98,
    18.58, 12.6, 18.43, 12.2, 18.35, 11.79, 18.35, 11.39, 18.43, 11.01, 18.58, 6.39, 21.01, 6.21, 21.07, 6.01, 21.05, 5.84, 20.97, 5.7,
    20.83, 5.63, 20.65, 5.63, 20.45, 6.51, 15.31, 6.54, 14.9, 6.49, 14.49, 6.36, 14.11, 6.16, 13.75, 5.89, 13.43, 2.16, 9.8, 2.05,
    9.63, 2.0, 9.44, 2.02, 9.25, 2.12, 9.08, 2.27, 8.95, 2.45, 8.89, 7.62, 8.13, 8.02, 8.04, 8.39, 7.86, 8.72, 7.62, 9.0,
    7.33, 9.21, 6.97, 11.52, 2.3, 1.0, 105.0, 2.0, 9.5, 2.02, 9.05, 2.07, 8.6, 2.16, 8.17, 2.29, 7.75, 2.44, 7.34, 2.63,
    6.94, 2.85, 6.57, 3.1, 6.21, 3.37, 5.87, 3.67, 5.55, 4.0, 5.26, 4.35, 4.99, 4.72, 4.75, 5.12, 4.54, 5.53, 4.36, 5.96,
    4.22, 6.4, 4.11, 6.83, 4.04, 7.27, 4.0, 7.71, 4.0, 8.15, 4.04, 8.58, 4.11, 9.0, 4.21, 9.41, 4.34, 9.82, 4.51, 10.21,
    4.71, 10.58, 4.94, 10.94, 5.21, 11.27, 5.5, 11.59, 5.82, 11.71, 5.92, 11.85, 5.98, 12.0, 6.0, 12.15, 5.98, 12.29, 5.92, 12.41,
    5.82, 12.72, 5.5, 13.06, 5.2, 13.42, 4.94, 13.79, 4.7, 14.18, 4.5, 14.59, 4.33, 15.0, 4.2, 15.43, 4.09, 15.86, 4.02, 16.29,
    3.99, 16.73, 3.99, 17.17, 4.02, 17.61, 4.1, 18.05, 4.2, 18.48, 4.35, 18.89, 4.53, 19.29, 4.74, 19.66, 4.98, 20.01, 5.25, 20.34,
    5.54, 20.64, 5.86, 20.91, 6.2, 21.16, 6.56, 21.38, 6.93, 21.56, 7.33, 21.72, 7.74, 21.84, 8.17, 21.93, 8.6, 21.98, 9.05, 22.0,
    9.5, 21.98, 9.98, 21.91, 10.45, 21.81, 10.9, 21.67, 11.33, 21.49, 11.75, 21.29, 12.15, 21.06, 12.55, 20.81, 12.93, 20.54, 13.3, 20.25,
    13.65, 19.95, 14.0, 19.64, 14.34, 19.32, 14.68, 19.0, 15.0, 13.51, 20.31, 13.2, 20.6, 12.83, 20.82, 12.43, 20.95, 12.01, 21.0, 11.59,
    20.96, 11.19, 20.83, 10.82, 20.62, 10.51, 20.33, 5.0, 15.0, 4.68, 14.68, 4.36, 14.34, 4.05, 14.0, 3.75, 13.66, 3.46, 13.3, 3.19,
    12.93, 2.94, 12.55, 2.71, 12.16, 2.51, 11.75, 2.33, 11.33, 2.19, 10.9, 2.09, 10.45, 2.02, 9.98, 2.0, 9.5, 2.0, 34.0, 5.0,
    11.0, 19.0, 11.0, 19.46, 11.05, 19.88, 11.2, 20.25, 11.44, 20.56, 11.75, 20.8, 12.12, 20.95, 12.54, 21.0, 13.0, 21.0, 20.0, 20.95,
    20.46, 20.8, 20.88, 20.56, 21.25, 20.25, 21.56, 19.88, 21.8, 19.46, 21.95, 19.0, 22.0, 5.0, 22.0, 4.54, 21.95, 4.12, 21.8, 3.75,
    21.56, 3.44, 21.25, 3.2, 20.88, 3.05, 20.46, 3.0, 20.0, 3.0, 13.0, 3.05, 12.54, 3.2, 12.12, 3.44, 11.75, 3.75, 11.44, 4.12,
    11.2, 4.54, 11.05, 5.0, 11.0, 5.0, 11.0, 39.0, 7.0, 11.0, 7.0, 7.0, 7.02, 6.54, 7.08, 6.1, 7.18, 5.67, 7.31, 5.26,
    7.48, 4.86, 7.68, 4.48, 7.91, 4.12, 8.18, 3.78, 8.46, 3.46, 8.78, 3.18, 9.12, 2.91, 9.48, 2.68, 9.86, 2.48, 10.26, 2.31,
    10.67, 2.18, 11.1, 2.08, 11.54, 2.02, 12.0, 2.0, 12.46, 2.02, 12.9, 2.08, 13.33, 2.18, 13.74, 2.31, 14.14, 2.48, 14.52, 2.68,
    14.88, 2.91, 15.22, 3.18, 15.54, 3.46, 15.82, 3.78, 16.09, 4.12, 16.32, 4.48, 16.52, 4.86, 16.69, 5.26, 16.82, 5.67, 16.92, 6.1,
    16.98, 6.54, 17.0, 7.0, 17.0, 11.0, 2.0, 34.0, 5.0, 11.0, 19.0, 11.0, 19.46, 11.05, 19.88, 11.2, 20.25, 11.44, 20.56, 11.75,
    20.8, 12.12, 20.95, 12.54, 21.0, 13.0, 21.0, 20.0, 20.95, 20.46, 20.8, 20.88, 20.56, 21.25, 20.25, 21.56, 19.88, 21.8, 19.46, 21.95,
    19.0, 22.0, 5.0, 22.0, 4.54, 21.95, 4.12, 21.8, 3.75, 21.56, 3.44, 21.25, 3.2, 20.88, 3.05, 20.46, 3.0, 20.0, 3.0, 13.0,
    3.05, 12.54, 3.2, 12.12, 3.44, 11.75, 3.75, 11.44, 4.12, 11.2, 4.54, 11.05, 5.0, 11.0, 5.0, 11.0, 36.0, 7.0, 11.0, 7.0,
    7.0, 7.02, 6.55, 7.08, 6.11, 7.17, 5.69, 7.3, 5.27, 7.47, 4.88, 7.67, 4.5, 7.89, 4.14, 8.15, 3.8, 8.43, 3.49, 8.74,
    3.2, 9.08, 2.94, 9.43, 2.7, 9.81, 2.5, 10.21, 2.32, 10.62, 2.19, 11.05, 2.08, 11.5, 2.02, 11.94, 1.99, 12.39, 2.01, 12.82,
    2.06, 13.24, 2.15, 13.66, 2.28, 14.05, 2.43, 14.43, 2.63, 14.79, 2.85, 15.13, 3.1, 15.45, 3.38, 15.75, 3.68, 16.02, 4.02, 16.26,
    4.37, 16.47, 4.75, 16.65, 5.15, 16.79, 5.56, 16.9, 6.0, 1.0, 45.0, 20.0, 20.0, 20.46, 19.95, 20.88, 19.8, 21.25, 19.56, 21.56,
    19.25, 21.8, 18.88, 21.95, 18.46, 22.0, 18.0, 22.0, 8.0, 21.95, 7.54, 21.8, 7.12, 21.56, 6.75, 21.25, 6.44, 20.88, 6.2, 20.46,
    6.05, 20.0, 6.0, 12.1, 6.0, 11.7, 5.96, 11.32, 5.85, 10.97, 5.66, 10.66, 5.41, 10.41, 5.1, 9.6, 3.9, 9.35, 3.59, 9.05,
    3.34, 8.7, 3.16, 8.33, 3.04, 7.93, 3.0, 4.0, 3.0, 3.54, 3.05, 3.12, 3.2, 2.75, 3.44, 2.44, 3.75, 2.2, 4.12, 2.05,
    4.54, 2.0, 5.0, 2.0, 18.0, 2.05, 18.46, 2.2, 18.88, 2.44, 19.25, 2.75, 19.56, 3.12, 19.8, 3.54, 19.95, 4.0, 20.0, 20.0,
    20.0, 2.0, 35.0, 6.0, 22.0, 5.54, 21.95, 5.12, 21.8, 4.75, 21.56, 4.44, 21.25, 4.2, 20.88, 4.05, 20.46, 4.0, 20.0, 4.0,
    4.0, 4.05, 3.54, 4.2, 3.12, 4.44, 2.75, 4.75, 2.44, 5.12, 2.2, 5.54, 2.05, 6.0, 2.0, 14.0, 2.0, 14.47, 2.05, 14.92,
    2.18, 15.34, 2.41, 15.7, 2.71, 19.29, 6.29, 19.59, 6.66, 19.82, 7.08, 19.95, 7.53, 20.0, 8.0, 20.0, 20.0, 19.95, 20.46, 19.8,
    20.88, 19.56, 21.25, 19.25, 21.56, 18.88, 21.8, 18.46, 21.95, 18.0, 22.0, 6.0, 22.0, 7.0, 14.0, 2.0, 14.0, 7.0, 14.08, 7.39,
    14.29, 7.71, 14.61, 7.92, 15.0, 8.0, 20.0, 8.0, 3.0, 35.0, 15.2, 3.0, 15.59, 3.04, 15.96, 3.16, 16.3, 3.35, 16.6, 3.6,
    20.4, 7.4, 20.65, 7.7, 20.84, 8.04, 20.96, 8.41, 21.0, 8.8, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56,
    19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46,
    3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54, 3.05, 5.0, 3.0, 15.2, 3.0,
    12.0, 17.0, 21.0, 17.0, 14.0, 16.92, 13.61, 16.71, 13.29, 16.39, 13.08, 16.0, 13.0, 8.0, 13.0, 7.61, 13.08, 7.29, 13.29, 7.08,
    13.61, 7.0, 14.0, 7.0, 21.0, 7.0, 7.0, 3.0, 7.0, 7.0, 7.08, 7.39, 7.29, 7.71, 7.61, 7.92, 8.0, 8.0, 15.0, 8.0,
    5.0, 2.0, 10.0, 11.0, 10.0, 17.0, 2.0, 14.0, 11.0, 14.0, 17.0, 18.0, 19.0, 6.0, 19.0, 20.0, 18.95, 20.46, 18.8, 20.88,
    18.56, 21.25, 18.25, 21.56, 17.88, 21.8, 17.46, 21.95, 17.0, 22.0, 7.0, 22.0, 6.54, 21.95, 6.12, 21.8, 5.75, 21.56, 5.44, 21.25,
    5.2, 20.88, 5.05, 20.46, 5.0, 20.0, 5.0, 6.0, 2.0, 3.0, 6.0, 21.0, 6.0, 18.0, 8.0, 6.0, 8.0, 4.0, 8.05, 3.54,
    8.2, 3.12, 8.44, 2.75, 8.75, 2.44, 9.12, 2.2, 9.54, 2.05, 10.0, 2.0, 14.0, 2.0, 14.46, 2.05, 14.88, 2.2, 15.25, 2.44,
    15.56, 2.75, 15.8, 3.12, 15.95, 3.54, 16.0, 4.0, 16.0, 6.0, 3.0, 2.0, 12.0, 15.0, 12.0, 3.0, 18.0, 21.0, 15.0, 21.0,
    19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12,
    20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 15.0, 3.0, 7.0, 10.0, 12.0, 15.0, 17.0, 10.0,
    3.0, 2.0, 12.0, 3.0, 12.0, 15.0, 3.0, 17.0, 8.0, 12.0, 3.0, 7.0, 8.0, 18.0, 21.0, 15.0, 21.0, 19.0, 20.95, 19.46,
    20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56,
    3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 15.0, 4.0, 42.0, 3.0, 12.0, 3.02, 11.38, 3.08, 10.78, 3.18, 10.19,
    3.32, 9.61, 3.5, 9.04, 3.71, 8.5, 3.95, 7.97, 4.23, 7.46, 4.54, 6.97, 4.88, 6.5, 5.24, 6.06, 5.64, 5.64, 6.06, 5.24,
    6.5, 4.88, 6.97, 4.54, 7.46, 4.23, 7.97, 3.95, 8.5, 3.71, 9.04, 3.5, 9.61, 3.32, 10.19, 3.18, 10.78, 3.08, 11.38, 3.02,
    12.0, 3.0, 12.47, 3.01, 12.94, 3.05, 13.4, 3.11, 13.86, 3.19, 14.31, 3.29, 14.76, 3.41, 15.2, 3.55, 15.63, 3.72, 16.06, 3.9,
    16.47, 4.11, 16.88, 4.33, 17.28, 4.57, 17.66, 4.84, 18.03, 5.12, 18.39, 5.42, 18.74, 5.74, 21.0, 8.0, 3.0, 21.0, 3.0, 21.0,
    8.0, 16.0, 8.0, 42.0, 21.0, 12.0, 20.98, 12.62, 20.92, 13.22, 20.82, 13.81, 20.68, 14.39, 20.5, 14.96, 20.29, 15.5, 20.05, 16.03,
    19.77, 16.54, 19.46, 17.03, 19.12, 17.5, 18.76, 17.94, 18.36, 18.36, 17.94, 18.76, 17.5, 19.12, 17.03, 19.46, 16.54, 19.77, 16.03, 20.05,
    15.5, 20.29, 14.96, 20.5, 14.39, 20.68, 13.81, 20.82, 13.22, 20.92, 12.62, 20.98, 12.0, 21.0, 11.53, 20.99, 11.06, 20.95, 10.6, 20.89,
    10.14, 20.81, 9.69, 20.71, 9.24, 20.59, 8.8, 20.45, 8.37, 20.28, 7.94, 20.1, 7.53, 19.89, 7.12, 19.67, 6.72, 19.43, 6.34, 19.16,
    5.97, 18.88, 5.61, 18.58, 5.26, 18.26, 3.0, 16.0, 3.0, 8.0, 16.0, 3.0, 16.0, 3.0, 21.0, 1.0, 34.0, 5.0, 5.0, 5.04,
    4.58, 5.17, 4.18, 5.38, 3.82, 5.66, 3.51, 6.0, 3.27, 6.39, 3.1, 6.8, 3.01, 7.21, 3.01, 7.62, 3.1, 8.01, 3.27, 20.0,
    10.27, 20.34, 10.52, 20.62, 10.83, 20.83, 11.19, 20.96, 11.58, 21.0, 12.0, 20.96, 12.42, 20.83, 12.81, 20.62, 13.17, 20.35, 13.48, 20.01,
    13.73, 8.01, 20.73, 7.62, 20.9, 7.21, 20.99, 6.8, 20.99, 6.39, 20.9, 6.0, 20.73, 5.66, 20.49, 5.38, 20.18, 5.17, 19.82, 5.04,
    19.42, 5.0, 19.0, 5.0, 5.0, 2.0, 22.0, 15.0, 3.0, 18.0, 3.0, 18.39, 3.08, 18.71, 3.29, 18.92, 3.61, 19.0, 4.0, 19.0,
    20.0, 18.92, 20.39, 18.71, 20.71, 18.39, 20.92, 18.0, 21.0, 15.0, 21.0, 14.61, 20.92, 14.29, 20.71, 14.08, 20.39, 14.0, 20.0, 14.0,
    4.0, 14.08, 3.61, 14.29, 3.29, 14.61, 3.08, 15.0, 3.0, 15.0, 3.0, 22.0, 6.0, 3.0, 9.0, 3.0, 9.39, 3.08, 9.71, 3.29,
    9.92, 3.61, 10.0, 4.0, 10.0, 20.0, 9.92, 20.39, 9.71, 20.71, 9.39, 20.92, 9.0, 21.0, 6.0, 21.0, 5.61, 20.92, 5.29, 20.71,
    5.08, 20.39, 5.0, 20.0, 5.0, 4.0, 5.08, 3.61, 5.29, 3.29, 5.61, 3.08, 6.0, 3.0, 6.0, 3.0, 3.0, 33.0, 11.0, 4.7,
    10.95, 4.43, 10.8, 4.21, 10.57, 4.05, 10.29, 4.0, 10.03, 4.05, 9.8, 4.2, 6.41, 7.59, 6.12, 7.81, 5.78, 7.95, 5.41, 8.0,
    3.0, 8.0, 2.61, 8.08, 2.29, 8.29, 2.08, 8.61, 2.0, 9.0, 2.0, 15.0, 2.08, 15.39, 2.29, 15.71, 2.61, 15.92, 3.0, 16.0,
    5.41, 16.0, 5.78, 16.05, 6.12, 16.19, 6.41, 16.41, 9.8, 19.8, 10.03, 19.95, 10.29, 20.0, 10.57, 19.95, 10.8, 19.79, 10.95, 19.57,
    11.0, 19.3, 11.0, 4.7, 15.0, 16.0, 9.0, 16.27, 9.39, 16.49, 9.8, 16.67, 10.22, 16.82, 10.66, 16.92, 11.1, 16.98, 11.55, 17.0,
    12.0, 16.98, 12.45, 16.92, 12.9, 16.82, 13.34, 16.67, 13.78, 16.49, 14.2, 16.27, 14.61, 16.0, 15.0, 31.0, 19.36, 18.36, 19.69, 18.02,
    20.0, 17.66, 20.29, 17.28, 20.55, 16.89, 20.8, 16.49, 21.02, 16.08, 21.22, 15.66, 21.4, 15.23, 21.56, 14.78, 21.69, 14.34, 21.8, 13.88,
    21.89, 13.42, 21.95, 12.95, 21.99, 12.48, 22.0, 12.0, 21.99, 11.52, 21.95, 11.05, 21.89, 10.58, 21.8, 10.12, 21.69, 9.66, 21.56, 9.22,
    21.4, 8.77, 21.22, 8.34, 21.02, 7.92, 20.8, 7.51, 20.55, 7.11, 20.29, 6.72, 20.0, 6.34, 19.69, 5.98, 19.36, 5.64, 4.0, 2.0,
    12.0, 20.0, 12.01, 20.0, 25.0, 2.0, 8.82, 2.73, 8.21, 3.48, 7.65, 4.26, 7.15, 5.06, 6.7, 5.89, 6.3, 6.73, 5.96, 7.58,
    5.66, 8.45, 5.42, 9.33, 5.24, 10.22, 5.11, 11.11, 5.03, 12.0, 5.0, 12.89, 5.03, 13.78, 5.11, 14.67, 5.24, 15.55, 5.42, 16.42,
    5.66, 17.27, 5.96, 18.11, 6.3, 18.94, 6.7, 19.74, 7.15, 20.52, 7.65, 21.27, 8.21, 22.0, 8.82, 25.0, 5.0, 12.86, 5.5, 12.4,
    6.02, 11.99, 6.56, 11.61, 7.12, 11.27, 7.69, 10.97, 8.28, 10.71, 8.88, 10.5, 9.49, 10.32, 10.11, 10.18, 10.74, 10.08, 11.37, 10.02,
    12.0, 10.0, 12.63, 10.02, 13.26, 10.08, 13.89, 10.18, 14.51, 10.32, 15.12, 10.5, 15.72, 10.71, 16.31, 10.97, 16.88, 11.27, 17.44, 11.61,
    17.98, 11.99, 18.5, 12.4, 19.0, 12.86, 19.0, 8.5, 16.43, 8.83, 16.13, 9.19, 15.86, 9.56, 15.64, 9.94, 15.44, 10.34, 15.28, 10.75,
    15.16, 11.16, 15.07, 11.58, 15.02, 12.0, 15.0, 12.42, 15.02, 12.84, 15.07, 13.25, 15.16, 13.66, 15.28, 14.06, 15.44, 14.44, 15.64, 14.81,
    15.86, 15.17, 16.13, 15.5, 16.43, 3.0, 98.0, 22.0, 12.0, 21.98, 12.68, 21.91, 13.36, 21.8, 14.02, 21.64, 14.66, 21.45, 15.28, 21.21,
    15.89, 20.94, 16.48, 20.63, 17.05, 20.29, 17.59, 19.92, 18.11, 19.51, 18.6, 19.07, 19.07, 18.6, 19.51, 18.11, 19.92, 17.59, 20.29, 17.05,
    20.63, 16.48, 20.94, 15.89, 21.21, 15.28, 21.45, 14.66, 21.64, 14.02, 21.8, 13.36, 21.91, 12.68, 21.98, 12.0, 22.0, 11.32, 21.98, 10.64,
    21.91, 9.98, 21.8, 9.34, 21.64, 8.72, 21.45, 8.11, 21.21, 7.52, 20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93,
    19.07, 4.49, 18.6, 4.08, 18.11, 3.71, 17.59, 3.37, 17.05, 3.06, 16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09,
    13.36, 2.02, 12.68, 2.0, 12.0, 2.02, 11.32, 2.09, 10.64, 2.2, 9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37,
    6.95, 3.71, 6.41, 4.08, 5.89, 4.49, 5.4, 4.93, 4.93, 5.4, 4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11,
    2.79, 8.72, 2.55, 9.34, 2.36, 9.98, 2.2, 10.64, 2.09, 11.32, 2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.09, 14.02, 2.2, 14.66,
    2.36, 15.28, 2.55, 15.89, 2.79, 16.48, 3.06, 17.05, 3.37, 17.59, 3.71, 18.11, 4.08, 18.6, 4.49, 19.07, 4.93, 19.51, 5.4, 19.92,
    5.89, 20.29, 6.41, 20.63, 6.95, 20.94, 7.52, 21.21, 8.11, 21.45, 8.72, 21.64, 9.34, 21.8, 9.98, 21.91, 10.64, 21.98, 11.32, 22.0,
    12.0, 22.0, 12.0, 49.0, 12.0, 2.0, 11.36, 2.72, 10.78, 3.46, 10.25, 4.24, 9.78, 5.04, 9.36, 5.86, 9.0, 6.7, 8.7, 7.56,
    8.45, 8.43, 8.25, 9.31, 8.11, 10.2, 8.03, 11.1, 8.0, 12.0, 8.03, 12.9, 8.11, 13.8, 8.25, 14.69, 8.45, 15.57, 8.7, 16.44,
    9.0, 17.3, 9.36, 18.14, 9.78, 18.96, 10.25, 19.76, 10.78, 20.54, 11.36, 21.28, 12.0, 22.0, 12.64, 21.28, 13.22, 20.54, 13.75, 19.76,
    14.22, 18.96, 14.64, 18.14, 15.0, 17.3, 15.3, 16.44, 15.55, 15.57, 15.75, 14.69, 15.89, 13.8, 15.97, 12.9, 16.0, 12.0, 15.97, 11.1,
    15.89, 10.2, 15.75, 9.31, 15.55, 8.43, 15.3, 7.56, 15.0, 6.7, 14.64, 5.86, 14.22, 5.04, 13.75, 4.24, 13.22, 3.46, 12.64, 2.72,
    12.0, 2.0, 2.0, 2.0, 12.0, 22.0, 12.0, 2.0, 98.0, 22.0, 12.0, 21.98, 12.68, 21.91, 13.36, 21.8, 14.02, 21.64, 14.66, 21.45,
    15.28, 21.21, 15.89, 20.94, 16.48, 20.63, 17.05, 20.29, 17.59, 19.92, 18.11, 19.51, 18.6, 19.07, 19.07, 18.6, 19.51, 18.11, 19.92, 17.59,
    20.29, 17.05, 20.63, 16.48, 20.94, 15.89, 21.21, 15.28, 21.45, 14.66, 21.64, 14.02, 21.8, 13.36, 21.91, 12.68, 21.98, 12.0, 22.0, 11.32,
    21.98, 10.64, 21.91, 9.98, 21.8, 9.34, 21.64, 8.72, 21.45, 8.11, 21.21, 7.52, 20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4,
    19.51, 4.93, 19.07, 4.49, 18.6, 4.08, 18.11, 3.71, 17.59, 3.37, 17.05, 3.06, 16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2,
    14.02, 2.09, 13.36, 2.02, 12.68, 2.0, 12.0, 2.02, 11.32, 2.09, 10.64, 2.2, 9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06,
    7.52, 3.37, 6.95, 3.71, 6.41, 4.08, 5.89, 4.49, 5.4, 4.93, 4.93, 5.4, 4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52,
    3.06, 8.11, 2.79, 8.72, 2.55, 9.34, 2.36, 9.98, 2.2, 10.64, 2.09, 11.32, 2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.09, 14.02,
    2.2, 14.66, 2.36, 15.28, 2.55, 15.89, 2.79, 16.48, 3.06, 17.05, 3.37, 17.59, 3.71, 18.11, 4.08, 18.6, 4.49, 19.07, 4.93, 19.51,
    5.4, 19.92, 5.89, 20.29, 6.41, 20.63, 6.95, 20.94, 7.52, 21.21, 8.11, 21.45, 8.72, 21.64, 9.34, 21.8, 9.98, 21.91, 10.64, 21.98,
    11.32, 22.0, 12.0, 22.0, 12.0, 3.0, 12.0, 6.0, 12.0, 12.0, 16.0, 14.0, 4.0, 2.0, 8.0, 2.0, 8.0, 5.0, 2.0, 16.0,
    2.0, 16.0, 5.0, 34.0, 5.0, 3.0, 19.0, 3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54,
    21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0,
    4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12,
    3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54, 3.05, 5.0, 3.0, 5.0, 3.0, 2.0, 3.0, 9.0, 21.0, 9.0, 3.0, 2.0, 12.0,
    4.0, 12.0, 20.0, 12.0, 4.0, 7.0, 4.0, 5.0, 4.08, 4.61, 4.29, 4.29, 4.61, 4.08, 5.0, 4.0, 19.0, 4.0, 19.39, 4.08,
    19.71, 4.29, 19.92, 4.61, 20.0, 5.0, 20.0, 7.0, 2.0, 9.0, 20.0, 15.0, 20.0, 3.0, 34.0, 5.0, 3.0, 19.0, 3.0, 19.46,
    3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56,
    20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2,
    19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54, 3.05, 5.0,
    3.0, 5.0, 3.0, 30.0, 11.0, 9.0, 10.95, 9.46, 10.8, 9.88, 10.56, 10.25, 10.25, 10.56, 9.88, 10.8, 9.46, 10.95, 9.0, 11.0,
    8.54, 10.95, 8.12, 10.8, 7.75, 10.56, 7.44, 10.25, 7.2, 9.88, 7.05, 9.46, 7.0, 9.0, 7.05, 8.54, 7.2, 8.12, 7.44, 7.75,
    7.75, 7.44, 8.12, 7.2, 8.54, 7.05, 9.0, 7.0, 9.46, 7.05, 9.88, 7.2, 10.25, 7.44, 10.56, 7.75, 10.8, 8.12, 10.95, 8.54,
    11.0, 9.0, 11.0, 9.0, 10.0, 21.0, 15.0, 17.91, 11.91, 17.55, 11.63, 17.15, 11.44, 16.72, 11.34, 16.28, 11.34, 15.85, 11.44, 15.45,
    11.63, 15.09, 11.91, 6.0, 21.0, 2.0, 3.0, 16.0, 18.0, 22.0, 12.0, 16.0, 6.0, 3.0, 8.0, 6.0, 2.0, 12.0, 8.0, 18.0,
    2.0, 2.0, 12.0, 19.0, 20.0, 19.0, 3.0, 4.0, 17.0, 10.0, 11.0, 4.0, 5.0, 2.0, 34.0, 10.0, 8.0, 20.0, 8.0, 20.46,
    8.05, 20.88, 8.2, 21.25, 8.44, 21.56, 8.75, 21.8, 9.12, 21.95, 9.54, 22.0, 10.0, 22.0, 20.0, 21.95, 20.46, 21.8, 20.88, 21.56,
    21.25, 21.25, 21.56, 20.88, 21.8, 20.46, 21.95, 20.0, 22.0, 10.0, 22.0, 9.54, 21.95, 9.12, 21.8, 8.75, 21.56, 8.44, 21.25, 8.2,
    20.88, 8.05, 20.46, 8.0, 20.0, 8.0, 10.0, 8.05, 9.54, 8.2, 9.12, 8.44, 8.75, 8.75, 8.44, 9.12, 8.2, 9.54, 8.05, 10.0,
    8.0, 10.0, 8.0, 24.0, 4.0, 16.0, 3.54, 15.95, 3.12, 15.8, 2.75, 15.56, 2.44, 15.25, 2.2, 14.88, 2.05, 14.46, 2.0, 14.0,
    2.0, 4.0, 2.05, 3.54, 2.2, 3.12, 2.44, 2.75, 2.75, 2.44, 3.12, 2.2, 3.54, 2.05, 4.0, 2.0, 14.0, 2.0, 14.46, 2.05,
    14.88, 2.2, 15.25, 2.44, 15.56, 2.75, 15.8, 3.12, 15.95, 3.54, 16.0, 4.0, 2.0, 37.0, 21.18, 6.81, 21.47, 6.46, 21.7, 6.08,
    21.87, 5.67, 21.97, 5.25, 22.0, 4.82, 21.97, 4.39, 21.87, 3.96, 21.7, 3.56, 21.47, 3.17, 21.18, 2.82, 20.83, 2.53, 20.44, 2.3,
    20.04, 2.13, 19.61, 2.03, 19.18, 2.0, 18.75, 2.03, 18.33, 2.13, 17.92, 2.3, 17.54, 2.53, 17.19, 2.82, 3.84, 16.18, 3.63, 16.42,
    3.46, 16.7, 3.34, 17.0, 2.02, 21.36, 2.0, 21.53, 2.04, 21.7, 2.15, 21.85, 2.3, 21.96, 2.47, 22.0, 2.64, 21.98, 7.0, 20.66,
    7.3, 20.54, 7.58, 20.37, 7.83, 20.16, 21.18, 6.81, 2.0, 15.0, 5.0, 19.0, 9.0, 2.0, 57.0, 10.0, 13.0, 10.31, 13.37, 10.64,
    13.71, 11.01, 14.01, 11.4, 14.27, 11.82, 14.5, 12.25, 14.69, 12.7, 14.83, 13.17, 14.94, 13.65, 14.99, 14.13, 15.0, 14.6, 14.97, 15.07,
    14.89, 15.53, 14.77, 15.97, 14.6, 16.4, 14.4, 16.8, 14.15, 17.18, 13.86, 17.54, 13.54, 20.54, 10.54, 20.84, 10.2, 21.1, 9.85, 21.33,
    9.47, 21.52, 9.09, 21.67, 8.69, 21.79, 8.28, 21.88, 7.86, 21.93, 7.45, 21.94, 7.02, 21.92, 6.6, 21.86, 6.18, 21.77, 5.77, 21.65,
    5.36, 21.48, 4.97, 21.29, 4.58, 21.05, 4.22, 20.78, 3.86, 20.48, 3.53, 20.15, 3.23, 19.8, 2.96, 19.43, 2.73, 19.04, 2.53, 18.65,
    2.36, 18.24, 2.24, 17.83, 2.14, 17.41, 2.09, 16.99, 2.07, 16.57, 2.08, 16.15, 2.13, 15.73, 2.21, 15.32, 2.33, 14.92, 2.49, 14.54,
    2.68, 14.16, 2.91, 13.81, 3.17, 13.47, 3.47, 11.75, 5.18, 57.0, 14.0, 11.0, 13.69, 10.63, 13.36, 10.29, 12.99, 9.99, 12.6, 9.73,
    12.18, 9.5, 11.75, 9.31, 11.3, 9.17, 10.83, 9.06, 10.35, 9.01, 9.87, 9.0, 9.4, 9.03, 8.93, 9.11, 8.47, 9.23, 8.03, 9.4,
    7.6, 9.6, 7.2, 9.85, 6.82, 10.14, 6.46, 10.46, 3.46, 13.46, 3.16, 13.8, 2.9, 14.15, 2.67, 14.53, 2.48, 14.91, 2.33, 15.31,
    2.21, 15.72, 2.12, 16.14, 2.07, 16.55, 2.06, 16.98, 2.08, 17.4, 2.14, 17.82, 2.23, 18.23, 2.35, 18.64, 2.52, 19.03, 2.71, 19.42,
    2.95, 19.78, 3.22, 20.14, 3.52, 20.47, 3.85, 20.77, 4.2, 21.04, 4.57, 21.27, 4.96, 21.47, 5.35, 21.64, 5.76, 21.76, 6.17, 21.86,
    6.59, 21.91, 7.01, 21.93, 7.43, 21.92, 7.85, 21.87, 8.27, 21.79, 8.68, 21.67, 9.08, 21.51, 9.46, 21.32, 9.84, 21.09, 10.19, 20.83,
    10.53, 20.53, 12.24, 18.82, 1.0, 55.0, 15.91, 4.0, 16.0, 3.6, 15.97, 3.2, 15.84, 2.83, 15.61, 2.5, 15.3, 2.23, 14.93, 2.06,
    14.53, 2.0, 14.14, 2.05, 13.77, 2.19, 13.44, 2.44, 4.44, 11.44, 4.18, 11.8, 4.03, 12.21, 4.01, 12.64, 4.11, 13.07, 4.34, 13.45,
    4.67, 13.75, 5.06, 13.93, 5.5, 14.0, 9.5, 14.0, 9.66, 14.03, 9.8, 14.1, 9.91, 14.21, 9.98, 14.35, 10.0, 14.51, 9.97, 14.66,
    8.09, 20.0, 8.0, 20.4, 8.03, 20.8, 8.16, 21.17, 8.39, 21.5, 8.7, 21.77, 9.07, 21.94, 9.47, 22.0, 9.86, 21.95, 10.24, 21.81,
    10.56, 21.56, 19.56, 12.56, 19.83, 12.2, 19.97, 11.79, 19.99, 11.36, 19.89, 10.93, 19.66, 10.55, 19.33, 10.25, 18.94, 10.07, 18.5, 10.0,
    14.5, 10.0, 14.35, 9.97, 14.21, 9.9, 14.09, 9.79, 14.02, 9.65, 14.0, 9.49, 14.03, 9.33, 15.91, 4.0, 1.0, 96.0, 20.0, 13.0,
    19.98, 13.61, 19.93, 14.2, 19.84, 14.76, 19.72, 15.3, 19.57, 15.81, 19.39, 16.3, 19.18, 16.77, 18.94, 17.22, 18.67, 17.65, 18.38, 18.05,
    18.07, 18.44, 17.73, 18.81, 17.37, 19.15, 16.99, 19.49, 16.59, 19.8, 16.17, 20.1, 15.74, 20.38, 15.29, 20.64, 14.83, 20.89, 14.35, 21.13,
    13.86, 21.35, 13.36, 21.56, 12.86, 21.76, 12.34, 21.95, 12.12, 22.0, 11.89, 21.99, 11.67, 21.94, 11.15, 21.76, 10.64, 21.56, 10.14, 21.35,
    9.66, 21.13, 9.18, 20.89, 8.71, 20.64, 8.26, 20.37, 7.83, 20.09, 7.41, 19.8, 7.01, 19.48, 6.63, 19.15, 6.27, 18.81, 5.93, 18.44,
    5.62, 18.05, 5.33, 17.65, 5.06, 17.22, 4.82, 16.77, 4.61, 16.3, 4.43, 15.81, 4.28, 15.3, 4.16, 14.76, 4.07, 14.2, 4.02, 13.61,
    4.0, 13.0, 4.0, 6.0, 4.08, 5.61, 4.29, 5.29, 4.61, 5.08, 5.0, 5.0, 5.41, 4.98, 5.82, 4.94, 6.25, 4.86, 6.68, 4.76,
    7.12, 4.63, 7.56, 4.48, 8.0, 4.31, 8.44, 4.11, 8.87, 3.89, 9.29, 3.66, 9.71, 3.41, 10.11, 3.15, 10.51, 2.87, 10.88, 2.58,
    11.24, 2.28, 11.6, 2.07, 12.0, 2.0, 12.4, 2.07, 12.76, 2.28, 13.12, 2.58, 13.5, 2.87, 13.89, 3.15, 14.3, 3.42, 14.71, 3.66,
    15.14, 3.9, 15.57, 4.11, 16.01, 4.31, 16.44, 4.48, 16.88, 4.63, 17.32, 4.76, 17.75, 4.86, 18.18, 4.94, 18.59, 4.98, 19.0, 5.0,
    19.39, 5.08, 19.71, 5.29, 19.92, 5.61, 20.0, 6.0, 20.0, 13.0, 14.0, 2.0, 12.0, 20.0, 12.0, 22.0, 2.0, 12.0, 2.0, 12.0,
    4.0, 2.0, 17.0, 20.0, 17.0, 22.0, 2.0, 17.0, 2.0, 17.0, 4.0, 2.0, 2.0, 12.0, 4.0, 12.0, 2.0, 2.0, 17.0, 4.0,
    17.0, 2.0, 2.0, 7.0, 4.0, 7.0, 2.0, 20.0, 12.0, 22.0, 12.0, 2.0, 20.0, 17.0, 22.0, 17.0, 2.0, 20.0, 7.0, 22.0,
    7.0, 2.0, 7.0, 20.0, 7.0, 22.0, 2.0, 7.0, 2.0, 7.0, 4.0, 34.0, 6.0, 4.0, 18.0, 4.0, 18.46, 4.05, 18.88, 4.2,
    19.25, 4.44, 19.56, 4.75, 19.8, 5.12, 19.95, 5.54, 20.0, 6.0, 20.0, 18.0, 19.95, 18.46, 19.8, 18.88, 19.56, 19.25, 19.25, 19.56,
    18.88, 19.8, 18.46, 19.95, 18.0, 20.0, 6.0, 20.0, 5.54, 19.95, 5.12, 19.8, 4.75, 19.56, 4.44, 19.25, 4.2, 18.88, 4.05, 18.46,
    4.0, 18.0, 4.0, 6.0, 4.05, 5.54, 4.2, 5.12, 4.44, 4.75, 4.75, 4.44, 5.12, 4.2, 5.54, 4.05, 6.0, 4.0, 6.0, 4.0,
    22.0, 9.0, 8.0, 15.0, 8.0, 15.39, 8.08, 15.71, 8.29, 15.92, 8.61, 16.0, 9.0, 16.0, 15.0, 15.92, 15.39, 15.71, 15.71, 15.39,
    15.92, 15.0, 16.0, 9.0, 16.0, 8.61, 15.92, 8.29, 15.71, 8.08, 15.39, 8.0, 15.0, 8.0, 9.0, 8.08, 8.61, 8.29, 8.29, 8.61,
    8.08, 9.0, 8.0, 9.0, 8.0, 3.0, 90.0, 21.0, 5.0, 20.98, 5.22, 20.9, 5.44, 20.78, 5.66, 20.62, 5.87, 20.41, 6.07, 20.16,
    6.26, 19.88, 6.45, 19.55, 6.63, 19.19, 6.81, 18.79, 6.97, 18.36, 7.12, 17.9, 7.26, 17.42, 7.4, 16.9, 7.52, 16.36, 7.63, 15.79,
    7.72, 15.21, 7.8, 14.6, 7.87, 13.97, 7.93, 13.33, 7.97, 12.67, 7.99, 12.0, 8.0, 11.33, 7.99, 10.67, 7.97, 10.03, 7.93, 9.4,
    7.87, 8.79, 7.8, 8.21, 7.72, 7.64, 7.63, 7.1, 7.52, 6.58, 7.4, 6.1, 7.26, 5.64, 7.12, 5.21, 6.97, 4.81, 6.81, 4.45,
    6.63, 4.12, 6.45, 3.84, 6.26, 3.59, 6.07, 3.38, 5.87, 3.22, 5.66, 3.1, 5.44, 3.02, 5.22, 3.0, 5.0, 3.02, 4.78, 3.1,
    4.56, 3.22, 4.34, 3.38, 4.13, 3.59, 3.93, 3.84, 3.74, 4.12, 3.55, 4.45, 3.37, 4.81, 3.19, 5.21, 3.03, 5.64, 2.88, 6.1,
    2.74, 6.58, 2.6, 7.1, 2.48, 7.64, 2.37, 8.21, 2.28, 8.79, 2.2, 9.4, 2.13, 10.03, 2.07, 10.67, 2.03, 11.33, 2.01, 12.0,
    2.0, 12.67, 2.01, 13.33, 2.03, 13.97, 2.07, 14.6, 2.13, 15.21, 2.2, 15.79, 2.28, 16.36, 2.37, 16.9, 2.48, 17.42, 2.6, 17.9,
    2.74, 18.36, 2.88, 18.79, 3.03, 19.19, 3.19, 19.55, 3.37, 19.88, 3.55, 20.16, 3.74, 20.41, 3.93, 20.62, 4.13, 20.78, 4.34, 20.9,
    4.56, 20.98, 4.78, 21.0, 5.0, 21.0, 5.0, 47.0, 3.0, 5.0, 3.0, 19.0, 3.02, 19.22, 3.1, 19.44, 3.22, 19.66, 3.38, 19.87,
    3.59, 20.07, 3.84, 20.26, 4.12, 20.45, 4.45, 20.63, 4.81, 20.81, 5.21, 20.97, 5.64, 21.12, 6.1, 21.26, 6.58, 21.4, 7.1, 21.52,
    7.64, 21.63, 8.21, 21.72, 8.79, 21.8, 9.4, 21.87, 10.03, 21.93, 10.67, 21.97, 11.33, 21.99, 12.0, 22.0, 12.67, 21.99, 13.33, 21.97,
    13.97, 21.93, 14.6, 21.87, 15.21, 21.8, 15.79, 21.72, 16.36, 21.63, 16.9, 21.52, 17.42, 21.4, 17.9, 21.26, 18.36, 21.12, 18.79, 20.97,
    19.19, 20.81, 19.55, 20.63, 19.88, 20.45, 20.16, 20.26, 20.41, 20.07, 20.62, 19.87, 20.78, 19.66, 20.9, 19.44, 20.98, 19.22, 21.0, 19.0,
    21.0, 5.0, 45.0, 3.0, 12.0, 3.02, 12.22, 3.1, 12.44, 3.22, 12.66, 3.38, 12.87, 3.59, 13.07, 3.84, 13.26, 4.12, 13.45, 4.45,
    13.63, 4.81, 13.81, 5.21, 13.97, 5.64, 14.12, 6.1, 14.26, 6.58, 14.4, 7.1, 14.52, 7.64, 14.63, 8.21, 14.72, 8.79, 14.8, 9.4,
    14.87, 10.03, 14.93, 10.67, 14.97, 11.33, 14.99, 12.0, 15.0, 12.67, 14.99, 13.33, 14.97, 13.97, 14.93, 14.6, 14.87, 15.21, 14.8, 15.79,
    14.72, 16.36, 14.63, 16.9, 14.52, 17.42, 14.4, 17.9, 14.26, 18.36, 14.12, 18.79, 13.97, 19.19, 13.81, 19.55, 13.63, 19.88, 13.45, 20.16,
    13.26, 20.41, 13.07, 20.62, 12.87, 20.78, 12.66, 20.9, 12.44, 20.98, 12.22, 21.0, 12.0, 6.0, 2.0, 3.0, 5.0, 3.01, 5.0, 2.0,
    3.0, 12.0, 3.01, 12.0, 2.0, 3.0, 19.0, 3.01, 19.0, 2.0, 8.0, 5.0, 21.0, 5.0, 2.0, 8.0, 12.0, 21.0, 12.0, 2.0,
    8.0, 19.0, 21.0, 19.0, 3.0, 2.0, 4.0, 5.0, 20.0, 5.0, 2.0, 4.0, 12.0, 20.0, 12.0, 2.0, 4.0, 19.0, 20.0, 19.0,
    1.0, 36.0, 10.0, 20.0, 10.07, 20.36, 10.26, 20.67, 10.55, 20.89, 12.55, 21.89, 12.88, 21.99, 13.21, 21.98, 13.53, 21.85, 13.78, 21.63,
    13.94, 21.33, 14.0, 21.0, 14.0, 14.0, 14.03, 13.63, 14.13, 13.28, 14.29, 12.95, 14.52, 12.66, 21.74, 4.67, 21.94, 4.34, 22.0, 3.97,
    21.91, 3.59, 21.69, 3.28, 21.38, 3.07, 21.0, 3.0, 3.0, 3.0, 2.62, 3.07, 2.31, 3.28, 2.09, 3.59, 2.0, 3.97, 2.06, 4.34,
    2.26, 4.67, 9.48, 12.66, 9.71, 12.95, 9.87, 13.28, 9.97, 13.63, 10.0, 14.0, 10.0, 20.0, 1.0, 96.0, 14.7, 6.3, 14.49, 6.63,
    14.42, 7.0, 14.49, 7.37, 14.7, 7.7, 16.3, 9.3, 16.63, 9.51, 17.0, 9.58, 17.37, 9.51, 17.7, 9.3, 20.8, 6.2, 21.18, 6.01,
    21.55, 6.09, 21.79, 6.41, 21.89, 6.86, 21.96, 7.32, 22.0, 7.77, 22.0, 8.22, 21.97, 8.67, 21.9, 9.11, 21.8, 9.55, 21.67, 9.98,
    21.51, 10.39, 21.32, 10.8, 21.09, 11.19, 20.84, 11.56, 20.55, 11.92, 20.24, 12.25, 19.9, 12.57, 19.54, 12.85, 19.16, 13.11, 18.76, 13.33,
    18.35, 13.53, 17.93, 13.69, 17.51, 13.81, 17.07, 13.91, 16.63, 13.97, 16.18, 14.0, 15.73, 14.0, 15.28, 13.96, 14.84, 13.89, 14.4, 13.78,
    13.96, 13.64, 13.53, 13.47, 5.62, 21.38, 5.29, 21.65, 4.92, 21.84, 4.53, 21.96, 4.12, 22.0, 3.72, 21.96, 3.32, 21.84, 2.95, 21.65,
    2.62, 21.38, 2.35, 21.05, 2.16, 20.68, 2.04, 20.28, 2.0, 19.88, 2.04, 19.47, 2.16, 19.08, 2.35, 18.71, 2.62, 18.38, 10.53, 10.47,
    10.36, 10.04, 10.22, 9.6, 10.11, 9.16, 10.04, 8.72, 10.0, 8.27, 10.0, 7.82, 10.03, 7.37, 10.09, 6.93, 10.19, 6.49, 10.32, 6.07,
    10.48, 5.65, 10.67, 5.24, 10.89, 4.84, 11.15, 4.46, 11.44, 4.1, 11.75, 3.76, 12.09, 3.45, 12.44, 3.16, 12.81, 2.91, 13.2, 2.68,
    13.61, 2.49, 14.02, 2.33, 14.45, 2.2, 14.89, 2.1, 15.33, 2.03, 15.78, 2.0, 16.23, 2.0, 16.69, 2.04, 17.14, 2.11, 17.59, 2.21,
    17.91, 2.45, 17.99, 2.82, 17.81, 3.2, 14.7, 6.3, 4.0, 37.0, 11.0, 21.73, 11.39, 21.9, 11.79, 21.99, 12.21, 21.99, 12.61, 21.9,
    13.0, 21.73, 20.0, 17.73, 20.34, 17.48, 20.62, 17.17, 20.83, 16.82, 20.96, 16.42, 21.0, 16.0, 21.0, 8.0, 20.96, 7.58, 20.83, 7.18,
    20.62, 6.83, 20.34, 6.52, 20.0, 6.27, 13.0, 2.27, 12.61, 2.1, 12.21, 2.01, 11.79, 2.01, 11.39, 2.1, 11.0, 2.27, 4.0, 6.27,
    3.66, 6.52, 3.38, 6.83, 3.17, 7.18, 3.04, 7.58, 3.0, 8.0, 3.0, 16.0, 3.04, 16.42, 3.17, 16.82, 3.38, 17.17, 3.66, 17.48,
    4.0, 17.73, 11.0, 21.73, 2.0, 12.0, 22.0, 12.0, 12.0, 3.0, 3.29, 7.0, 12.0, 12.0, 20.71, 7.0, 2.0, 7.5, 4.27, 16.5,
    9.42, 3.0, 25.0, 12.83, 2.18, 12.42, 2.05, 12.0, 2.0, 11.58, 2.05, 11.17, 2.18, 2.6, 6.08, 2.29, 6.3, 2.08, 6.62, 2.0,
    7.0, 2.08, 7.37, 2.29, 7.69, 2.6, 7.91, 11.18, 11.82, 11.59, 11.95, 12.01, 12.0, 12.43, 11.95, 12.84, 11.82, 21.42, 7.92, 21.74,
    7.7, 21.94, 7.38, 22.02, 7.0, 21.94, 6.63, 21.74, 6.31, 21.42, 6.09, 12.83, 2.18, 13.0, 2.0, 12.0, 2.07, 12.37, 2.27, 12.69,
    2.58, 12.91, 11.18, 16.82, 11.58, 16.95, 12.0, 17.0, 12.42, 16.95, 12.83, 16.82, 21.41, 12.92, 21.73, 12.7, 21.93, 12.38, 22.0, 12.0,
    13.0, 2.0, 17.0, 2.07, 17.37, 2.27, 17.69, 2.58, 17.91, 11.18, 21.82, 11.58, 21.95, 12.0, 22.0, 12.42, 21.95, 12.83, 21.82, 21.41,
    17.92, 21.73, 17.7, 21.93, 17.38, 22.0, 17.0, 3.0, 37.0, 21.0, 8.0, 20.96, 7.58, 20.83, 7.18, 20.62, 6.83, 20.34, 6.52, 20.0,
    6.27, 13.0, 2.27, 12.61, 2.1, 12.21, 2.01, 11.79, 2.01, 11.39, 2.1, 11.0, 2.27, 4.0, 6.27, 3.66, 6.52, 3.38, 6.83, 3.17,
    7.18, 3.04, 7.58, 3.0, 8.0, 3.0, 16.0, 3.04, 16.42, 3.17, 16.82, 3.38, 17.17, 3.66, 17.48, 4.0, 17.73, 11.0, 21.73, 11.39,
    21.9, 11.79, 21.99, 12.21, 21.99, 12.61, 21.9, 13.0, 21.73, 20.0, 17.73, 20.34, 17.48, 20.62, 17.17, 20.83, 16.82, 20.96, 16.42, 21.0,
    16.0, 21.0, 8.0, 3.0, 3.3, 7.0, 12.0, 12.0, 20.7, 7.0, 2.0, 12.0, 22.0, 12.0, 12.0, 1.0, 34.0, 5.0, 3.0, 19.0,
    3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8,
    19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44,
    20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54,
    3.05, 5.0, 3.0, 5.0, 3.0, 1.0, 98.0, 22.0, 12.0, 21.98, 12.68, 21.91, 13.36, 21.8, 14.02, 21.64, 14.66, 21.45, 15.28, 21.21,
    15.89, 20.94, 16.48, 20.63, 17.05, 20.29, 17.59, 19.92, 18.11, 19.51, 18.6, 19.07, 19.07, 18.6, 19.51, 18.11, 19.92, 17.59, 20.29, 17.05,
    20.63, 16.48, 20.94, 15.89, 21.21, 15.28, 21.45, 14.66, 21.64, 14.02, 21.8, 13.36, 21.91, 12.68, 21.98, 12.0, 22.0, 11.32, 21.98, 10.64,
    21.91, 9.98, 21.8, 9.34, 21.64, 8.72, 21.45, 8.11, 21.21, 7.52, 20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93,
    19.07, 4.49, 18.6, 4.08, 18.11, 3.71, 17.59, 3.37, 17.05, 3.06, 16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09,
    13.36, 2.02, 12.68, 2.0, 12.0, 2.02, 11.32, 2.09, 10.64, 2.2, 9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37,
    6.95, 3.71, 6.41, 4.08, 5.89, 4.49, 5.4, 4.93, 4.93, 5.4, 4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11,
    2.79, 8.72, 2.55, 9.34, 2.36, 9.98, 2.2, 10.64, 2.09, 11.32, 2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.09, 14.02, 2.2, 14.66,
    2.36, 15.28, 2.55, 15.89, 2.79, 16.48, 3.06, 17.05, 3.37, 17.59, 3.71, 18.11, 4.08, 18.6, 4.49, 19.07, 4.93, 19.51, 5.4, 19.92,
    5.89, 20.29, 6.41, 20.63, 6.95, 20.94, 7.52, 21.21, 8.11, 21.45, 8.72, 21.64, 9.34, 21.8, 9.98, 21.91, 10.64, 21.98, 11.32, 22.0,
    12.0, 22.0, 12.0, 4.0, 3.0, 15.0, 3.0, 21.0, 3.0, 21.0, 9.0, 2.0, 21.0, 3.0, 14.0, 10.0, 2.0, 3.0, 21.0, 10.0,
    14.0, 3.0, 9.0, 21.0, 3.0, 21.0, 3.0, 15.0, 4.0, 2.0, 14.0, 10.0, 21.0, 3.0, 3.0, 20.0, 10.0, 14.0, 10.0, 14.0,
    4.0, 2.0, 3.0, 21.0, 10.0, 14.0, 3.0, 4.0, 14.0, 10.0, 14.0, 10.0, 20.0, 2.0, 2.0, 12.0, 2.0, 12.0, 12.0, 73.0,
    18.4, 6.6, 18.82, 7.05, 19.2, 7.52, 19.55, 8.01, 19.86, 8.52, 20.14, 9.04, 20.37, 9.57, 20.58, 10.12, 20.74, 10.67, 20.87, 11.24,
    20.96, 11.81, 21.02, 12.38, 21.04, 12.95, 21.02, 13.53, 20.96, 14.1, 20.87, 14.67, 20.74, 15.23, 20.58, 15.79, 20.38, 16.34, 20.14, 16.87,
    19.87, 17.39, 19.56, 17.9, 19.21, 18.39, 18.83, 18.86, 18.41, 19.31, 17.96, 19.73, 17.49, 20.12, 17.0, 20.47, 16.5, 20.78, 15.98, 21.06,
    15.44, 21.3, 14.9, 21.5, 14.34, 21.66, 13.78, 21.79, 13.21, 21.89, 12.64, 21.94, 12.06, 21.96, 11.49, 21.95, 10.92, 21.89, 10.35, 21.8,
    9.78, 21.68, 9.23, 21.52, 8.68, 21.32, 8.14, 21.08, 7.62, 20.81, 7.11, 20.5, 6.62, 20.16, 6.15, 19.77, 5.7, 19.36, 5.28, 18.91,
    4.89, 18.44, 4.54, 17.95, 4.23, 17.44, 3.95, 16.92, 3.71, 16.39, 3.51, 15.84, 3.34, 15.29, 3.21, 14.73, 3.12, 14.16, 3.06, 13.59,
    3.04, 13.01, 3.05, 12.44, 3.1, 11.86, 3.19, 11.29, 3.32, 10.73, 3.48, 10.17, 3.67, 9.63, 3.91, 9.09, 4.18, 8.57, 4.49, 8.06,
    4.83, 7.57, 5.21, 7.09, 5.63, 6.64, 1.0, 37.0, 17.0, 3.0, 17.46, 3.05, 17.88, 3.2, 18.25, 3.44, 18.56, 3.75, 18.8, 4.12,
    18.95, 4.54, 19.0, 5.0, 19.0, 20.0, 18.94, 20.34, 18.77, 20.64, 18.5, 20.86, 18.17, 20.98, 17.83, 20.98, 17.5, 20.87, 12.99, 18.29,
    12.61, 18.12, 12.21, 18.04, 11.79, 18.04, 11.39, 18.12, 11.01, 18.29, 6.5, 20.87, 6.17, 20.98, 5.83, 20.98, 5.5, 20.86, 5.23, 20.64,
    5.06, 20.34, 5.0, 20.0, 5.0, 5.0, 5.05, 4.54, 5.2, 4.12, 5.44, 3.75, 5.75, 3.44, 6.12, 3.2, 6.54, 3.05, 7.0, 3.0,
    17.0, 3.0, 2.0, 39.0, 12.59, 2.59, 12.28, 2.34, 11.94, 2.15, 11.56, 2.04, 11.17, 2.0, 4.0, 2.0, 3.54, 2.05, 3.12, 2.2,
    2.75, 2.44, 2.44, 2.75, 2.2, 3.12, 2.05, 3.54, 2.0, 4.0, 2.0, 11.17, 2.04, 11.56, 2.15, 11.94, 2.34, 12.28, 2.59, 12.59,
    11.29, 21.29, 11.62, 21.57, 11.99, 21.78, 12.39, 21.92, 12.79, 21.99, 13.21, 21.99, 13.61, 21.92, 14.01, 21.78, 14.38, 21.57, 14.71, 21.29,
    21.29, 14.71, 21.57, 14.38, 21.78, 14.01, 21.92, 13.61, 21.99, 13.21, 21.99, 12.79, 21.92, 12.39, 21.78, 11.99, 21.57, 11.62, 21.29, 11.29,
    12.59, 2.59, -14.0, 8.0, 7.5, 7.93, 7.75, 7.75, 7.93, 7.5, 8.0, 7.25, 7.93, 7.07, 7.75, 7.0, 7.5, 7.07, 7.25, 7.25,
    7.07, 7.5, 7.0, 7.75, 7.07, 7.93, 7.25, 8.0, 7.5, 8.0, 7.5, 2.0, 8.0, 22.0, 7.0, 13.01, 12.73, 12.62, 12.9, 12.21,
    12.99, 11.8, 12.99, 11.39, 12.9, 11.0, 12.73, 2.0, 7.0, 34.0, 4.0, 4.0, 20.0, 4.0, 20.46, 4.05, 20.88, 4.2, 21.25, 4.44,
    21.56, 4.75, 21.8, 5.12, 21.95, 5.54, 22.0, 6.0, 22.0, 18.0, 21.95, 18.46, 21.8, 18.88, 21.56, 19.25, 21.25, 19.56, 20.88, 19.8,
    20.46, 19.95, 20.0, 20.0, 4.0, 20.0, 3.54, 19.95, 3.12, 19.8, 2.75, 19.56, 2.44, 19.25, 2.2, 18.88, 2.05, 18.46, 2.0, 18.0,
    2.0, 6.0, 2.05, 5.54, 2.2, 5.12, 2.44, 4.75, 2.75, 4.44, 3.12, 4.2, 3.54, 4.05, 4.0, 4.0, 4.0, 4.0, 1.0, 37.0,
    22.0, 17.0, 21.95, 17.46, 21.8, 17.88, 21.56, 18.25, 21.25, 18.56, 20.88, 18.8, 20.46, 18.95, 20.0, 19.0, 6.83, 19.0, 6.44, 19.04,
    6.06, 19.15, 5.72, 19.34, 5.41, 19.59, 3.21, 21.79, 2.98, 21.94, 2.71, 22.0, 2.44, 21.94, 2.21, 21.79, 2.05, 21.56, 2.0, 21.29,
    2.0, 5.0, 2.05, 4.54, 2.2, 4.12, 2.44, 3.75, 2.75, 3.44, 3.12, 3.2, 3.54, 3.05, 4.0, 3.0, 20.0, 3.0, 20.46, 3.05,
    20.88, 3.2, 21.25, 3.44, 21.56, 3.75, 21.8, 4.12, 21.95, 4.54, 22.0, 5.0, 22.0, 17.0, 3.0, 3.0, 18.0, 8.0, 22.0, 12.0,
    18.0, 16.0, 2.0, 2.0, 12.0, 22.0, 12.0, 3.0, 6.0, 8.0, 2.0, 12.0, 6.0, 16.0, 3.0, 21.0, 12.0, 9.0, 3.59, 17.41,
    3.34, 17.72, 3.15, 18.06, 3.04, 18.44, 3.0, 18.83, 3.0, 20.17, 2.96, 20.56, 2.85, 20.94, 2.66, 21.28, 2.41, 21.59, 2.72, 21.34,
    3.06, 21.15, 3.44, 21.04, 3.83, 21.0, 5.17, 21.0, 5.56, 20.96, 5.94, 20.85, 6.28, 20.66, 6.59, 20.41, 15.0, 12.0, 53.0, 18.0,
    9.0, 18.4, 9.4, 18.67, 9.73, 18.86, 10.1, 18.98, 10.49, 19.02, 10.9, 18.98, 11.3, 18.86, 11.7, 18.67, 12.07, 18.4, 12.4, 18.07,
    12.67, 17.7, 12.86, 17.3, 12.98, 16.9, 13.02, 16.49, 12.98, 16.1, 12.86, 15.73, 12.67, 15.4, 12.4, 11.6, 8.6, 11.33, 8.27, 11.14,
    7.9, 11.02, 7.51, 10.98, 7.1, 11.02, 6.7, 11.14, 6.3, 11.33, 5.93, 11.6, 5.6, 11.93, 5.33, 12.3, 5.14, 12.7, 5.02, 13.1,
    4.98, 13.51, 5.02, 13.9, 5.14, 14.27, 5.33, 14.6, 5.6, 15.0, 6.0, 18.4, 2.6, 18.75, 2.32, 19.14, 2.12, 19.57, 2.01, 20.01,
    1.98, 20.45, 2.05, 20.87, 2.21, 21.24, 2.45, 21.55, 2.76, 21.79, 3.13, 21.95, 3.55, 22.02, 3.99, 21.99, 4.43, 21.88, 4.86, 21.68,
    5.25, 21.4, 5.6, 18.0, 9.0, 2.0, 2.0, 22.0, 2.41, 21.59, 4.0, 2.0, 12.0, 3.0, 12.0, 21.0, 34.0, 5.0, 3.0, 19.0,
    3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8,
    19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44,
    20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54,
    3.05, 5.0, 3.0, 5.0, 3.0, 2.0, 3.0, 9.0, 21.0, 9.0, 2.0, 3.0, 15.0, 21.0, 15.0, 2.0, 10.0, 3.0, 3.0, 3.0,
    19.0, 3.05, 19.46, 3.2, 19.88, 3.44, 20.25, 3.75, 20.56, 4.12, 20.8, 4.54, 20.95, 5.0, 21.0, 21.0, 21.0, 4.0, 19.0, 9.0,
    14.0, 14.0, 10.0, 10.0, 7.0, 13.0, 2.0, 66.0, 7.0, 16.3, 7.46, 16.27, 7.91, 16.19, 8.35, 16.06, 8.75, 15.89, 9.14, 15.67,
    9.5, 15.41, 9.82, 15.11, 10.12, 14.78, 10.37, 14.41, 10.59, 14.02, 10.77, 13.61, 10.89, 13.17, 10.97, 12.72, 11.0, 12.25, 10.97, 11.82,
    10.89, 11.39, 10.76, 10.98, 10.57, 10.57, 10.33, 10.17, 10.04, 9.79, 9.69, 9.42, 9.29, 9.06, 8.96, 8.77, 8.64, 8.45, 8.35, 8.11,
    8.07, 7.75, 7.83, 7.37, 7.6, 6.98, 7.41, 6.58, 7.24, 6.16, 7.1, 5.73, 7.0, 5.3, 6.9, 5.73, 6.76, 6.16, 6.6, 6.58,
    6.4, 6.99, 6.18, 7.38, 5.93, 7.76, 5.66, 8.12, 5.36, 8.45, 5.05, 8.77, 4.71, 9.06, 4.31, 9.41, 3.96, 9.78, 3.66, 10.17,
    3.42, 10.57, 3.24, 10.98, 3.11, 11.4, 3.03, 11.82, 3.0, 12.25, 3.03, 12.72, 3.11, 13.17, 3.23, 13.61, 3.41, 14.02, 3.63, 14.41,
    3.88, 14.78, 4.18, 15.11, 4.5, 15.41, 4.86, 15.67, 5.25, 15.89, 5.65, 16.06, 6.09, 16.19, 6.54, 16.27, 7.0, 16.3, 7.0, 16.3,
    75.0, 12.56, 6.6, 12.81, 6.18, 13.04, 5.76, 13.25, 5.32, 13.44, 4.87, 13.61, 4.42, 13.76, 3.96, 13.89, 3.49, 14.0, 3.02, 14.11,
    3.49, 14.23, 3.95, 14.38, 4.41, 14.55, 4.87, 14.75, 5.31, 14.96, 5.75, 15.19, 6.19, 15.44, 6.61, 15.7, 7.02, 15.99, 7.42, 16.29,
    7.81, 16.6, 8.18, 16.93, 8.54, 17.27, 8.88, 17.63, 9.21, 18.0, 9.52, 18.41, 9.87, 18.8, 10.22, 19.15, 10.59, 19.47, 10.96, 19.76,
    11.34, 20.02, 11.73, 20.25, 12.12, 20.45, 12.52, 20.62, 12.92, 20.76, 13.33, 20.86, 13.75, 20.94, 14.17, 20.98, 14.59, 21.0, 15.02, 20.99,
    15.49, 20.94, 15.95, 20.87, 16.41, 20.76, 16.85, 20.63, 17.29, 20.47, 17.71, 20.29, 18.12, 20.07, 18.52, 19.84, 18.91, 19.57, 19.28, 19.29,
    19.63, 18.98, 19.96, 18.65, 20.27, 18.3, 20.56, 17.93, 20.83, 17.54, 21.08, 17.13, 21.3, 16.71, 21.49, 16.27, 21.66, 15.82, 21.79, 15.38,
    21.9, 14.92, 21.97, 14.47, 22.01, 14.02, 22.03, 13.56, 22.01, 13.12, 21.97, 12.67, 21.9, 12.23, 21.8, 11.8, 21.67, 11.37, 21.51, 10.96,
    21.32, 10.56, 21.11, 10.17, 20.87, 9.79, 20.6, 9.43, 20.31, 9.09, 19.99, 5.0, 49.0, 20.34, 6.48, 20.6, 6.91, 20.85, 7.34, 21.06,
    7.78, 21.26, 8.22, 21.43, 8.68, 21.58, 9.14, 21.71, 9.6, 21.81, 10.07, 21.89, 10.55, 21.95, 11.02, 21.99, 11.5, 22.0, 11.98, 21.99,
    12.46, 21.96, 12.94, 21.9, 13.41, 21.82, 13.89, 21.72, 14.36, 21.59, 14.83, 21.45, 15.29, 21.28, 15.74, 21.08, 16.19, 20.87, 16.63, 20.63,
    17.06, 20.36, 17.48, 20.08, 17.89, 19.78, 18.29, 19.46, 18.66, 19.13, 19.02, 18.78, 19.36, 18.41, 19.67, 18.04, 19.98, 17.65, 20.26, 17.24,
    20.52, 16.83, 20.76, 16.4, 20.98, 15.97, 21.18, 15.53, 21.36, 15.07, 21.52, 14.61, 21.66, 14.15, 21.77, 13.67, 21.86, 13.2, 21.93, 12.71,
    21.98, 12.23, 22.0, 11.74, 22.0, 11.25, 21.97, 10.76, 21.93, 10.27, 21.85, 49.0, 3.66, 17.52, 3.4, 17.09, 3.15, 16.66, 2.94, 16.22,
    2.74, 15.78, 2.57, 15.32, 2.42, 14.86, 2.29, 14.4, 2.19, 13.92, 2.11, 13.45, 2.05, 12.98, 2.01, 12.5, 2.0, 12.02, 2.01, 11.54,
    2.04, 11.06, 2.1, 10.58, 2.18, 10.11, 2.28, 9.64, 2.41, 9.17, 2.56, 8.71, 2.73, 8.26, 2.92, 7.81, 3.14, 7.37, 3.38, 6.93,
    3.64, 6.51, 3.92, 6.1, 4.22, 5.71, 4.54, 5.34, 4.88, 4.98, 5.23, 4.64, 5.59, 4.32, 5.97, 4.02, 6.36, 3.74, 6.76, 3.48,
    7.18, 3.24, 7.6, 3.02, 8.04, 2.82, 8.48, 2.64, 8.93, 2.48, 9.39, 2.35, 9.86, 2.23, 10.33, 2.14, 10.81, 2.07, 11.29, 2.02,
    11.78, 2.0, 12.26, 2.0, 12.76, 2.03, 13.25, 2.08, 13.74, 2.15, 46.0, 15.0, 12.0, 14.97, 12.44, 14.87, 12.87, 14.72, 13.26, 14.52,
    13.63, 14.26, 13.97, 13.97, 14.26, 13.63, 14.52, 13.26, 14.72, 12.87, 14.87, 12.44, 14.97, 12.0, 15.0, 11.56, 14.97, 11.13, 14.87, 10.74,
    14.72, 10.37, 14.52, 10.03, 14.26, 9.74, 13.97, 9.48, 13.63, 9.28, 13.26, 9.13, 12.87, 9.03, 12.44, 9.0, 12.0, 9.03, 11.56, 9.13,
    11.13, 9.28, 10.74, 9.48, 10.37, 9.74, 10.03, 10.03, 9.74, 10.37, 9.48, 10.74, 9.28, 11.13, 9.13, 11.56, 9.03, 12.0, 9.0, 12.44,
    9.03, 12.87, 9.13, 13.26, 9.28, 13.63, 9.48, 13.97, 9.74, 14.26, 10.03, 14.52, 10.37, 14.72, 10.74, 14.87, 11.13, 14.97, 11.56, 15.0,
    12.0, 15.0, 12.0, 30.0, 21.0, 5.0, 20.95, 5.46, 20.8, 5.88, 20.56, 6.25, 20.25, 6.56, 19.88, 6.8, 19.46, 6.95, 19.0, 7.0,
    18.54, 6.95, 18.12, 6.8, 17.75, 6.56, 17.44, 6.25, 17.2, 5.88, 17.05, 5.46, 17.0, 5.0, 17.05, 4.54, 17.2, 4.12, 17.44, 3.75,
    17.75, 3.44, 18.12, 3.2, 18.54, 3.05, 19.0, 3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54,
    21.0, 5.0, 21.0, 5.0, 30.0, 7.0, 19.0, 6.95, 19.46, 6.8, 19.88, 6.56, 20.25, 6.25, 20.56, 5.88, 20.8, 5.46, 20.95, 5.0,
    21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.05, 18.54, 3.2, 18.12, 3.44,
    17.75, 3.75, 17.44, 4.12, 17.2, 4.54, 17.05, 5.0, 17.0, 5.46, 17.05, 5.88, 17.2, 6.25, 17.44, 6.56, 17.75, 6.8, 18.12, 6.95,
    18.54, 7.0, 19.0, 7.0, 19.0, 1.0, 30.0, 22.0, 12.0, 19.52, 12.0, 19.08, 12.05, 18.67, 12.19, 18.31, 12.41, 18.0, 12.7, 17.75,
    13.05, 17.59, 13.46, 15.24, 21.82, 15.19, 21.91, 15.1, 21.98, 15.0, 22.0, 14.9, 21.98, 14.81, 21.91, 14.76, 21.82, 9.24, 2.18, 9.19,
    2.09, 9.1, 2.02, 9.0, 2.0, 8.9, 2.02, 8.81, 2.09, 8.76, 2.18, 6.41, 10.54, 6.25, 10.95, 6.0, 11.3, 5.69, 11.59, 5.33,
    11.81, 4.92, 11.95, 4.49, 12.0, 2.0, 12.0, 3.0, 22.0, 8.3, 10.0, 8.05, 9.97, 7.82, 9.85, 7.66, 9.65, 7.57, 9.41, 7.58,
    9.16, 7.68, 8.92, 11.4, 3.0, 11.55, 2.81, 11.75, 2.69, 11.99, 2.64, 12.22, 2.67, 12.43, 2.78, 12.6, 2.96, 16.3, 8.9, 16.4,
    9.13, 16.42, 9.38, 16.35, 9.62, 16.19, 9.82, 15.98, 9.95, 15.73, 10.0, 8.3, 10.0, 22.0, 4.0, 14.0, 9.0, 14.0, 9.39, 14.08,
    9.71, 14.29, 9.92, 14.61, 10.0, 15.0, 10.0, 20.0, 9.92, 20.39, 9.71, 20.71, 9.39, 20.92, 9.0, 21.0, 4.0, 21.0, 3.61, 20.92,
    3.29, 20.71, 3.08, 20.39, 3.0, 20.0, 3.0, 15.0, 3.08, 14.61, 3.29, 14.29, 3.61, 14.08, 4.0, 14.0, 4.0, 14.0, 54.0, 21.0,
    17.5, 20.97, 17.94, 20.89, 18.36, 20.76, 18.77, 20.59, 19.15, 20.37, 19.5, 20.12, 19.82, 19.82, 20.12, 19.5, 20.37, 19.15, 20.59, 18.77,
    20.76, 18.36, 20.89, 17.94, 20.97, 17.5, 21.0, 17.06, 20.97, 16.64, 20.89, 16.23, 20.76, 15.85, 20.59, 15.5, 20.37, 15.18, 20.12, 14.88,
    19.82, 14.63, 19.5, 14.41, 19.15, 14.24, 18.77, 14.11, 18.36, 14.03, 17.94, 14.0, 17.5, 14.03, 17.06, 14.11, 16.64, 14.24, 16.23, 14.41,
    15.85, 14.63, 15.5, 14.88, 15.18, 15.18, 14.88, 15.5, 14.63, 15.85, 14.41, 16.23, 14.24, 16.64, 14.11, 17.06, 14.03, 17.5, 14.0, 17.94,
    14.03, 18.36, 14.11, 18.77, 14.24, 19.15, 14.41, 19.5, 14.63, 19.82, 14.88, 20.12, 15.18, 20.37, 15.5, 20.59, 15.85, 20.76, 16.23, 20.89,
    16.64, 20.97, 17.06, 21.0, 17.5, 21.0, 17.5, 3.0, 34.0, 5.0, 3.0, 19.0, 3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56,
    3.75, 20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46,
    20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0,
    5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54, 3.05, 5.0, 3.0, 5.0, 3.0, 2.0, 21.0, 9.0,
    3.0, 9.0, 2.0, 21.0, 15.0, 3.0, 15.0, 2.0, 46.0, 18.0, 12.0, 17.97, 12.44, 17.87, 12.87, 17.72, 13.26, 17.52, 13.63, 17.26,
    13.97, 16.97, 14.26, 16.63, 14.52, 16.26, 14.72, 15.87, 14.87, 15.44, 14.97, 15.0, 15.0, 14.56, 14.97, 14.13, 14.87, 13.74, 14.72, 13.37,
    14.52, 13.03, 14.26, 12.74, 13.97, 12.48, 13.63, 12.28, 13.26, 12.13, 12.87, 12.03, 12.44, 12.0, 12.0, 12.03, 11.56, 12.13, 11.13, 12.28,
    10.74, 12.48, 10.37, 12.74, 10.03, 13.03, 9.74, 13.37, 9.48, 13.74, 9.28, 14.13, 9.13, 14.56, 9.03, 15.0, 9.0, 15.44, 9.03, 15.87,
    9.13, 16.26, 9.28, 16.63, 9.48, 16.97, 9.74, 17.26, 10.03, 17.52, 10.37, 17.72, 10.74, 17.87, 11.13, 17.97, 11.56, 18.0, 12.0, 18.0,
    12.0, 102.0, 9.0, 5.0, 15.0, 5.0, 15.48, 5.02, 15.95, 5.06, 16.41, 5.14, 16.86, 5.25, 17.3, 5.39, 17.73, 5.55, 18.14, 5.74,
    18.53, 5.96, 18.91, 6.2, 19.28, 6.46, 19.62, 6.74, 19.95, 7.05, 20.26, 7.38, 20.54, 7.72, 20.8, 8.09, 21.04, 8.47, 21.26, 8.86,
    21.45, 9.27, 21.61, 9.7, 21.75, 10.14, 21.86, 10.59, 21.94, 11.05, 21.98, 11.52, 22.0, 12.0, 22.0, 12.0, 21.98, 12.48, 21.94, 12.95,
    21.86, 13.41, 21.75, 13.86, 21.61, 14.3, 21.45, 14.73, 21.26, 15.14, 21.04, 15.53, 20.8, 15.91, 20.54, 16.28, 20.26, 16.62, 19.95, 16.95,
    19.62, 17.26, 19.28, 17.54, 18.91, 17.8, 18.53, 18.04, 18.14, 18.26, 17.73, 18.45, 17.3, 18.61, 16.86, 18.75, 16.41, 18.86, 15.95, 18.94,
    15.48, 18.98, 15.0, 19.0, 9.0, 19.0, 8.52, 18.98, 8.05, 18.94, 7.59, 18.86, 7.14, 18.75, 6.7, 18.61, 6.27, 18.45, 5.86, 18.26,
    5.47, 18.04, 5.09, 17.8, 4.72, 17.54, 4.38, 17.26, 4.05, 16.95, 3.74, 16.62, 3.46, 16.28, 3.2, 15.91, 2.96, 15.53, 2.74, 15.14,
    2.55, 14.73, 2.39, 14.3, 2.25, 13.86, 2.14, 13.41, 2.06, 12.95, 2.02, 12.48, 2.0, 12.0, 2.0, 12.0, 2.02, 11.52, 2.06, 11.05,
    2.14, 10.59, 2.25, 10.14, 2.39, 9.7, 2.55, 9.27, 2.74, 8.86, 2.96, 8.47, 3.2, 8.09, 3.46, 7.72, 3.74, 7.38, 4.05, 7.05,
    4.38, 6.74, 4.72, 6.46, 5.09, 6.2, 5.47, 5.96, 5.86, 5.74, 6.27, 5.55, 6.7, 5.39, 7.14, 5.25, 7.59, 5.14, 8.05, 5.06,
    8.52, 5.02, 9.0, 5.0, 9.0, 5.0, 2.0, 34.0, 5.0, 3.0, 19.0, 3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75,
    20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95,
    19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 5.0,
    3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54, 3.05, 5.0, 3.0, 5.0, 3.0, 3.0, 16.0, 9.0, 10.5,
    14.5, 8.0, 12.0, 5.0, 2.0, 13.0, 5.0, 21.0, 5.0, 2.0, 13.0, 12.0, 21.0, 12.0, 2.0, 13.0, 19.0, 21.0, 19.0, 3.0,
    3.0, 17.0, 5.0, 19.0, 9.0, 15.0, 3.0, 3.0, 7.0, 5.0, 9.0, 9.0, 5.0, 9.0, 2.0, 10.0, 8.0, 14.0, 8.0, 2.0,
    12.0, 21.0, 12.0, 12.0, 2.0, 12.0, 8.0, 12.0, 3.0, 2.0, 17.0, 16.0, 21.0, 16.0, 2.0, 19.0, 12.0, 19.0, 3.0, 2.0,
    19.0, 21.0, 19.0, 16.0, 2.0, 3.0, 14.0, 7.0, 14.0, 2.0, 5.0, 10.0, 5.0, 3.0, 2.0, 5.0, 21.0, 5.0, 14.0, 3.0,
    34.0, 5.0, 3.0, 19.0, 3.0, 19.46, 3.05, 19.88, 3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0,
    19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25, 20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12,
    20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05, 19.46, 3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75,
    3.44, 4.12, 3.2, 4.54, 3.05, 5.0, 3.0, 5.0, 3.0, 2.0, 9.0, 3.0, 9.0, 21.0, 2.0, 15.0, 3.0, 15.0, 21.0, 4.0,
    2.0, 4.0, 9.0, 20.0, 9.0, 2.0, 4.0, 15.0, 20.0, 15.0, 2.0, 10.0, 3.0, 8.0, 21.0, 2.0, 16.0, 3.0, 14.0, 21.0,
    5.0, 35.0, 6.0, 22.0, 5.54, 21.95, 5.12, 21.8, 4.75, 21.56, 4.44, 21.25, 4.2, 20.88, 4.05, 20.46, 4.0, 20.0, 4.0, 4.0,
    4.05, 3.54, 4.2, 3.12, 4.44, 2.75, 4.75, 2.44, 5.12, 2.2, 5.54, 2.05, 6.0, 2.0, 14.0, 2.0, 14.47, 2.05, 14.92, 2.18,
    15.34, 2.41, 15.7, 2.71, 19.29, 6.29, 19.59, 6.66, 19.82, 7.08, 19.95, 7.53, 20.0, 8.0, 20.0, 20.0, 19.95, 20.46, 19.8, 20.88,
    19.56, 21.25, 19.25, 21.56, 18.88, 21.8, 18.46, 21.95, 18.0, 22.0, 6.0, 22.0, 7.0, 14.0, 2.0, 14.0, 7.0, 14.08, 7.39, 14.29,
    7.71, 14.61, 7.92, 15.0, 8.0, 20.0, 8.0, 2.0, 10.0, 9.0, 8.0, 9.0, 2.0, 16.0, 13.0, 8.0, 13.0, 2.0, 16.0, 17.0,
    8.0, 17.0, 2.0, 3.0, 7.0, 15.0, 12.0, 20.0, 17.0, 15.0, 3.0, 7.0, 9.0, 12.0, 4.0, 17.0, 9.0, 5.0, 2.0, 14.0,
    4.1, 12.0, 6.0, 2.0, 5.1, 8.0, 2.2, 7.2, 2.0, 6.0, 12.0, 4.1, 14.0, 2.0, 7.2, 2.2, 8.0, 5.1, 26.0, 9.04,
    9.69, 9.0, 9.5, 9.03, 9.31, 9.14, 9.14, 9.31, 9.03, 9.5, 9.0, 9.69, 9.04, 20.69, 13.54, 20.86, 13.66, 20.97, 13.83, 21.0,
    14.04, 20.94, 14.24, 20.81, 14.4, 20.62, 14.48, 16.27, 15.53, 15.93, 15.68, 15.68, 15.93, 15.53, 16.27, 14.49, 20.62, 14.4, 20.81, 14.24,
    20.94, 14.04, 21.0, 13.83, 20.97, 13.65, 20.86, 13.54, 20.69, 9.04, 9.69, 2.0, 34.0, 5.0, 3.0, 19.0, 3.0, 19.46, 3.05, 19.88,
    3.2, 20.25, 3.44, 20.56, 3.75, 20.8, 4.12, 20.95, 4.54, 21.0, 5.0, 21.0, 19.0, 20.95, 19.46, 20.8, 19.88, 20.56, 20.25, 20.25,
    20.56, 19.88, 20.8, 19.46, 20.95, 19.0, 21.0, 5.0, 21.0, 4.54, 20.95, 4.12, 20.8, 3.75, 20.56, 3.44, 20.25, 3.2, 19.88, 3.05,
    19.46, 3.0, 19.0, 3.0, 5.0, 3.05, 4.54, 3.2, 4.12, 3.44, 3.75, 3.75, 3.44, 4.12, 3.2, 4.54, 3.05, 5.0, 3.0, 5.0,
    3.0, 2.0, 3.0, 9.0, 21.0, 9.0, 5.0, 2.0, 8.0, 5.0, 21.0, 5.0, 2.0, 13.0, 12.0, 21.0, 12.0, 2.0, 13.0, 19.0,
    21.0, 19.0, 9.0, 3.0, 10.0, 3.05, 10.46, 3.2, 10.88, 3.44, 11.25, 3.75, 11.56, 4.12, 11.8, 4.54, 11.95, 5.0, 12.0, 8.0,
    12.0, 10.0, 3.0, 5.0, 3.0, 17.0, 3.05, 17.46, 3.2, 17.88, 3.44, 18.25, 3.75, 18.56, 4.12, 18.8, 4.54, 18.95, 5.0, 19.0,
    8.0, 19.0, 5.0, 17.0, 12.0, 20.0, 11.0, 20.0, 10.54, 19.95, 10.12, 19.8, 9.75, 19.56, 9.44, 19.25, 9.2, 18.88, 9.05, 18.46,
    9.0, 18.0, 8.95, 18.46, 8.8, 18.88, 8.56, 19.25, 8.25, 19.56, 7.88, 19.8, 7.46, 19.95, 7.0, 20.0, 6.0, 20.0, 18.0, 13.0,
    8.0, 20.0, 8.0, 20.46, 8.05, 20.88, 8.2, 21.25, 8.44, 21.56, 8.75, 21.8, 9.12, 21.95, 9.54, 22.0, 10.0, 22.0, 14.0, 21.95,
    14.46, 21.8, 14.88, 21.56, 15.25, 21.25, 15.56, 20.88, 15.8, 20.46, 15.95, 20.0, 16.0, 13.0, 16.0, 18.0, 5.0, 16.0, 4.0, 16.0,
    3.54, 15.95, 3.12, 15.8, 2.75, 15.56, 2.44, 15.25, 2.2, 14.88, 2.05, 14.46, 2.0, 14.0, 2.0, 10.0, 2.05, 9.54, 2.2, 9.12,
    2.44, 8.75, 2.75, 8.44, 3.12, 8.2, 3.54, 8.05, 4.0, 8.0, 5.0, 8.0, 17.0, 6.0, 4.0, 7.0, 4.0, 7.46, 4.05, 7.88,
    4.2, 8.25, 4.44, 8.56, 4.75, 8.8, 5.12, 8.95, 5.54, 9.0, 6.0, 9.05, 5.54, 9.2, 5.12, 9.44, 4.75, 9.75, 4.44, 10.12,
    4.2, 10.54, 4.05, 11.0, 4.0, 12.0, 4.0, 2.0, 9.0, 6.0, 9.0, 18.0, 2.0, 98.0, 22.0, 12.0, 21.98, 12.68, 21.91, 13.36,
    21.8, 14.02, 21.64, 14.66, 21.45, 15.28, 21.21, 15.89, 20.94, 16.48, 20.63, 17.05, 20.29, 17.59, 19.92, 18.11, 19.51, 18.6, 19.07, 19.07,
    18.6, 19.51, 18.11, 19.92, 17.59, 20.29, 17.05, 20.63, 16.48, 20.94, 15.89, 21.21, 15.28, 21.45, 14.66, 21.64, 14.02, 21.8, 13.36, 21.91,
    12.68, 21.98, 12.0, 22.0, 11.32, 21.98, 10.64, 21.91, 9.98, 21.8, 9.34, 21.64, 8.72, 21.45, 8.11, 21.21, 7.52, 20.94, 6.95, 20.63,
    6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93, 19.07, 4.49, 18.6, 4.08, 18.11, 3.71, 17.59, 3.37, 17.05, 3.06, 16.48, 2.79, 15.89,
    2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09, 13.36, 2.02, 12.68, 2.0, 12.0, 2.02, 11.32, 2.09, 10.64, 2.2, 9.98, 2.36, 9.34,
    2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37, 6.95, 3.71, 6.41, 4.08, 5.89, 4.49, 5.4, 4.93, 4.93, 5.4, 4.49, 5.89, 4.08,
    6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11, 2.79, 8.72, 2.55, 9.34, 2.36, 9.98, 2.2, 10.64, 2.09, 11.32, 2.02, 12.0, 2.0,
    12.68, 2.02, 13.36, 2.09, 14.02, 2.2, 14.66, 2.36, 15.28, 2.55, 15.89, 2.79, 16.48, 3.06, 17.05, 3.37, 17.59, 3.71, 18.11, 4.08,
    18.6, 4.49, 19.07, 4.93, 19.51, 5.4, 19.92, 5.89, 20.29, 6.41, 20.63, 6.95, 20.94, 7.52, 21.21, 8.11, 21.45, 8.72, 21.64, 9.34,
    21.8, 9.98, 21.91, 10.64, 21.98, 11.32, 22.0, 12.0, 22.0, 12.0, 3.0, 16.0, 9.0, 10.5, 14.5, 8.0, 12.0, 3.0, 98.0, 22.0,
    12.0, 21.98, 12.68, 21.91, 13.36, 21.8, 14.02, 21.64, 14.66, 21.45, 15.28, 21.21, 15.89, 20.94, 16.48, 20.63, 17.05, 20.29, 17.59, 19.92,
    18.11, 19.51, 18.6, 19.07, 19.07, 18.6, 19.51, 18.11, 19.92, 17.59, 20.29, 17.05, 20.63, 16.48, 20.94, 15.89, 21.21, 15.28, 21.45, 14.66,
    21.64, 14.02, 21.8, 13.36, 21.91, 12.68, 21.98, 12.0, 22.0, 11.32, 21.98, 10.64, 21.91, 9.98, 21.8, 9.34, 21.64, 8.72, 21.45, 8.11,
    21.21, 7.52, 20.94, 6.95, 20.63, 6.41, 20.29, 5.89, 19.92, 5.4, 19.51, 4.93, 19.07, 4.49, 18.6, 4.08, 18.11, 3.71, 17.59, 3.37,
    17.05, 3.06, 16.48, 2.79, 15.89, 2.55, 15.28, 2.36, 14.66, 2.2, 14.02, 2.09, 13.36, 2.02, 12.68, 2.0, 12.0, 2.02, 11.32, 2.09,
    10.64, 2.2, 9.98, 2.36, 9.34, 2.55, 8.72, 2.79, 8.11, 3.06, 7.52, 3.37, 6.95, 3.71, 6.41, 4.08, 5.89, 4.49, 5.4, 4.93,
    4.93, 5.4, 4.49, 5.89, 4.08, 6.41, 3.71, 6.95, 3.37, 7.52, 3.06, 8.11, 2.79, 8.72, 2.55, 9.34, 2.36, 9.98, 2.2, 10.64,
    2.09, 11.32, 2.02, 12.0, 2.0, 12.68, 2.02, 13.36, 2.09, 14.02, 2.2, 14.66, 2.36, 15.28, 2.55, 15.89, 2.79, 16.48, 3.06, 17.05,
    3.37, 17.59, 3.71, 18.11, 4.08, 18.6, 4.49, 19.07, 4.93, 19.51, 5.4, 19.92, 5.89, 20.29, 6.41, 20.63, 6.95, 20.94, 7.52, 21.21,
    8.11, 21.45, 8.72, 21.64, 9.34, 21.8, 9.98, 21.91, 10.64, 21.98, 11.32, 22.0, 12.0, 22.0, 12.0, 2.0, 15.0, 9.0, 9.0, 15.0,
    2.0, 9.0, 9.0, 15.0, 15.0, 9.0, 3.0, 5.8, 11.3, 2.0, 22.0, 12.7, 18.21, 2.0, 4.0, 3.0, 4.01, 3.0, 2.0, 22.0,
    8.0, 22.01, 8.0, 2.0, 15.0, 2.0, 15.01, 2.0, 2.0, 22.0, 20.0, 22.01, 20.0, 25.0, 22.0, 2.0, 19.76, 2.75, 19.34, 2.93,
    18.96, 3.16, 18.63, 3.45, 18.34, 3.78, 18.11, 4.15, 17.94, 4.55, 17.83, 4.97, 17.78, 5.42, 17.8, 5.87, 17.79, 6.29, 17.66, 6.68,
    17.44, 7.01, 17.14, 7.27, 16.77, 7.44, 16.35, 7.5, 15.97, 7.5, 15.55, 7.55, 15.17, 7.69, 14.83, 7.91, 14.55, 8.19, 14.34, 8.54,
    14.21, 8.94, 14.0, 10.0, 14.0, 22.0, 13.0, 21.18, 12.67, 20.75, 12.57, 20.32, 12.6, 19.93, 12.76, 19.59, 13.01, 19.34, 13.36, 19.2,
    13.78, 19.08, 14.18, 18.85, 14.51, 18.55, 14.77, 18.18, 14.94, 17.77, 15.0, 17.0, 15.0, 14.0, 11.0, 2.0, 11.33, 2.82, 11.43, 3.25,
    11.4, 3.68, 11.24, 4.07, 10.99, 4.41, 10.64, 4.66, 10.22, 4.8, 9.82, 4.92, 9.49, 5.14, 9.23, 5.45, 9.06, 5.82, 9.0, 6.23,
    9.0, 7.0, 54.0, 11.0, 13.0, 11.43, 13.45, 11.81, 13.91, 12.16, 14.36, 12.47, 14.82, 12.73, 15.27, 12.94, 15.7, 13.11, 16.12, 13.23,
    16.52, 13.29, 16.88, 13.31, 17.22, 13.26, 17.52, 13.16, 17.78, 13.0, 18.0, 12.78, 18.16, 12.52, 18.26, 12.22, 18.31, 11.88, 18.29, 11.52,
    18.23, 11.12, 18.11, 10.7, 17.94, 10.27, 17.73, 9.82, 17.47, 9.36, 17.16, 8.91, 16.81, 8.45, 16.43, 8.0, 16.0, 7.57, 15.55, 7.19,
    15.09, 6.84, 14.64, 6.53, 14.18, 6.27, 13.73, 6.06, 13.3, 5.89, 12.88, 5.77, 12.48, 5.71, 12.12, 5.69, 11.78, 5.74, 11.48, 5.84,
    11.22, 6.0, 11.0, 6.22, 10.84, 6.48, 10.74, 6.78, 10.69, 7.12, 10.71, 7.48, 10.77, 7.88, 10.89, 8.3, 11.06, 8.73, 11.27, 9.18,
    11.53, 9.64, 11.84, 10.09, 12.19, 10.55, 12.57, 11.0, 13.0, 11.0, 13.0, 4.0, 57.0, 11.02, 2.81, 11.2, 2.39, 11.55, 2.1, 12.0,
    2.0, 12.45, 2.1, 12.8, 2.39, 12.98, 2.81, 14.04, 8.37, 14.15, 8.76, 14.34, 9.11, 14.59, 9.41, 14.89, 9.66, 15.24, 9.85, 15.63,
    9.96, 21.19, 11.02, 21.61, 11.2, 21.9, 11.55, 22.0, 12.0, 21.9, 12.45, 21.61, 12.8, 21.19, 12.98, 15.63, 14.04, 15.24, 14.15, 14.89,
    14.34, 14.59, 14.59, 14.34, 14.89, 14.15, 15.24, 14.04, 15.63, 12.98, 21.19, 12.8, 21.61, 12.45, 21.9, 12.0, 22.0, 11.55, 21.9, 11.2,
    21.61, 11.02, 21.19, 9.96, 15.63, 9.85, 15.24, 9.66, 14.89, 9.41, 14.59, 9.11, 14.34, 8.76, 14.15, 8.37, 14.04, 2.81, 12.98, 2.39,
    12.8, 2.1, 12.45, 2.0, 12.0, 2.1, 11.55, 2.39, 11.2, 2.81, 11.02, 8.37, 9.96, 8.76, 9.85, 9.11, 9.66, 9.41, 9.41, 9.66,
    9.11, 9.85, 8.76, 9.96, 8.37, 11.02, 2.81, 2.0, 20.0, 2.0, 20.0, 6.0, 2.0, 22.0, 4.0, 18.0, 4.0, 30.0, 6.0, 20.0,
    5.95, 20.46, 5.8, 20.88, 5.56, 21.25, 5.25, 21.56, 4.88, 21.8, 4.46, 21.95, 4.0, 22.0, 3.54, 21.95, 3.12, 21.8, 2.75, 21.56,
    2.44, 21.25, 2.2, 20.88, 2.05, 20.46, 2.0, 20.0, 2.05, 19.54, 2.2, 19.12, 2.44, 18.75, 2.75, 18.44, 3.12, 18.2, 3.54, 18.05,
    4.0, 18.0, 4.46, 18.05, 4.88, 18.2, 5.25, 18.44, 5.56, 18.75, 5.8, 19.12, 5.95, 19.54, 6.0, 20.0, 6.0, 20.0, 2.0, 3.0,
    12.0, 19.0, 5.0, 12.0, 12.0, 5.0, 2.0, 19.0, 12.0, 5.0, 12.0, 2.0, 2.0, 5.0, 12.0, 19.0, 12.0, 3.0, 12.0, 5.0,
    19.0, 12.0, 12.0, 19.0, 2.0, 3.0, 5.0, 12.0, 12.0, 5.0, 19.0, 12.0, 2.0, 12.0, 19.0, 12.0, 5.0, 2.0, 2.0, 12.0,
    5.0, 12.0, 19.0, 3.0, 19.0, 12.0, 12.0, 19.0, 5.0, 12.0, 3.0, 18.0, 13.0, 12.0, 12.92, 12.39, 12.71, 12.71, 12.39, 12.92,
    12.0, 13.0, 11.61, 12.92, 11.29, 12.71, 11.08, 12.39, 11.0, 12.0, 11.08, 11.61, 11.29, 11.29, 11.61, 11.08, 12.0, 11.0, 12.39, 11.08,
    12.71, 11.29, 12.92, 11.61, 13.0, 12.0, 13.0, 12.0, 18.0, 20.0, 12.0, 19.92, 12.39, 19.71, 12.71, 19.39, 12.92, 19.0, 13.0, 18.61,
    12.92, 18.29, 12.71, 18.08, 12.39, 18.0, 12.0, 18.08, 11.61, 18.29, 11.29, 18.61, 11.08, 19.0, 11.0, 19.39, 11.08, 19.71, 11.29, 19.92,
    11.61, 20.0, 12.0, 20.0, 12.0, 18.0, 6.0, 12.0, 5.92, 12.39, 5.71, 12.71, 5.39, 12.92, 5.0, 13.0, 4.61, 12.92, 4.29, 12.71,
    4.08, 12.39, 4.0, 12.0, 4.08, 11.61, 4.29, 11.29, 4.61, 11.08, 5.0, 11.0, 5.39, 11.08, 5.71, 11.29, 5.92, 11.61, 6.0, 12.0,
    6.0, 12.0, 4.0, 23.0, 12.0, 15.0, 12.0, 20.0, 12.09, 19.98, 12.32, 19.93, 12.68, 19.84, 13.13, 19.71, 13.64, 19.54, 14.17, 19.33,
    14.71, 19.07, 15.21, 18.76, 15.65, 18.41, 16.0, 18.0, 16.24, 17.52, 16.39, 16.97, 16.47, 16.39, 16.48, 15.78, 16.44, 15.18, 16.36, 14.61,
    16.27, 14.09, 16.17, 13.65, 16.09, 13.3, 16.02, 13.08, 16.0, 13.0, 39.0, 4.5, 16.5, 4.15, 16.86, 3.83, 17.31, 3.55, 17.81, 3.31,
    18.36, 3.11, 18.92, 2.94, 19.47, 2.8, 20.0, 2.69, 20.48, 2.6, 20.9, 2.54, 21.22, 2.51, 21.43, 2.5, 21.5, 2.57, 21.49, 2.78,
    21.46, 3.1, 21.4, 3.52, 21.31, 4.0, 21.2, 4.53, 21.06, 5.08, 20.89, 5.64, 20.69, 6.19, 20.45, 6.69, 20.17, 7.14, 19.85, 7.5,
    19.5, 7.76, 19.12, 7.93, 18.69, 8.01, 18.25, 8.0, 17.8, 7.9, 17.36, 7.7, 16.95, 7.41, 16.59, 7.04, 16.3, 6.63, 16.11, 6.2,
    16.01, 5.75, 15.99, 5.31, 16.07, 4.89, 16.24, 4.5, 16.5, 68.0, 9.0, 12.0, 9.18, 11.54, 9.37, 11.09, 9.58, 10.64, 9.79, 10.2,
    10.01, 9.76, 10.25, 9.32, 10.49, 8.89, 10.74, 8.47, 11.0, 8.05, 11.31, 7.59, 11.63, 7.14, 11.97, 6.7, 12.33, 6.29, 12.7, 5.89,
    13.09, 5.5, 13.49, 5.14, 13.91, 4.79, 14.34, 4.46, 14.79, 4.15, 15.25, 3.86, 15.71, 3.59, 16.19, 3.34, 16.68, 3.11, 17.18, 2.9,
    17.69, 2.71, 18.21, 2.55, 18.73, 2.4, 19.26, 2.28, 19.8, 2.18, 20.34, 2.1, 20.89, 2.04, 21.44, 2.01, 22.0, 2.0, 22.0, 2.35,
    21.98, 2.72, 21.96, 3.11, 21.92, 3.52, 21.87, 3.94, 21.8, 4.37, 21.71, 4.82, 21.6, 5.28, 21.48, 5.75, 21.33, 6.23, 21.16, 6.72,
    20.96, 7.21, 20.73, 7.7, 20.48, 8.2, 20.19, 8.7, 19.88, 9.2, 19.52, 9.69, 19.14, 10.19, 18.72, 10.68, 18.26, 11.16, 17.76, 11.63,
    17.21, 12.1, 16.63, 12.56, 16.0, 13.0, 15.58, 13.26, 15.15, 13.51, 14.71, 13.75, 14.27, 13.99, 13.83, 14.21, 13.38, 14.42, 12.92, 14.63,
    12.46, 14.82, 12.0, 15.0, 9.0, 12.0, 24.0, 9.0, 12.0, 4.0, 12.0, 4.02, 11.91, 4.07, 11.68, 4.16, 11.32, 4.29, 10.87, 4.46,
    10.36, 4.67, 9.83, 4.93, 9.29, 5.24, 8.79, 5.59, 8.35, 6.0, 8.0, 6.44, 7.77, 6.93, 7.63, 7.47, 7.55, 8.02, 7.53, 8.57,
    7.56, 9.11, 7.62, 9.61, 7.7, 10.06, 7.8, 10.45, 7.89, 10.74, 7.97, 10.93, 8.03, 11.0, 8.05, 2.0, 34.0, 10.03, 4.29, 9.64,
    4.11, 9.23, 4.01, 8.82, 4.01, 8.41, 4.09, 8.02, 4.26, 7.67, 4.51, 7.39, 4.82, 7.18, 5.18, 7.05, 5.58, 7.0, 6.0, 7.0,
    18.0, 7.05, 18.42, 7.18, 18.82, 7.39, 19.18, 7.67, 19.49, 8.02, 19.74, 8.41, 19.91, 8.82, 19.99, 9.23, 19.99, 9.64, 19.89, 10.03,
    19.71, 20.03, 13.72, 20.36, 13.47, 20.63, 13.16, 20.83, 12.81, 20.96, 12.42, 21.0, 12.0, 20.96, 11.59, 20.83, 11.2, 20.63, 10.84, 20.36,
    10.54, 20.03, 10.29, 10.03, 4.29, 2.0, 3.0, 4.0, 3.0, 20.0, 2.0, 31.0, 12.0, 6.0, 11.94, 5.53, 11.78, 5.09, 11.52, 4.7,
    11.18, 4.39, 10.77, 4.15, 10.31, 4.02, 9.84, 4.01, 9.38, 4.1, 8.96, 4.29, 8.59, 4.59, 2.59, 10.59, 2.3, 10.95, 2.11, 11.35,
    2.01, 11.78, 2.01, 12.22, 2.11, 12.65, 2.3, 13.05, 2.59, 13.41, 8.59, 19.41, 8.96, 19.71, 9.38, 19.9, 9.84, 19.99, 10.31, 19.98,
    10.77, 19.85, 11.18, 19.61, 11.52, 19.3, 11.78, 18.91, 11.94, 18.47, 12.0, 18.0, 12.0, 6.0, 31.0, 22.0, 6.0, 21.94, 5.53, 21.78,
    5.09, 21.52, 4.7, 21.18, 4.39, 20.77, 4.15, 20.31, 4.02, 19.84, 4.01, 19.38, 4.1, 18.96, 4.29, 18.59, 4.59, 12.59, 10.59, 12.3,
    10.95, 12.11, 11.35, 12.01, 11.78, 12.01, 12.22, 12.11, 12.65, 12.3, 13.05, 12.59, 13.41, 18.59, 19.41, 18.96, 19.71, 19.38, 19.9, 19.84,
    19.99, 20.31, 19.98, 20.77, 19.85, 21.18, 19.61, 21.52, 19.3, 21.78, 18.91, 21.94, 18.47, 22.0, 18.0, 22.0, 6.0, 4.0, 11.0, 10.27,
    21.0, 10.52, 21.34, 10.83, 21.62, 11.18, 21.83, 11.58, 21.96, 12.0, 22.0, 12.42, 21.96, 12.82, 21.83, 13.17, 21.62, 13.48, 21.34, 13.73,
    21.0, 15.0, 22.0, 8.0, 21.99, 7.51, 21.95, 7.03, 21.89, 6.56, 21.81, 6.1, 21.71, 5.65, 21.59, 5.21, 21.45, 4.77, 21.29, 4.35,
    21.11, 3.94, 20.92, 3.53, 20.71, 3.13, 20.49, 2.75, 20.25, 2.37, 20.0, 2.0, 90.0, 3.26, 15.32, 3.06, 15.65, 3.0, 16.03, 3.09,
    16.4, 3.31, 16.72, 3.62, 16.93, 4.0, 17.0, 20.0, 17.0, 20.38, 16.93, 20.69, 16.72, 20.91, 16.41, 21.0, 16.03, 20.94, 15.66, 20.74,
    15.33, 20.5, 15.08, 20.27, 14.84, 20.04, 14.58, 19.81, 14.31, 19.58, 14.02, 19.37, 13.71, 19.16, 13.38, 18.96, 13.03, 18.78, 12.64, 18.61,
    12.22, 18.46, 11.76, 18.33, 11.26, 18.21, 10.71, 18.12, 10.11, 18.06, 9.47, 18.01, 8.76, 18.0, 8.0, 17.98, 7.53, 17.93, 7.07, 17.84,
    6.62, 17.72, 6.19, 17.57, 5.77, 17.39, 5.36, 17.18, 4.97, 16.94, 4.6, 16.68, 4.25, 16.39, 3.92, 16.08, 3.61, 15.75, 3.32, 15.4,
    3.06, 15.03, 2.82, 14.64, 2.61, 14.23, 2.43, 13.81, 2.28, 13.38, 2.16, 12.93, 2.07, 12.47, 2.02, 12.0, 2.0, 11.53, 2.02, 11.07,
    2.07, 10.62, 2.16, 10.19, 2.28, 9.77, 2.43, 9.36, 2.61, 8.97, 2.82, 8.6, 3.06, 8.25, 3.32, 7.92, 3.61, 7.61, 3.92, 7.32,
    4.25, 7.06, 4.6, 6.82, 4.97, 6.61, 5.36, 6.43, 5.77, 6.28, 6.19, 6.16, 6.62, 6.07, 7.07, 6.02, 7.53, 6.0, 8.0, 5.99,
    8.76, 5.94, 9.47, 5.88, 10.11, 5.79, 10.71, 5.67, 11.26, 5.54, 11.76, 5.39, 12.22, 5.22, 12.64, 5.04, 13.03, 4.84, 13.38, 4.63,
    13.71, 4.42, 14.02, 4.19, 14.31, 3.96, 14.58, 3.73, 14.83, 3.5, 15.08, 3.26, 15.32, 15.0, 4.0, 2.0, 3.75, 2.37, 3.51, 2.75,
    3.29, 3.13, 3.08, 3.53, 2.89, 3.94, 2.71, 4.35, 2.55, 4.77, 2.41, 5.21, 2.29, 5.65, 2.19, 6.1, 2.11, 6.56, 2.05, 7.03,
    2.01, 7.51, 2.0, 8.0, 8.0, 25.0, 19.07, 4.93, 18.66, 4.54, 18.23, 4.18, 17.79, 3.85, 17.34, 3.54, 16.87, 3.26, 16.38, 3.01,
    15.89, 2.79, 15.39, 2.59, 14.87, 2.42, 14.35, 2.28, 13.83, 2.17, 13.3, 2.08, 12.76, 2.03, 12.23, 2.0, 11.69, 2.0, 11.15, 2.03,
    10.61, 2.09, 10.08, 2.18, 9.55, 2.3, 9.02, 2.45, 8.5, 2.63, 7.99, 2.83, 7.48, 3.07, 6.99, 3.34, 2.0, 4.0, 6.0, 4.01,
    6.0, 73.0, 2.29, 9.62, 2.18, 10.15, 2.09, 10.67, 2.03, 11.2, 2.0, 11.72, 2.0, 12.24, 2.03, 12.76, 2.08, 13.28, 2.16, 13.79,
    2.27, 14.3, 2.4, 14.79, 2.55, 15.28, 2.73, 15.76, 2.94, 16.24, 3.17, 16.7, 3.42, 17.14, 3.7, 17.58, 4.0, 18.0, 4.32, 18.41,
    4.66, 18.8, 5.03, 19.17, 5.41, 19.53, 5.82, 19.87, 6.25, 20.18, 6.7, 20.48, 7.16, 20.75, 7.63, 21.0, 8.11, 21.22, 8.6, 21.41,
    9.1, 21.57, 9.6, 21.71, 10.1, 21.82, 10.61, 21.91, 11.13, 21.97, 11.64, 22.0, 12.15, 22.0, 12.67, 21.98, 13.18, 21.94, 13.69, 21.86,
    14.19, 21.76, 14.69, 21.64, 15.19, 21.48, 15.67, 21.31, 16.15, 21.1, 16.62, 20.87, 17.08, 20.62, 17.53, 20.34, 17.96, 20.03, 18.39, 19.7,
    18.79, 19.35, 19.17, 18.97, 19.53, 18.58, 19.87, 18.18, 20.18, 17.76, 20.47, 17.33, 20.73, 16.88, 20.97, 16.42, 21.19, 15.96, 21.38, 15.48,
    21.55, 14.99, 21.69, 14.5, 21.8, 14.0, 21.89, 13.49, 21.95, 12.98, 21.99, 12.47, 22.0, 11.95, 21.99, 11.43, 21.94, 10.91, 21.87, 10.39,
    21.77, 9.88, 21.65, 9.37, 21.49, 8.86, 21.31, 8.35, 43.0, 16.24, 7.76, 15.89, 7.44, 15.52, 7.15, 15.14, 6.89, 14.73, 6.66, 14.32,
    6.46, 13.89, 6.3, 13.45, 6.17, 13.0, 6.08, 12.54, 6.02, 12.08, 5.99, 11.62, 6.0, 11.15, 6.05, 10.69, 6.13, 10.23, 6.25, 9.79,
    6.41, 9.36, 6.6, 8.95, 6.82, 8.56, 7.07, 8.19, 7.34, 7.84, 7.65, 7.52, 7.98, 7.23, 8.33, 6.96, 8.71, 6.73, 9.1, 6.52,
    9.52, 6.34, 9.95, 6.2, 10.39, 6.09, 10.86, 6.02, 11.32, 5.99, 11.79, 5.99, 12.26, 6.03, 12.72, 6.1, 13.18, 6.21, 13.62, 6.35,
    14.06, 6.53, 14.49, 6.74, 14.9, 6.97, 15.29, 7.24, 15.67, 7.54, 16.03, 7.87, 16.36, 8.23, 16.67, 2.0, 12.0, 18.0, 12.01, 18.0,
    13.0, 17.99, 11.66, 18.0, 12.14, 17.97, 12.62, 17.9, 13.09, 17.8, 13.55, 17.66, 14.0, 17.49, 14.43, 17.28, 14.86, 17.04, 15.26, 16.77,
    15.65, 16.46, 16.01, 16.13, 16.35, 15.77, 16.67, 30.0, 14.0, 12.0, 13.95, 12.46, 13.8, 12.88, 13.56, 13.25, 13.25, 13.56, 12.88, 13.8,
    12.46, 13.95, 12.0, 14.0, 11.54, 13.95, 11.12, 13.8, 10.75, 13.56, 10.44, 13.25, 10.2, 12.88, 10.05, 12.46, 10.0, 12.0, 10.05, 11.54,
    10.2, 11.12, 10.44, 10.75, 10.75, 10.44, 11.12, 10.2, 11.54, 10.05, 12.0, 10.0, 12.46, 10.05, 12.88, 10.2, 13.25, 10.44, 13.56, 10.75,
    13.8, 11.12, 13.95, 11.54, 14.0, 12.0, 14.0, 12.0, 2.0, 13.41, 10.59, 19.07, 4.93, 1.0, 60.0, 6.0, 14.0, 7.5, 11.1, 7.74,
    10.74, 8.04, 10.43, 8.4, 10.2, 8.81, 10.06, 9.24, 10.0, 20.0, 10.0, 20.46, 10.05, 20.88, 10.2, 21.26, 10.45, 21.58, 10.77, 21.82,
    11.17, 21.96, 11.6, 22.0, 12.05, 21.94, 12.5, 20.4, 18.5, 20.24, 18.92, 20.0, 19.28, 19.68, 19.59, 19.31, 19.81, 18.9, 19.95, 18.45,
    20.0, 4.0, 20.0, 3.54, 19.95, 3.12, 19.8, 2.75, 19.56, 2.44, 19.25, 2.2, 18.88, 2.05, 18.46, 2.0, 18.0, 2.0, 5.0, 2.05,
    4.54, 2.2, 4.12, 2.44, 3.75, 2.75, 3.44, 3.12, 3.2, 3.54, 3.05, 4.0, 3.0, 7.9, 3.0, 8.3, 3.04, 8.68, 3.15, 9.03,
    3.34, 9.34, 3.59, 9.59, 3.9, 10.4, 5.1, 10.65, 5.41, 10.95, 5.66, 11.3, 5.84, 11.67, 5.96, 12.07, 6.0, 18.0, 6.0, 18.46,
    6.05, 18.88, 6.2, 19.25, 6.44, 19.56, 6.75, 19.8, 7.12, 19.95, 7.54, 20.0, 8.0, 20.0, 10.0, 4.0, 3.0, 21.0, 16.0, 17.0,
    20.0, 13.0, 16.0, 2.0, 17.0, 20.0, 17.0, 4.0, 3.0, 3.0, 8.0, 7.0, 4.0, 11.0, 8.0, 2.0, 7.0, 4.0, 7.0, 20.0,
    2.0, 2.0, 12.0, 14.0, 16.0, 10.0, 73.0, 3.34, 19.0, 3.05, 18.47, 2.8, 17.93, 2.59, 17.38, 2.4, 16.82, 2.26, 16.26, 2.14,
    15.69, 2.06, 15.12, 2.01, 14.54, 2.0, 13.97, 2.02, 13.4, 2.07, 12.83, 2.15, 12.26, 2.27, 11.7, 2.41, 11.15, 2.59, 10.61, 2.8,
    10.07, 3.04, 9.55, 3.31, 9.04, 3.62, 8.55, 3.95, 8.07, 4.31, 7.61, 4.7, 7.16, 5.12, 6.74, 5.57, 6.34, 6.04, 5.97, 6.53,
    5.62, 7.04, 5.32, 7.56, 5.04, 8.09, 4.8, 8.63, 4.58, 9.17, 4.41, 9.73, 4.26, 10.29, 4.15, 10.86, 4.06, 11.43, 4.02, 12.0,
    4.0, 12.57, 4.02, 13.14, 4.06, 13.71, 4.15, 14.27, 4.26, 14.83, 4.41, 15.37, 4.58, 15.91, 4.8, 16.44, 5.04, 16.96, 5.32, 17.47,
    5.62, 17.96, 5.97, 18.43, 6.34, 18.88, 6.74, 19.3, 7.16, 19.69, 7.61, 20.05, 8.07, 20.38, 8.55, 20.69, 9.04, 20.96, 9.55, 21.2,
    10.07, 21.41, 10.61, 21.59, 11.15, 21.73, 11.7, 21.85, 12.26, 21.93, 12.83, 21.98, 13.4, 22.0, 13.97, 21.99, 14.54, 21.94, 15.12, 21.86,
    15.69, 21.74, 16.26, 21.6, 16.82, 21.41, 17.38, 21.2, 17.93, 20.95, 18.47, 20.66, 19.0
};

int64 icon_index(const std::string& name) {
    for (int64 i = 0; i < ICON_COUNT; i += 1)
        if (ICON_NAMES[i] == name) return i;
    return -1;
}

// Draws the icon's strokes as lines, every frame. Only used while its tile is not built yet.
void icon_lines(int64 index, float64 cx, float64 cy, float64 size, color c) {
    float64 scale = size / 24.0, ox = cx - size * 0.5, oy = cy - size * 0.5;
    float64 weight = 2.0 * scale;
    if (weight < 1.0) weight = 1.0;
    int64 at = ICON_START[index];
    int64 strokes = static_cast<int64>(ICON_DATA[at]);
    at += 1;
    for (int64 s = 0; s < strokes; s += 1) {
        int64 count = static_cast<int64>(ICON_DATA[at]);
        at += 1;
        if (count < 0) { at += -count * 2; continue; }
        float64 lx = ICON_DATA[at] * scale, ly = ICON_DATA[at + 1] * scale;
        for (int64 i = 1; i < count; i += 1) {
            float64 x = ICON_DATA[at + i * 2] * scale, y = ICON_DATA[at + i * 2 + 1] * scale;
            if (i + 1 < count && fabs(x - lx) + fabs(y - ly) < 1.5) continue;  // too short to draw on its own
            line(vec2(ox + lx, oy + ly), vec2(ox + x, oy + y), c, weight);
            lx = x;
            ly = y;
        }
        at += count * 2;
    }
}

// The icon rasterized at px pixels square into a texture (coverage in every channel), built once and
// kept - the way Esia Cipher does it: a pixel's coverage comes from its distance to the strokes'
// center lines, which gives round caps and joins as Lucide's SVGs have them.
// The texture has three texels a pixel, each holding the coverage of a whole pixel centred on
// it: however the host samples it - nearest or linear, on the texel grid or half a pixel off -
// every pixel gets the coverage of a place within a third of a pixel of its own. (With one
// texel a pixel a nearest sampler half a pixel off picks either neighbour at random, and
// one pixel wide lines come out broken.)
// Returns the texture, 0 if it could not be made.
int64 icon_build(int64 index, int64 px, int64 fine) {
    float64 fk = static_cast<float64>(fine);
    float64 scale = static_cast<float64>(px) / 24.0, half = scale;  // Lucide strokes are 2 units wide
    int64 res = px * fine;
    std::vector<float64> cover;
    for (int64 i = 0; i < res * res; i += 1) cover.push_back(0.0);
    int64 at = ICON_START[index];
    int64 strokes = static_cast<int64>(ICON_DATA[at]);
    at += 1;
    for (int64 s = 0; s < strokes; s += 1) {
        int64 count = static_cast<int64>(ICON_DATA[at]);
        at += 1;
        bool dot = count < 0;
        if (dot) count = -count;
        std::vector<float64> xs, ys;
        float64 reach = half;
        if (dot) {
            // a filled subpath: Lucide only uses these for small round dots
            float64 dot_x = 0.0, dot_y = 0.0;
            for (int64 i = 0; i < count; i += 1) { dot_x += ICON_DATA[at + i * 2]; dot_y += ICON_DATA[at + i * 2 + 1]; }
            dot_x = dot_x / static_cast<float64>(count) * scale;
            dot_y = dot_y / static_cast<float64>(count) * scale;
            reach = 0.0;
            for (int64 i = 0; i < count; i += 1) {
                float64 dx = ICON_DATA[at + i * 2] * scale - dot_x, dy = ICON_DATA[at + i * 2 + 1] * scale - dot_y;
                float64 d = sqrt(dx * dx + dy * dy);
                if (d > reach) reach = d;
            }
            reach += half;  // the dot is stroked too
            xs.push_back(dot_x); ys.push_back(dot_y);
            xs.push_back(dot_x); ys.push_back(dot_y);
        } else {
            // the strokes where Lucide puts them, as Cipher's tiles: no fitting to the pixel grid
            for (int64 i = 0; i < count; i += 1) {
                xs.push_back(ICON_DATA[at + i * 2] * scale);
                ys.push_back(ICON_DATA[at + i * 2 + 1] * scale);
            }
        }
        for (uint64 i = 0; i + 1 < xs.size(); i += 1) {
            float64 ax = xs[i], ay = ys[i], bx = xs[i + 1], by = ys[i + 1];
            int64 x0 = static_cast<int64>(floor(((ax < bx ? ax : bx) - reach - 1.0) * fk)), x1 = static_cast<int64>(floor(((ax > bx ? ax : bx) + reach + 1.0) * fk));
            int64 y0 = static_cast<int64>(floor(((ay < by ? ay : by) - reach - 1.0) * fk)), y1 = static_cast<int64>(floor(((ay > by ? ay : by) + reach + 1.0) * fk));
            if (x0 < 0) x0 = 0;
            if (y0 < 0) y0 = 0;
            if (x1 > res - 1) x1 = res - 1;
            if (y1 > res - 1) y1 = res - 1;
            float64 ex = bx - ax, ey = by - ay, len2 = ex * ex + ey * ey;
            for (int64 y = y0; y <= y1; y += 1) {
                for (int64 x = x0; x <= x1; x += 1) {
                    float64 qx = (static_cast<float64>(x) + 0.5) / fk - ax, qy = (static_cast<float64>(y) + 0.5) / fk - ay;
                    float64 t = len2 > 0.000001 ? clampf((qx * ex + qy * ey) / len2, 0.0, 1.0) : 0.0;
                    float64 dx = qx - ex * t, dy = qy - ey * t;
                    float64 c = clampf(reach + 0.5 - sqrt(dx * dx + dy * dy), 0.0, 1.0);
                    uint64 cell = static_cast<uint64>(y * res + x);
                    if (c > cover[cell]) cover[cell] = c;
                }
            }
        }
        at += count * 2;
    }
    std::vector<uint8> pixels;
    for (int64 i = 0; i < res * res; i += 1) {
        // coverage in all four channels: right whatever the channel order, and premultiplied
        uint8 v = static_cast<uint8>(cover[static_cast<uint64>(i)] * 255.0 + 0.5);
        pixels.push_back(v);
        pixels.push_back(v);
        pixels.push_back(v);
        pixels.push_back(v);
    }
    return render::create_texture(static_cast<uint32>(res), static_cast<uint32>(res), pixels);
}

// The icon's cached tile; 0 while this frame's build budget is used up or if the texture could
// not be made. (A handle is any other value: the host's are 64 bits wide and often negative.)
int64 icon_tile(int64 index, int64 px) {
    uint64 key = static_cast<uint64>(index) * 4096 + static_cast<uint64>(px);
    if (icon_tiles.count(key) != 0) return icon_tiles[key];
    if (icon_budget <= 0) return 0;
    icon_budget -= 1;
    int64 tile = icon_build(index, px, 3);
    icon_tiles[key] = tile;
    return tile;
}

// Icon `index` centred on (cx, cy), `size` pixels square, placed on whole pixels.
void icon_at(int64 index, float64 cx, float64 cy, float64 size, color c) {
    if (index < 0 || index >= ICON_COUNT) return;
    int64 px = static_cast<int64>(size + 0.5);
    if (px < 8) px = 8;
    if (px > 96) px = 96;
    int64 tile = icon_tile(index, px);
    if (tile == 0) return;  // next frame: lines now and the tile then would flicker
    float64 side = static_cast<float64>(px);
    render::draw_texture(tile, 0, vec2(floor(cx - side * 0.5 + 0.5), floor(cy - side * 0.5 + 0.5)), vec2(side, side), faded(c));
}

void icon(const std::string& name, float64 cx, float64 cy, float64 size, color c) {
    icon_at(icon_index(name), cx, cy, size, c);
}

// ----------------------------------------------------------------------------
// Inline items, buttons, choices (after Esia Cipher's Button / SameLine / Radio)
//
//   eui::button_kind("Save", eui::BTN_PRIMARY, "save");   // sized to its label
//   eui::same_line(8.0);                                  // the next item goes beside it
//   eui::button("Cancel");
//
// Inline items are as wide as their content. After row() they sit at the right
// of the row instead. "Label###id": the label may change, the id stays.
// ----------------------------------------------------------------------------

const uint64 SALT_POP = 0x3a91c5e27b40d6f3ULL, SALT_TOAST = 0x9c14e8a35d7260b9ULL, SALT_K = 0x52f7ab0193cc4e6dULL,
             SALT_W = 0xc6083d5fe1a2974bULL, SALT_HUE = 0x1be4d2976a3f85c7ULL, SALT_CLOSE = 0x7d20b64c8f15e3a1ULL,
             SALT_PREV = 0x2f6c91d4a8e3570bULL;

float64 next_w = 0.0;

void same_line(float64 gap) { same_pending = true; same_gap = gap; }
// Forces the width of the next inline item.
void next_width(float64 w) { next_w = w; }

void place(float64 w, float64 h, float64& x, float64& y) {
    if (row_pending) {
        row_pending = false;
        x = row_slot_x + row_slot_w - w;
        y = row_slot_cy - h * 0.5;
    } else if (same_pending) {
        x = last_x + last_w + same_gap;
        y = last_y + (last_h - h) * 0.5;
        if (y + h + theme.gap > cur_y) cur_y = y + h + theme.gap;
    } else {
        x = cur_x + 12.0;
        y = cur_y;
        cur_y += h + theme.gap;
    }
    same_pending = false;
    last_x = x; last_y = y; last_w = w; last_h = h;
}

// Row-aware slot for a control h high: the row's slot or, without a row, a label column on
// the left and the control in `share` of the width on the right.
void control_slot(const std::string& label_text, float64 h, float64 share, float64& x, float64& y, float64& w) {
    if (row_pending) { take_row(h, x, y, w); return; }
    float64 rx = cur_x, ry = cur_y, rw = cur_w, rh = h > 40.0 ? h : 40.0;
    cur_y += rh + 2.0;
    text_in_row(visible(label_text), rx + 12.0, ry, rh, theme.text);
    w = rw * share;
    x = rx + rw - 6.0 - w;
    y = ry + (rh - h) * 0.5;
}

color ink_a(float64 a) { return with_alpha(theme.text, a); }
float64 row_hx = 0, row_hy = 0, row_hw = 0, row_hh = 0;
int64 seq_count = 0;  // items without a label of their own, counted through the frame
uint64 kid(uint64 id, uint64 k) { return id ^ (k * GOLDEN); }

// The control of a row: 30 high, at the row's right, `width` wide (0: all the row gives, 42 % of it).
bool take_control(float64 width, float64& x, float64& y, float64& w, float64& h) {
    if (!row_pending) return false;
    row_pending = false;
    h = 30.0;
    w = width > 0.0 && width < row_slot_w ? width : row_slot_w;
    x = floor(row_slot_x + row_slot_w - w + 0.5);
    y = floor(row_slot_cy - 15.0 + 0.5);
    last_x = x; last_y = y; last_w = w; last_h = h;
    return true;
}

// Where a field goes: a row's control (a label makes the row), or without either a line of its own, 36 high.
// True in a row: its corners are the inner radius then.
bool field_slot(const std::string& label_text, float64 width, float64& x, float64& y, float64& w, float64& h) {
    if (!row_pending && visible(label_text).size() != 0) row(label_text, "");
    if (take_control(width, x, y, w, h)) { next_w = 0.0; return true; }
    h = 36.0;
    w = next_w > 0.0 ? next_w : cur_w - 12.0;
    next_w = 0.0;
    place(w, h, x, y);
    return false;
}

// Clips to a rectangle cut to the page; false (and nothing pushed) when nothing of it shows.
bool clip_begin(float64 x, float64 y, float64 w, float64 h, bool cut_to_page) {
    float64 top = y, bottom = y + h;
    if (cut_to_page) {
        if (top < clip_top) top = clip_top;
        if (bottom > clip_bottom) bottom = clip_bottom;
    }
    if (bottom <= top || w <= 0.0) return false;
    render::clip_push(vec2(x, top), vec2(w, bottom - top));
    return true;
}

Style style_grad(color a, color b, float64 angle) {
    Style st = style_solid(a, 0.0);
    st.fill_b = b;
    st.paint = 1;
    st.angle = angle;
    return st;
}

// A rectangle with a corner radius each (top left, top right, bottom right, bottom left).
void paint_piece(float64 x, float64 y, float64 w, float64 h, Style st, float64 tl, float64 tr, float64 br, float64 bl) {
    st.r_tl = tl; st.r_tr = tr; st.r_br = br; st.r_bl = bl;
    paint_rect(x, y, w, h, st);
}

float64 saved_alpha = 1.0;
// Widgets up to end_disabled() dim and ignore the mouse while `off` is true.
void begin_disabled(bool off) {
    saved_alpha = global_alpha;
    if (off) { disabled = true; global_alpha = global_alpha * 0.38; }
}
void end_disabled() { disabled = false; global_alpha = saved_alpha; }

void outline_w(float64 x, float64 y, float64 w, float64 h, color c, float64 rounding, float64 thickness) {
    render::draw_rect(vec2(x, y), vec2(w, h), faded(c), thickness, rounding, 15);
}

const int64 BTN_PRIMARY = 0, BTN_SECONDARY = 1, BTN_GHOST = 2, BTN_DANGER = 3, BTN_OUTLINE = 4;
const int64 NOTE_INFO = 0, NOTE_SUCCESS = 1, NOTE_WARNING = 2, NOTE_ERROR = 3;

color note_color(int64 kind) {
    if (kind == NOTE_SUCCESS) return theme.success;
    if (kind == NOTE_WARNING) return theme.warning;
    if (kind == NOTE_ERROR) return theme.danger;
    return theme.info;
}

color button_fill(int64 kind, float64 hover, float64 press) {
    if (kind == BTN_PRIMARY) return with_alpha(mix(theme.accent, theme.window_bg, 0.12 * hover + 0.10 * press), 1.0);
    if (kind == BTN_SECONDARY) return ink_a(0.045 + 0.045 * hover + 0.05 * press);
    if (kind == BTN_GHOST) return ink_a(0.065 * hover + 0.05 * press);
    if (kind == BTN_DANGER) return with_alpha(theme.danger, 0.13 + 0.08 * hover + 0.06 * press);
    return ink_a(0.045 * hover + 0.04 * press);
}

color button_ink(int64 kind) {
    if (kind == BTN_PRIMARY) return theme.accent_text;
    if (kind == BTN_DANGER) return theme.danger;
    return ink_a(0.92);
}

// A button of one of the BTN_ kinds, `height` high, with an optional icon before its label. Its
// width follows its label, and when its kind changes (a "Follow" that becomes "Following") the
// colors blend over. After row() it is the row's control.
bool button_ex(const std::string& label_text, int64 kind, const std::string& icon_name, float64 height) {
    uint64 id = widget_id(label_text);
    std::string s = visible(label_text);
    int64 ic = icon_name.size() != 0 ? icon_index(icon_name) : -1;
    float64 tw = spring_smooth(kid(id, 5), s.size() == 0 ? 0.0 : text_size(s).x);
    float64 iw = ic >= 0 ? 18.0 + (s.size() == 0 ? 0.0 : 8.0) : 0.0;
    float64 natural = floor(tw + iw + (s.size() == 0 ? 20.0 : 34.0) + 0.999);
    float64 x, y, w, h, radius = 6.0;
    if (!take_control(natural, x, y, w, h)) {
        w = next_w > 0.0 ? next_w : natural;
        h = height;
        place(w, h, x, y);
        radius = theme.rounding < h * 0.5 ? theme.rounding : h * 0.5;
    }
    next_w = 0.0;
    bool hot, held;
    bool clicked = click_behavior(id, x, y, w, h, hot, held);
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), press = spring_snappy(id ^ SALT_IND, held ? 1.0 : 0.0);

    int64 current = static_cast<int64>(sget(id ^ SALT_K, static_cast<float64>(kind)));
    int64 previous = static_cast<int64>(sget(id ^ SALT_PREV, static_cast<float64>(kind)));
    if (current != kind) {
        previous = current;
        sset(id ^ SALT_PREV, static_cast<float64>(previous));
        sset(id ^ SALT_K, static_cast<float64>(kind));
        spring_reset(id ^ SALT_SHOWN, 0.0);
    }
    float64 turn = clampf(spring_smooth(id ^ SALT_SHOWN, 1.0), 0.0, 1.0);
    color bg = button_fill(kind, hover, press), ink = button_ink(kind);
    float64 edge = kind == BTN_SECONDARY || kind == BTN_OUTLINE ? 1.0 : 0.0;
    if (turn < 0.995) {
        bg = mix(button_fill(previous, hover, press), bg, turn);
        ink = mix(button_ink(previous), ink, turn);
        edge = (previous == BTN_SECONDARY || previous == BTN_OUTLINE ? 1.0 : 0.0) * (1.0 - turn) + edge * turn;
    }
    float64 dx = w * 0.015 * press, dy = h * 0.015 * press;
    if (bg.a > 0) fill(x + dx, y + dy, w - dx * 2.0, h - dy * 2.0, bg, radius);
    if (edge > 0.004) outline(x + dx, y + dy, w - dx * 2.0, h - dy * 2.0, ink_a((0.13 + 0.10 * hover) * edge), radius);
    float64 tx = x + w * 0.5 - (tw + iw) * 0.5;
    if (ic >= 0) {
        icon_at(ic, tx + 9.0, y + h * 0.5, 18.0, ink);
        tx += iw;
    }
    if (s.size() != 0) {
        if (clip_begin(x + 4.0, y, w - 8.0, h, true)) {
            text_in_row(s, tx + (tw - text_size(s).x) * 0.5, y, h, ink);
            render::clip_pop();
        }
    }
    return clicked;
}

bool button_kind(const std::string& label_text, int64 kind, const std::string& icon_name) { return button_ex(label_text, kind, icon_name, 36.0); }
bool button(const std::string& label_text) { return button_ex(label_text, BTN_SECONDARY, "", 36.0); }
bool small_button(const std::string& label_text, int64 kind) { return button_ex(label_text, kind, "", 28.0); }

std::string tip_text = "";
float64 tip_x = 0, tip_y = 0, tip_wait = 0;
uint64 tip_id = 0, tip_seen = 0;

// Shows `s` under the rect once the pointer has rested on it for a moment (call while hovered).
void tooltip(uint64 id, const std::string& s, float64 x, float64 y, float64 w, float64 h) {
    if (tip_id != id) { tip_id = id; tip_wait = 0.0; }
    tip_seen = id;
    tip_text = s;
    tip_x = x + w * 0.5;
    tip_y = y + h + 8.0;
}

// A square button that is just an icon; `tip` shows under it on hover.
bool icon_button(const std::string& name, const std::string& icon_name, const std::string& tip) {
    uint64 id = widget_id(name);
    float64 x, y, w, h, radius = 6.0;
    if (take_control(30.0, x, y, w, h)) { x = x + w - 30.0; w = 30.0; }
    else {
        w = 36.0;
        h = 36.0;
        place(w, h, x, y);
        radius = theme.rounding;
    }
    bool hot, held;
    bool clicked = click_behavior(id, x, y, w, h, hot, held);
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), press = spring_snappy(id ^ SALT_IND, held ? 1.0 : 0.0);
    float64 in = w * 0.025 * press;
    color bg = button_fill(BTN_GHOST, hover, press);
    if (bg.a > 0) fill(x + in, y + in, w - in * 2.0, h - in * 2.0, bg, radius);
    icon(icon_name, x + w * 0.5, y + h * 0.5, 18.0, ink_a(0.62 + 0.32 * hover));
    if (hot && tip.size() != 0) tooltip(id, tip, x, y, w, h);
    return clicked;
}

// A check mark drawn along its stroke as `drawn` goes 0 -> 1: the short stroke down, then the long one up.
void check_mark(float64 cx, float64 cy, float64 size, color c, float64 drawn) {
    if (drawn <= 0.04 || c.a < 3) return;
    float64 k = size / 16.0;
    float64 ax = cx - 4.6 * k, ay = cy + 0.2 * k, bx = cx - 1.4 * k, by = cy + 3.4 * k, ex = cx + 4.8 * k, ey = cy - 3.4 * k;
    float64 l1 = sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)), l2 = sqrt((ex - bx) * (ex - bx) + (ey - by) * (ey - by));
    float64 at = clampf(drawn, 0.0, 1.0) * (l1 + l2);
    if (at <= l1) {
        line(vec2(ax, ay), vec2(ax + (bx - ax) * at / l1, ay + (by - ay) * at / l1), c, 2.0);
        return;
    }
    float64 t = (at - l1) / l2;
    line(vec2(ax, ay), vec2(bx, by), c, 2.0);
    line(vec2(bx, by), vec2(bx + (ex - bx) * t, by + (ey - by) * t), c, 2.0);
    circle(vec2(bx, by), 1.0, c, 1.0, true);
}

// A check box (or with `round` a radio button) and its label; true when it was pressed. After
// row() a check box sits at the row's right, and the whole row presses it.
bool check_box(uint64 id, const std::string& s, bool value, bool round) {
    float64 box = 18.0, x, y, w, h, cx, cy, hx, hy, hw, hh;
    bool in_row = !round && take_control(box, x, y, w, h);
    if (in_row) {
        hx = row_hx; hy = row_hy; hw = row_hw; hh = row_hh;
        cx = x + w - box * 0.5 - 6.0;
        cy = y + h * 0.5;
    } else {
        w = box + (s.size() != 0 ? 10.0 + text_size(s).x : 0.0);
        h = 32.0;
        place(w, h, x, y);
        hx = x; hy = y; hw = w; hh = h;
        cx = x + box * 0.5;
        cy = y + h * 0.5;
    }
    cx = floor(cx) + 0.0;
    cy = floor(cy) + 0.0;
    bool hot, held;
    bool clicked = click_behavior(id, hx, hy, hw, hh, hot, held);
    if (clicked) value = !value;
    float64 on = clampf(spring_smooth(id, value ? 1.0 : 0.0), 0.0, 1.0), hover = spring_snappy(id ^ SALT_IND, hot ? 1.0 : 0.0);
    float64 press = spring_snappy(kid(id, 2), held ? 1.0 : 0.0), half = box * 0.5 * (1.0 - 0.10 * press);
    color rim = ink_a((0.34 + 0.22 * hover) * (1.0 - on));
    if (round) {
        float64 dot = spring_bouncy(kid(id, 3), value ? 1.0 : 0.0);
        vec2 c = vec2(cx, cy);
        if (hover > 0.01) circle(c, half, ink_a(0.04 * hover), 1.0, true);
        if (rim.a > 2) circle(c, half - 0.6, rim, 1.25, false);
        if (on > 0.002) circle(c, half - 1.0, with_alpha(theme.accent, on), 2.0 * on, false);
        if (dot > 0.002) circle(c, 4.0 * dot * (1.0 - 0.10 * press), theme.accent, 1.0, true);
    } else {
        if (hover > 0.01) fill(cx - half, cy - half, half * 2.0, half * 2.0, ink_a(0.04 * hover), 5.0);
        if (rim.a > 2) outline_w(cx - half, cy - half, half * 2.0, half * 2.0, rim, 5.0, 1.25);
        if (on > 0.002) {
            // the accent fills it from its middle
            float64 k = (0.45 + 0.55 * on) * half;
            fill(cx - k, cy - k, k * 2.0, k * 2.0, with_alpha(theme.accent, on), 5.0 * (0.45 + 0.55 * on));
        }
        check_mark(cx, cy, half * 2.0, with_alpha(theme.accent_text, on), spring(kid(id, 3), value ? 1.0 : 0.0, 0.36, 1.0));
    }
    if (s.size() != 0 && !in_row) text_in_row(s, cx + box * 0.5 + 10.0, y, h, ink_a(0.90));
    return clicked;
}

bool checkbox(const std::string& label_text, bool& value) {
    if (!check_box(widget_id(label_text), visible(label_text), value, false)) return false;
    value = !value;
    return true;
}

// A check box over the bits `bit` of `flags`.
bool checkbox_flags(const std::string& label_text, int64& flags, int64 bit) {
    bool value = (flags & bit) != 0;
    if (!check_box(widget_id(label_text), visible(label_text), value, false)) return false;
    flags = value ? flags - bit : flags + bit;
    return true;
}

// One of a set of choices: sets `value` to `option` when picked.
bool radio(const std::string& label_text, int64& value, int64 option) {
    if (!check_box(widget_id(label_text), visible(label_text), value == option, true)) return false;
    if (value == option) return false;
    value = option;
    return true;
}

bool selectable_at(uint64 id, float64 x, float64 y, float64 w, float64 h, const std::string& s, const std::string& icon_name, bool selected);

// A line as wide as the content that can be the chosen one, with an optional icon.
bool selectable(const std::string& label_text, bool selected, const std::string& icon_name) {
    uint64 id = widget_id(label_text);
    float64 x = cur_x, y = cur_y, w = cur_w, h = 34.0;
    cur_y += h + 6.0;
    row_pending = false;
    last_x = x; last_y = y; last_w = w; last_h = h;
    return selectable_at(id, x, y, w, h, visible(label_text), icon_name, selected);
}

// A node of a tree: returns true while it is open; then emit its children and call tree_pop().
// Its children stand 22 in, a hairline down them under its chevron.
std::vector<float64> tree_marks;

bool tree_node(const std::string& label_text, bool open_by_default, const std::string& icon_name) {
    uint64 id = widget_id(label_text);
    float64 col = cur_x + 12.0, x = cur_x + 6.0, y = cur_y, w = cur_w - 6.0, h = 32.0;
    cur_y += h + 6.0;
    row_pending = false;
    bool open = sget(id ^ SALT_OPEN, open_by_default ? 1.0 : 0.0) > 0.5;
    bool hot, held;
    if (click_behavior(id, x, y, w, h, hot, held)) {
        open = !open;
        sset(id ^ SALT_OPEN, open ? 1.0 : 0.0);
    }
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), turn = clampf(spring_smooth(id ^ SALT_IND, open ? 1.0 : 0.0), 0.0, 1.0);
    float64 press = spring_snappy(kid(id, 2), held ? 1.0 : 0.0), shade = 0.045 * hover + 0.03 * press, cy = y + h * 0.5;
    if (shade > 0.002) fill(x, y, w, h, ink_a(shade), 6.0);
    color c = mix(ink_a(0.48 + 0.3 * hover), theme.accent, turn);
    float64 ca = static_cast<float64>(c.a) / 255.0;
    if (turn < 0.98) icon("chevron-right", col + 7.5, cy, 15.0, with_alpha(c, ca * (1.0 - turn)));
    if (turn > 0.02) icon("chevron-down", col + 7.5, cy, 15.0, with_alpha(c, ca * turn));
    float64 tx = col + 22.0;
    if (icon_name.size() != 0) {
        icon(icon_name, tx + 8.0, cy, 16.0, mix(ink_a(0.62 + 0.2 * hover), theme.accent, 0.6 * turn));
        tx += 24.0;
    }
    text_in_row(visible(label_text), tx, y, h, ink_a(0.84 + 0.1 * (hover > turn ? hover : turn)));
    if (open) {
        tree_marks.push_back(floor(col + 7.5));
        tree_marks.push_back(cur_y);
        cur_x += 22.0;
        cur_w -= 22.0;
    }
    return open;
}

void tree_pop() {
    cur_x -= 22.0;
    cur_w += 22.0;
    if (tree_marks.size() < 2) return;
    float64 top = tree_marks[tree_marks.size() - 1], gx = tree_marks[tree_marks.size() - 2];
    tree_marks.pop_back();
    tree_marks.pop_back();
    float64 full = cur_y - 6.0 - top;
    if (full > 2.0) fill(gx, top, 1.0, full - 2.0, ink_a(0.10), 0.0);
}

// Small muted text, wrapped to the content width.
void caption(const std::string& s) {
    float64 px = theme.font_px - 2.0, line_h = render::get_text_size(font, "Ag", px).y + 3.0;
    std::vector<std::string> lines = wrap(s, cur_w - 24.0, px);
    for (uint64 i = 0; i < lines.size(); i += 1)
        text_px(lines[i], cur_x + 12.0, cur_y + line_h * static_cast<float64>(i), theme.text_muted, px);
    cur_y += line_h * static_cast<float64>(lines.size()) + theme.gap;
}

void text_wrapped(const std::string& s, color c) {
    float64 line_h = text_size("Ag").y + 3.0;
    std::vector<std::string> lines = wrap(s, cur_w - 24.0, theme.font_px);
    for (uint64 i = 0; i < lines.size(); i += 1)
        text(lines[i], cur_x + 12.0, cur_y + line_h * static_cast<float64>(i), c);
    cur_y += line_h * static_cast<float64>(lines.size()) + theme.gap;
}

// ----------------------------------------------------------------------------
// Sliders and progress
// ----------------------------------------------------------------------------

// A ruler: ticks every tenth under the track, the part up to the knob in the accent, the value in
// a box at its right. The knob is a ring; dragged it swells into a drop, a smaller one trailing
// behind it, with the value in a bubble over it. With a label it is a row of its own.
bool slider_float(const std::string& label_text, float64& value, float64 lo, float64 hi, int64 decimals) {
    uint64 id = widget_id(label_text);
    if (!row_pending && visible(label_text).size() != 0) row(label_text, "");
    float64 x, y, w, h;
    if (!take_control(0.0, x, y, w, h)) {
        w = cur_w - 12.0;
        h = 36.0;
        place(w, h, x, y);
    }
    float64 cy = floor(y + h * 0.5 + 0.5), box_w = 64.0, box_x = x + w - box_w, box_y = cy - 15.0;
    float64 aw = box_x - 12.0 - x, x0 = x + 8.0, x1 = x + aw - 8.0;
    bool hot, held;
    click_behavior(id, x, y, aw, h, hot, held);
    float64 before = value;
    if (held && hi > lo && x1 > x0) value = lo + (hi - lo) * clampf((mouse.x - x0) / (x1 - x0), 0.0, 1.0);
    value = clampf(value, lo, hi);
    float64 t = spring(kid(id, 1), hi > lo ? (value - lo) / (hi - lo) : 0.0, 0.12, 1.0);
    float64 hover = spring_snappy(id, hot || held ? 1.0 : 0.0), drag = spring_bouncy(id ^ SALT_IND, held ? 1.0 : 0.0);
    float64 d01 = clampf(drag, 0.0, 1.0);
    for (int64 i = 0; i <= 10; i += 1)
        fill(floor(x0 + (x1 - x0) * static_cast<float64>(i) / 10.0 + 0.5), cy + 6.0, 1.0, i % 5 == 0 ? 5.0 : 3.0, ink_a(0.14), 0.0);
    float64 track = 2.0 + hover, kx = x0 + (x1 - x0) * t;
    fill(x0, cy - track * 0.5, x1 - x0, track, ink_a(0.14), track * 0.5);
    float64 fw = kx - x0 > track ? kx - x0 : track;
    fill(x0, cy - track * 0.5, fw, track, theme.accent, track * 0.5);
    float64 swell = drag > 0.0 ? drag : 0.0, R = 8.0 + 1.5 * hover * (1.0 - d01) + 7.0 * swell;
    float64 trail = spring(kid(id, 3), kx - x0, 0.24, 0.5);
    color white = color(255, 255, 255, 255);
    if (swell > 0.02) {
        float64 tr = R * 0.72;
        Style drop = style_solid(with_alpha(theme.raised, 0.92 * d01), tr);
        drop.stroke = with_alpha(white, 0.5 * d01);
        drop.stroke_w = 1.0;
        paint_rect(x0 + trail - tr, cy - tr, tr * 2.0, tr * 2.0, drop);
    }
    Style knob = style_solid(with_alpha(theme.raised, 1.0), R);
    knob.stroke = mix(theme.accent, with_alpha(white, 0.8), 0.6 * d01);
    knob.stroke_w = 2.0 - 0.75 * d01;
    knob.shadow = color(0, 0, 0, static_cast<uint8>(76.0 - 25.0 * d01));
    knob.shadow_blur = 6.0 + 4.0 * d01;
    knob.shadow_y = 2.0 + d01;
    paint_rect(kx - R, cy - R, R * 2.0, R * 2.0, knob);
    // the value in its box
    std::string shown = format_number(value, decimals);
    fill(box_x, box_y, box_w, 30.0, ink_a(0.035 + 0.03 * hover), 6.0);
    outline(box_x, box_y, box_w, 30.0, ink_a(0.11 + 0.08 * d01), 6.0);
    vec2 size = render::get_text_size(font, shown, 14.0);
    text_px(shown, box_x + (box_w - size.x) * 0.5, box_y + (30.0 - size.y) * 0.5, mix(ink_a(0.86), theme.accent, d01), 14.0);
    if (drag > 0.01) {
        // while it is dragged: the value in a bubble over the drop
        float64 scale = 0.6 + 0.4 * d01, lift = 8.0 + 7.0 * drag, px = 12.5 * scale;
        vec2 bs = render::get_text_size(font, shown, px);
        float64 bw = (render::get_text_size(font, shown, 12.5).x + 16.0) * scale, bh = 22.0 * scale, by = cy - lift - 18.0 * scale;
        float64 base_alpha = global_alpha;
        global_alpha = base_alpha * d01;
        Style bubble = style_solid(theme.accent, 6.0 * scale);
        bubble.shadow = color(0, 0, 0, 64);
        bubble.shadow_blur = 10.0;
        bubble.shadow_y = 3.0;
        paint_rect(kx - bw * 0.5, by - bh * 0.5, bw, bh, bubble);
        text_px(shown, kx - bs.x * 0.5, by - bs.y * 0.5, theme.accent_text, px);
        global_alpha = base_alpha;
    }
    return value != before;
}

bool slider_int(const std::string& label_text, int64& value, int64 lo, int64 hi) {
    float64 v = static_cast<float64>(value);
    slider_float(label_text, v, static_cast<float64>(lo), static_cast<float64>(hi), 0);
    int64 rounded = static_cast<int64>(v < 0 ? v - 0.5 : v + 0.5);
    bool changed = rounded != value;
    value = rounded;
    return changed;
}

// A vertical slider w x h, the value above it and the label under it. An inline item.
bool vslider_float(const std::string& label_text, float64 w, float64 h, float64& value, float64 lo, float64 hi, int64 decimals) {
    uint64 id = widget_id(label_text);
    std::string name = visible(label_text);
    if (w <= 0.0) w = 40.0;
    if (h <= 0.0) h = 160.0;
    float64 x, y;
    place(w, h + (name.size() == 0 ? 24.0 : 44.0), x, y);
    bool hot, held;
    click_behavior(id, x, y, w, h, hot, held);
    float64 y0 = y + h - 10.0, y1 = y + 10.0, before = value;
    if (held && hi > lo) value = lo + (hi - lo) * clampf((y0 - mouse.y) / (y0 - y1), 0.0, 1.0);
    value = clampf(value, lo, hi);
    float64 t = spring(kid(id, 1), hi > lo ? (value - lo) / (hi - lo) : 0.0, 0.12, 1.0);
    float64 hover = spring_snappy(id, hot || held ? 1.0 : 0.0);
    float64 drag = spring_bouncy(kid(id, 2), held ? 1.0 : 0.0);
    float64 cx = floor(x + w * 0.5 + 0.5), ky = y0 + (y1 - y0) * t, tw = 2.0 + hover;
    fill(cx - tw * 0.5, y1, tw, y0 - y1, ink_a(0.14), tw * 0.5);
    float64 top = ky < y0 - tw ? ky : y0 - tw;
    fill(cx - tw * 0.5, top, tw, y0 - top, theme.accent, tw * 0.5);
    for (int64 i = 0; i <= 10; i += 1)
        fill(cx + 7.0, floor(y0 + (y1 - y0) * static_cast<float64>(i) / 10.0 + 0.5), i % 5 == 0 ? 6.0 : 3.0, 1.0, ink_a(0.14), 0.0);
    // the knob: a ring in the accent; dragged it swells into a drop, a smaller one trailing behind it
    float64 swell = clampf(drag, 0.0, 1.3), R = 8.0 + 1.5 * hover + 6.0 * swell;
    float64 trail = spring(kid(id, 3), y0 - ky, 0.24, 0.5);
    if (swell > 0.02) {
        float64 tr = R * 0.72;
        Style drop = style_solid(with_alpha(theme.raised, 0.92 * clampf(swell, 0.0, 1.0)), tr);
        drop.stroke = with_alpha(color(255, 255, 255, 255), 0.5 * clampf(swell, 0.0, 1.0));
        drop.stroke_w = 1.0;
        paint_rect(cx - tr, y0 - trail - tr, tr * 2.0, tr * 2.0, drop);
    }
    Style knob = style_solid(with_alpha(theme.raised, 1.0), R);
    knob.stroke = mix(theme.accent, color(255, 255, 255, 255), 0.5 * clampf(swell, 0.0, 1.0));
    knob.stroke_w = 2.0;
    knob.shadow = color(0, 0, 0, static_cast<uint8>(76.0 + 30.0 * clampf(swell, 0.0, 1.0)));
    knob.shadow_blur = 6.0 + 4.0 * swell;
    knob.shadow_y = 2.0 + swell;
    paint_rect(cx - R, ky - R, R * 2.0, R * 2.0, knob);
    float64 small = 12.5, th = render::get_text_size(font, "Ag", small).y;
    std::string shown = format_number(value, decimals);
    text_px(shown, cx - render::get_text_size(font, shown, small).x * 0.5, y + h + 12.0 - th * 0.5, mix(ink_a(0.86), theme.accent, clampf(drag, 0.0, 1.0)), small);
    if (name.size() != 0) text_px(name, cx - render::get_text_size(font, name, small).x * 0.5, y + h + 32.0 - th * 0.5, ink_a(0.52), small);
    return value != before;
}

// A bar, in a row's control or as wide as the content, its share at its right. A negative
// fraction: indeterminate, a third of the track sweeping across.
void progress_bar(float64 fraction) {
    float64 x, y, w, h;
    bool in_row = take_control(0.0, x, y, w, h);
    if (!in_row) {
        w = cur_w - 12.0;
        h = 24.0;
        place(w, h, x, y);
    }
    seq_count += 1;
    uint64 id = hash("##progress", win_id ^ id_scope) ^ (static_cast<uint64>(seq_count) * GOLDEN);
    bool note = fraction >= 0.0;
    float64 right = x + w - (in_row ? 7.0 : 0.0), tw = right - (note ? 48.0 : 0.0) - x, cy = floor(y + h * 0.5 + 0.5), th = 4.0;
    fill(x, cy - 2.0, tw, th, ink_a(0.09), 2.0);
    if (note) {
        float64 shown = clampf(spring_smooth(id, clampf(fraction, 0.0, 1.0)), 0.0, 1.0);
        float64 fw = tw * shown > th ? tw * shown : th;
        if (shown > 0.001) {
            Style bar = style_grad(theme.accent, mix(theme.accent, theme.accent2, 0.7), 0.0);
            bar.shadow = with_alpha(theme.accent, 0.35);
            bar.shadow_blur = 6.0;
            paint_piece(x, cy - 2.0, fw, th, bar, 2.0, 2.0, 2.0, 2.0);
        }
        std::string pct = format_number(clampf(fraction, 0.0, 1.0) * 100.0, 0) + "%";
        vec2 size = render::get_text_size(font, pct, 13.0);
        text_px(pct, right - size.x, cy - size.y * 0.5, ink_a(0.62), 13.0);
        return;
    }
    float64 t = clock_s * 0.75;
    t = t - floor(t);
    float64 e = t < 0.5 ? 4.0 * t * t * t : 1.0 - (2.0 - 2.0 * t) * (2.0 - 2.0 * t) * (2.0 - 2.0 * t) * 0.5;
    float64 a = e * 1.4 - 0.4, b = a + 0.38;
    float64 xa = x + tw * clampf(a, 0.0, 1.0), xb = x + tw * clampf(b, 0.0, 1.0);
    if (xb - xa > 1.0) fill(xa, cy - 2.0, xb - xa > th ? xb - xa : th, th, theme.accent, 2.0);
}

// A row with a bar in it.
void progress(const std::string& label_text, float64 fraction) {
    row(label_text, "");
    progress_bar(fraction);
}

// A ring turning: something is going on.
void spinner(float64 size) {
    float64 x, y;
    place(size, size, x, y);
    float64 rad = size * 0.5 - 1.5, t = clock_s;
    vec2 c = vec2(x + size * 0.5, y + size * 0.5);
    circle(c, rad, with_alpha(theme.accent, 0.14), 2.0, false);
    float64 sweep = 1.9 + 1.4 * sin(t * 2.6), from = t * 5.2;
    int64 steps = 14;
    vec2 prev = vec2(c.x + cos(from) * rad, c.y + sin(from) * rad);
    for (int64 i = 1; i <= steps; i += 1) {
        float64 a = from + sweep * static_cast<float64>(i) / static_cast<float64>(steps);
        vec2 p = vec2(c.x + cos(a) * rad, c.y + sin(a) * rad);
        line(prev, p, theme.accent, 2.0);
        prev = p;
    }
}

// ----------------------------------------------------------------------------
// Text and number fields
// ----------------------------------------------------------------------------

// The characters typed this frame (US layout), while a field has the keyboard.
std::string typed_chars() {
    std::string add = "";
    if (!keys_polling) return add;
    bool shift = key_down(0x10);
    const std::string shifted = ")!@#$%^&*(";
    for (int64 k = 0x41; k <= 0x5a; k += 1)
        if (key_hit(k)) add += std::string(1, static_cast<char>(shift ? k : k + 0x20));
    for (int64 k = 0x30; k <= 0x39; k += 1)
        if (key_hit(k)) add += shift ? shifted.substr(static_cast<uint64>(k - 0x30), 1) : std::string(1, static_cast<char>(k));
    for (int64 k = 0x60; k <= 0x69; k += 1)
        if (key_hit(k)) add += std::string(1, static_cast<char>(k - 0x30));
    if (key_hit(0x20)) add += " ";
    if (key_hit(0xbe)) add += shift ? ">" : ".";
    if (key_hit(0x6e)) add += ".";
    if (key_hit(0xbc)) add += shift ? "<" : ",";
    if (key_hit(0xbd)) add += shift ? "_" : "-";
    if (key_hit(0x6d)) add += "-";
    if (key_hit(0xbb)) add += shift ? "+" : "=";
    if (key_hit(0xbf)) add += shift ? "?" : "/";
    if (key_hit(0xba)) add += shift ? ":" : ";";
    return add;
}

// A field's surface: a halo of the accent round it while it has the keyboard.
void field_frame_r(float64 x, float64 y, float64 w, float64 h, float64 hover, float64 focus, float64 radius) {
    focus = clampf(focus, 0.0, 1.0);
    if (focus > 0.004) outline_w(x - 3.0, y - 3.0, w + 6.0, h + 6.0, with_alpha(theme.accent, 0.18 * focus), radius + 3.0, 3.0);
    fill(x, y, w, h, ink_a(0.035 + 0.025 * hover + 0.015 * focus), radius);
    outline(x, y, w, h, mix(ink_a(0.12 + 0.06 * hover), with_alpha(theme.accent, 0.9), focus), radius);
}
void field_frame(float64 x, float64 y, float64 w, float64 h, float64 hover, float64 focus) { field_frame_r(x, y, w, h, hover, focus, theme.rounding); }

const int64 EDIT_DECIMAL = 1, EDIT_PASSWORD = 2, EDIT_HEX = 4;
uint64 ed_id = 0, ed_buf_id = 0;   // the field being edited; the field ed_buf belongs to
int64 ed_caret = 0;                // before which character the caret stands
bool ed_all = false;               // all of it is selected: what is typed next replaces it
bool ed_escaped = false;           // Escape left a field this frame
float64 ed_moved = 0.0;            // when the caret last moved: it stays lit a moment, then blinks
std::string ed_buf = "";           // the text of a number or a code while it is typed

// A key just pressed, or held long enough to repeat.
bool key_rep(int64 code) {
    uint64 key = 0x5eed5eed00000000ULL + static_cast<uint64>(code);
    if (!keys_polling || !key_down(code)) {
        if (sget(key, 0.0) != 0.0) sset(key, 0.0);
        return false;
    }
    float64 held = sget(key, 0.0);
    bool fire = held == 0.0;
    held += real_dt > 0.0 ? real_dt : 0.001;
    if (!fire && held > 0.42) { fire = true; held -= 0.035; }
    sset(key, held);
    return fire;
}

float64 smooth01(float64 a, float64 b, float64 v) {
    float64 t = clampf((v - a) / (b - a), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

// The editor of one line, in a rectangle: a click puts the caret, a double click or Ctrl+A selects
// it all, the arrows, Home and End move, Backspace and Delete erase. `entered`: Enter was pressed.
// True when the text changed.
bool edit_text(uint64 id, float64 x, float64 y, float64 w, float64 h, std::string& value, int64 flags, const std::string& hint, float64 radius, uint64 max_length, bool& entered) {
    entered = false;
    bool password = (flags & EDIT_PASSWORD) != 0, code = (flags & EDIT_DECIMAL) != 0 || (flags & EDIT_HEX) != 0;
    float64 px = code ? 14.0 : theme.font_px, pad = 12.0, ix = x + pad, iw = w - pad * 2.0;
    std::string shown = value;
    if (password) {
        shown = "";
        for (uint64 i = 0; i < value.size(); i += 1) shown += "*";
    }
    float64 scroll_target = sget(kid(id, 7), 0.0);
    bool hot, held;
    click_behavior(id, x, y, w, h, hot, held);
    if (held && mouse_pressed) {
        focus_id = id;
        ed_id = id;
        ed_moved = clock_s;
        if (mouse_double) {
            ed_all = shown.size() != 0;
            ed_caret = static_cast<int64>(shown.size());
        } else {
            // the caret stop nearest the pointer
            float64 at = mouse.x - ix + scroll_target, best = 1e30;
            ed_all = false;
            ed_caret = 0;
            for (uint64 i = 0; i <= shown.size(); i += 1) {
                float64 d = fabs(render::get_text_size(font, shown.substr(0, i), px).x - at);
                if (i == 0) d = fabs(at);
                if (d < best) { best = d; ed_caret = static_cast<int64>(i); }
            }
        }
    }
    if (focus_id == id && ed_id != id) {
        // given the keyboard by something else: the caret at its end
        ed_id = id;
        ed_caret = static_cast<int64>(value.size());
        ed_all = false;
        ed_moved = clock_s;
    }
    if (focus_id == id && mouse_pressed && !hot) focus_id = 0;
    bool focused = focus_id == id, changed = false;
    if (focused) {
        int64 n = static_cast<int64>(value.size());
        if (ed_caret > n) ed_caret = n;
        if (ed_caret < 0) ed_caret = 0;
        if (keys_polling) {
            bool ctrl = key_down(0x11);
            int64 was = ed_caret;
            bool was_all = ed_all;
            if (key_rep(0x25)) { if (ed_all) ed_caret = 0; else if (ed_caret > 0) ed_caret -= 1; ed_all = false; }
            if (key_rep(0x27)) { if (ed_all) ed_caret = n; else if (ed_caret < n) ed_caret += 1; ed_all = false; }
            if (key_hit(0x24)) { ed_caret = 0; ed_all = false; }
            if (key_hit(0x23)) { ed_caret = n; ed_all = false; }
            if (ctrl && key_hit(0x41)) { ed_all = n > 0; ed_caret = n; }
            if (key_rep(0x08)) {
                if (ed_all) { value = ""; ed_caret = 0; changed = true; }
                else if (ed_caret > 0) {
                    value = value.substr(0, static_cast<uint64>(ed_caret - 1)) + value.substr(static_cast<uint64>(ed_caret));
                    ed_caret -= 1;
                    changed = true;
                }
                ed_all = false;
            }
            if (key_rep(0x2e)) {
                if (ed_all) { value = ""; ed_caret = 0; changed = true; }
                else if (ed_caret < static_cast<int64>(value.size())) {
                    value = value.substr(0, static_cast<uint64>(ed_caret)) + value.substr(static_cast<uint64>(ed_caret + 1));
                    changed = true;
                }
                ed_all = false;
            }
            if (!ctrl) {
                std::string typed = typed_chars(), add = "";
                if ((flags & EDIT_HEX) != 0) typed = upper(typed);
                for (uint64 i = 0; i < typed.size(); i += 1) {
                    char c = typed[i];
                    if ((flags & EDIT_DECIMAL) != 0 && !((c >= '0' && c <= '9') || c == '.' || c == '-' || c == '+' || c == 'e')) continue;
                    if ((flags & EDIT_HEX) != 0 && !((c >= '0' && c <= '9') || (c >= 'A' && c <= 'F') || c == '#')) continue;
                    add += typed.substr(i, 1);
                }
                if (add.size() != 0) {
                    if (ed_all) { value = ""; ed_caret = 0; ed_all = false; changed = true; }
                    if (value.size() + add.size() <= max_length) {
                        value = value.substr(0, static_cast<uint64>(ed_caret)) + add + value.substr(static_cast<uint64>(ed_caret));
                        ed_caret += static_cast<int64>(add.size());
                        changed = true;
                    }
                }
            }
            if (key_hit(0x0d)) entered = true;
            if (key_hit(0x1b)) { focus_id = 0; ed_escaped = true; }
            if (changed || was != ed_caret || was_all != ed_all) ed_moved = clock_s;
        }
        if (changed) {
            shown = value;
            if (password) {
                shown = "";
                for (uint64 i = 0; i < value.size(); i += 1) shown += "*";
            }
        }
    }
    // drawing
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), focus = clampf(spring_smooth(kid(id, 1), focus_id == id ? 1.0 : 0.0), 0.0, 1.0);
    float64 filled = clampf(spring_snappy(kid(id, 2), value.size() != 0 ? 1.0 : 0.0), 0.0, 1.0);
    field_frame_r(x, y, w, h, hover, focus, radius);
    vec2 size = render::get_text_size(font, shown, px);
    float64 th = render::get_text_size(font, "Ag", px).y, cy = floor(y + h * 0.5 + 0.5);
    float64 caret_x = focused ? (ed_caret <= 0 ? 0.0 : render::get_text_size(font, shown.substr(0, static_cast<uint64>(ed_caret)), px).x) : 0.0;
    if (focused) {
        // the caret kept in view
        if (caret_x - scroll_target > iw - 2.0) scroll_target = caret_x - iw + 2.0;
        if (caret_x - scroll_target < 0.0) scroll_target = caret_x;
        scroll_target = clampf(scroll_target, 0.0, size.x - iw + 2.0 > 0.0 ? size.x - iw + 2.0 : 0.0);
        sset(kid(id, 7), scroll_target);
    }
    float64 scroll = floor(spring(kid(id, 6), scroll_target, 0.14, 1.0) + 0.5);
    if (clip_begin(ix - 1.0, y + 1.0, iw + 3.0, h - 2.0, true)) {
        if (focused && ed_all && shown.size() != 0) fill(ix - scroll - 1.0, cy - 9.0, size.x + 2.0, 18.0, with_alpha(theme.accent, 0.28), 3.0);
        if (shown.size() != 0) text_px(shown, ix - scroll, cy - th * 0.5, ink_a(0.92), px);
        if (hint.size() != 0 && filled < 0.999) text_px(hint, ix + 4.0 * filled, cy - th * 0.5, ink_a(0.40 * (1.0 - filled)), px);
        render::clip_pop();
    }
    // the caret: a slim bar glowing in the accent; lit while it moves, blinking at rest
    if (focused && held && mouse_pressed) spring_reset(kid(id, 5), caret_x);
    float64 glide = spring(kid(id, 5), caret_x, 0.10, 1.0);
    if (focus > 0.004 && focused) {
        float64 rest = clock_s - ed_moved, lit = 1.0;
        if (rest >= 0.55) {
            float64 ph = rest - 0.55;
            ph = ph - floor(ph / 1.06) * 1.06;
            lit = ph < 0.53 ? 1.0 - smooth01(0.43, 0.53, ph) : smooth01(0.96, 1.06, ph);
        }
        float64 a = lit * focus, bx = ix + glide - scroll;
        if (a > 0.004 && bx > x + 1.0 && bx < x + w - 1.0) {
            fill(bx - 3.5, cy - 9.0, 7.0, 18.0, with_alpha(theme.accent, 0.10 * a), 3.5);
            fill(bx - 0.9, cy - 8.0, 1.8, 16.0, with_alpha(theme.accent, a), 0.9);
        }
    }
    return changed;
}

// Single-line text field. `hint` shows while it is empty; `password` shows stars instead. With a
// label it is a row of its own; after row() it is the row's control; else it spans the content.
bool text_input_ex(const std::string& label_text, std::string& value, uint64 max_length, const std::string& hint, bool password) {
    uint64 id = widget_id(label_text);
    if (!row_pending && visible(label_text).size() != 0) row(label_text, "");
    float64 x, y, w, h, radius = 6.0;
    if (!take_control(280.0, x, y, w, h)) {
        radius = theme.rounding;
        h = 36.0;
        if (next_w > 0.0) place(next_w, h, x, y);
        else {
            x = cur_x;
            y = cur_y;
            w = cur_w;
            cur_y += h + theme.gap;
            last_x = x; last_y = y; last_w = w; last_h = h;
        }
        if (next_w > 0.0) w = next_w;
    }
    next_w = 0.0;
    bool entered = false;
    bool changed = edit_text(id, x, y, w, h, value, password ? EDIT_PASSWORD : 0, hint, radius, max_length, entered);
    if (entered) focus_id = 0;
    return changed;
}

bool text_input(const std::string& label_text, std::string& value, uint64 max_length) {
    return text_input_ex(label_text, value, max_length, "", false);
}

// A text box of several lines, `height` high (0: six lines) and as wide as the content. Enter
// starts a new line; what is typed goes at its end.
bool text_multiline(const std::string& label_text, std::string& value, float64 height, uint64 max_length) {
    uint64 id = widget_id(label_text);
    float64 x = cur_x, y = cur_y, w = cur_w, h = height > 0.0 ? height : 148.0;
    cur_y += h + theme.gap;
    row_pending = false;
    bool hot, held;
    if (click_behavior(id, x, y, w, h, hot, held)) { focus_id = id; ed_moved = clock_s; }
    if (focus_id == id && mouse_pressed && !hot) focus_id = 0;
    bool focused = focus_id == id, changed = false;
    const std::string newline = std::string(1, static_cast<char>(10));
    if (focused && keys_polling) {
        std::string add = key_down(0x11) ? "" : typed_chars();
        if (key_hit(0x0d)) add += newline;
        if (add.size() != 0 && value.size() + add.size() <= max_length) { value += add; changed = true; }
        if (key_rep(0x08) && value.size() != 0) { value = value.substr(0, value.size() - 1); changed = true; }
        if (key_hit(0x1b)) focus_id = 0;
        if (changed) ed_moved = clock_s;
    }
    float64 focus = clampf(spring_smooth(kid(id, 1), focused ? 1.0 : 0.0), 0.0, 1.0);
    field_frame_r(x, y, w, h, spring_snappy(id, hot ? 1.0 : 0.0), focus, theme.rounding);
    // paragraphs, each wrapped
    std::vector<std::string> lines;
    std::string para = "";
    for (uint64 i = 0; i <= value.size(); i += 1) {
        if (i < value.size() && value[i] != static_cast<char>(10)) { para += value.substr(i, 1); continue; }
        std::vector<std::string> part = wrap(para, w - 26.0, theme.font_px);
        if (part.size() == 0) lines.push_back("");
        for (uint64 k = 0; k < part.size(); k += 1) lines.push_back(part[k]);
        para = "";
    }
    float64 line_h = 22.0, inner = h - 16.0, th = text_size("Ag").y;
    float64 total = line_h * static_cast<float64>(lines.size());
    float64 off = floor(spring(kid(id, 6), total > inner ? total - inner : 0.0, 0.16, 1.0) + 0.5);  // the end kept in view
    if (!clip_begin(x + 6.0, y + 2.0, w - 12.0, h - 4.0, true)) return changed;
    for (uint64 i = 0; i < lines.size(); i += 1)
        text(lines[i], x + 12.0, y + 8.0 + line_h * static_cast<float64>(i) + (line_h - th) * 0.5 - off, ink_a(0.92));
    if (focus > 0.004 && focused && lines.size() != 0) {
        float64 rest = clock_s - ed_moved, lit = 1.0;
        if (rest >= 0.55) {
            float64 ph = rest - 0.55;
            ph = ph - floor(ph / 1.06) * 1.06;
            lit = ph < 0.53 ? 1.0 - smooth01(0.43, 0.53, ph) : smooth01(0.96, 1.06, ph);
        }
        uint64 last = lines.size() - 1;
        float64 bx = x + 12.0 + text_size(lines[last]).x, by = y + 8.0 + line_h * static_cast<float64>(last) - off;
        fill(bx - 3.5, by + 2.0, 7.0, line_h - 4.0, with_alpha(theme.accent, 0.10 * lit * focus), 3.5);
        fill(bx - 0.9, by + 3.0, 1.8, line_h - 6.0, with_alpha(theme.accent, lit * focus), 0.9);
    }
    render::clip_pop();
    return changed;
}

std::string edit_buf = "";
uint64 edit_id = 0;

bool parse_number(const std::string& s, float64& out) {
    uint64 digits = 0, dots = 0;
    for (uint64 i = 0; i < s.size(); i += 1) {
        char c = s[i];
        if (c >= '0' && c <= '9') digits += 1;
        else if (c == '.') dots += 1;
        else if (c == '-' && i == 0) continue;
        else return false;
    }
    if (digits == 0 || dots > 1) return false;
    out = std::stod(s);
    return true;
}

// A number typed in a field: the field shows `value` until it has the keyboard, then what is typed.
// True when what is typed gave a new value.
bool edit_number(uint64 id, float64 x, float64 y, float64 w, float64 h, float64& value, int64 decimals, float64 radius, bool& entered) {
    std::string local = focus_id == id && ed_buf_id == id ? ed_buf : format_number(value, decimals);
    bool changed = edit_text(id, x, y, w, h, local, EDIT_DECIMAL, "", radius, 24, entered);
    if (focus_id == id) { ed_buf = local; ed_buf_id = id; }
    if (!changed) return false;
    float64 v = 0.0;
    if (!parse_number(local, v) || v == value) return false;
    value = v;
    return true;
}

// A small button that fires on the press and keeps firing while it is held.
bool step_button(uint64 id, float64 x, float64 y, float64 w, float64 h, const std::string& icon_name) {
    bool hot = hovered(x, y, w, h), fire = false;
    if (hot && mouse_pressed && active_id == 0) {
        active_id = id;
        fire = true;
        sset(id ^ SALT_K, 0.40);
    }
    bool held = active_id == id && mouse_down;
    if (held) {
        float64 wait = sget(id ^ SALT_K, 0.40) - dt;
        if (wait <= 0.0) { fire = true; wait = 0.06; }
        sset(id ^ SALT_K, wait);
    }
    float64 hover = spring_snappy(id, hot || held ? 1.0 : 0.0), press = spring_snappy(kid(id, 1), held ? 1.0 : 0.0);
    float64 in = w * 0.03 * press;
    fill(x + in, y + in, w - in * 2.0, h - in * 2.0, ink_a(0.04 + 0.05 * hover + 0.05 * press), 6.0);
    outline(x + in, y + in, w - in * 2.0, h - in * 2.0, ink_a(0.12), 6.0);
    icon(icon_name, x + w * 0.5, y + h * 0.5, 16.0, ink_a(0.6 + 0.35 * hover));
    return fire;
}

// A number you can type (Enter or a click elsewhere leaves it) or step with - and +.
// step 0: no stepper.
bool input_float(const std::string& label_text, float64& value, float64 step, int64 decimals) {
    uint64 id = widget_id(label_text);
    float64 step_w = step > 0.0 ? 68.0 : 0.0;
    float64 x, y, w, h;
    float64 radius = field_slot(label_text, 160.0 + step_w, x, y, w, h) ? 6.0 : theme.rounding;
    float64 before = value;
    bool entered = false;
    edit_number(id, x, y, w - step_w, h, value, decimals, radius, entered);
    if (entered) focus_id = 0;
    if (step > 0.0) {
        float64 delta = 0.0, cy = y + h * 0.5;
        if (step_button(kid(id, 20), x + w - 64.0, cy - 15.0, 30.0, 30.0, "minus")) delta = -step;
        if (step_button(kid(id, 21), x + w - 30.0, cy - 15.0, 30.0, 30.0, "plus")) delta = step;
        if (delta != 0.0) {
            if (focus_id == id) focus_id = 0;
            value += delta;
        }
    }
    return value != before;
}

bool input_int(const std::string& label_text, int64& value, int64 step) {
    float64 v = static_cast<float64>(value);
    input_float(label_text, v, static_cast<float64>(step), 0);
    int64 rounded = static_cast<int64>(v < 0 ? v - 0.5 : v + 0.5);
    bool changed = rounded != value;
    value = rounded;
    return changed;
}

// A number changed by dragging sideways: Shift is ten times faster, Alt ten times finer;
// a double click types. lo == hi: no range. With a range its share fills the field.
bool drag_float(const std::string& label_text, float64& value, float64 speed, float64 lo, float64 hi, int64 decimals) {
    uint64 id = widget_id(label_text);
    float64 x, y, w, h;
    float64 radius = field_slot(label_text, 160.0, x, y, w, h) ? 6.0 : theme.rounding;
    float64 before = value;
    bool ranged = hi > lo;
    if (edit_id == id) {
        // typed: the editor in its place; Enter or a click elsewhere takes the value, Escape keeps the old one
        std::string local = ed_buf_id == id ? ed_buf : format_number(value, decimals);
        bool entered = false;
        edit_text(id, x, y, w, h, local, EDIT_DECIMAL, "", radius, 24, entered);
        ed_buf = local;
        ed_buf_id = id;
        if (entered || focus_id != id) {
            float64 v = 0.0;
            if (!ed_escaped && parse_number(local, v)) value = ranged ? clampf(v, lo, hi) : v;
            edit_id = 0;
            if (focus_id == id) focus_id = 0;
        }
        return value != before;
    }
    bool editing = false, hot = hovered(x, y, w, h);
    if (hot && mouse_pressed && active_id == 0) {
        if (mouse_double) {
            edit_id = id;
            focus_id = id;
            ed_id = id;
            ed_buf = format_number(value, decimals);
            ed_buf_id = id;
            ed_caret = static_cast<int64>(ed_buf.size());
            ed_all = true;
            ed_moved = clock_s;
        } else active_id = id;
    }
    if (active_id == id && mouse_down) value += mouse_dx * speed * (key_down(0x10) ? 10.0 : (key_down(0x12) ? 0.1 : 1.0));
    if (ranged) value = clampf(value, lo, hi);
    bool dragging = active_id == id && mouse_down && !editing;
    float64 hover = spring_snappy(id, hot || dragging ? 1.0 : 0.0), drag = spring_smooth(kid(id, 1), dragging ? 1.0 : 0.0);
    float64 focus = 0.0;
    fill(x, y, w, h, ink_a(0.035 + 0.025 * hover + 0.02 * drag), radius);
    if (ranged) {
        float64 t = spring(kid(id, 2), (value - lo) / (hi - lo), 0.12, 1.0), fw = w * clampf(t, 0.0, 1.0);
        if (fw > 1.0 && clip_begin(x, y, fw, h, true)) {
            fill(x, y, w, h, with_alpha(theme.accent, 0.12 + 0.08 * drag), radius);
            render::clip_pop();
        }
    }
    outline(x, y, w, h, mix(ink_a(0.12 + 0.06 * hover), with_alpha(theme.accent, 0.9), drag > focus ? drag : focus), radius);
    float64 cy = y + h * 0.5;
    std::string shown = format_number(value, decimals);
    float64 px = 14.0;
    vec2 size = render::get_text_size(font, shown, px);
    if (!editing && hover > 0.004) {
        icon("chevron-left", x + 14.0, cy, 14.0, ink_a(0.5 * hover));
        icon("chevron-right", x + w - 14.0, cy, 14.0, ink_a(0.5 * hover));
    }
    text_px(shown, x + (w - size.x) * 0.5, cy - size.y * 0.5, mix(ink_a(0.9), theme.accent, drag), px);
    if (editing && (now / 500000) % 2 == 0) fill(x + (w + size.x) * 0.5 + 1.0, y + 7.0, 1.5, h - 14.0, theme.accent, 0.0);
    return value != before;
}

bool drag_int(const std::string& label_text, int64& value, float64 speed, int64 lo, int64 hi) {
    uint64 key = widget_id(label_text) ^ SALT_PREV;
    float64 v = sget(key, static_cast<float64>(value));
    if (fabs(v - static_cast<float64>(value)) > 0.75) v = static_cast<float64>(value);  // changed from outside
    drag_float(label_text, v, speed, static_cast<float64>(lo), static_cast<float64>(hi), 0);
    sset(key, v);
    int64 rounded = static_cast<int64>(v < 0 ? v - 0.5 : v + 0.5);
    bool changed = rounded != value;
    value = rounded;
    return changed;
}

// ----------------------------------------------------------------------------
// Popups: combo lists, context menus and the color picker. They are drawn by
// end_frame() so they sit above everything; a pick is reported the frame after.
//
//   eui::button("Right-click me");
//   if (eui::begin_context_menu("##ctx")) {                 // opens on a right click on that button
//       if (eui::menu_item("Copy", "Ctrl+C", "copy", true)) { ... }
//       if (eui::begin_submenu("Move to")) {
//           eui::menu_item("Archive", "", "", true);
//           eui::end_submenu();
//       }
//       eui::menu_separator();
//       eui::menu_item("Delete", "Del", "trash", true);
//       eui::end_menu();
//   }
// ----------------------------------------------------------------------------

const int64 MENU_DISABLED = 1, MENU_SEPARATOR = 2, MENU_SUB = 4;
uint64 menu_building = 0;
int64 menu_parent = -1;
float64 menu_hot_y = 0;

int64 popup_flag(uint64 i) { return i < popup_flags.size() ? popup_flags[i] : 0; }
int64 popup_parent_of(uint64 i) { return i < popup_parents.size() ? popup_parents[i] : -1; }

void popup_clear() {
    popup_items.clear();
    popup_keys.clear();
    popup_icons.clear();
    popup_flags.clear();
    popup_parents.clear();
}

void popup_start(uint64 id, int64 kind, float64 x, float64 y, float64 w) {
    popup_open = true;
    popup_opened_now = true;
    popup_id = id;
    popup_kind = kind;
    popup_x = x;
    popup_y = y;
    popup_w = w;
    popup_sub = -1;
    sub_shown = false;
    spring_reset(id ^ SALT_POP, 0.0);
}

// Dropdown. The list rolls down out of the field (drawn by end_frame()); a pick stays open, the
// selection gliding to it - a click outside closes it. With a label it is a row of its own.
bool combo(const std::string& label_text, const std::vector<std::string>& items, int64& index) {
    uint64 id = widget_id(label_text);
    if (!row_pending && visible(label_text).size() != 0) row(label_text, "");
    float64 x, y, w, h;
    if (!take_control(220.0, x, y, w, h)) {
        w = next_w > 0.0 ? next_w : cur_w - 12.0;
        place(w, 36.0, x, y);
        y += 3.0;
        h = 30.0;
    }
    next_w = 0.0;
    bool changed = false;
    if (popup_has_result && popup_result_id == id) {
        popup_has_result = false;
        if (popup_result != index) { index = popup_result; changed = true; }
    }
    bool hot, held;
    bool is_open = popup_open && popup_id == id;
    if (click_behavior(id, x, y, w, h, hot, held)) {
        if (is_open) popup_open = false;
        else {
            popup_start(id, 0, floor(x) - 1.0, y + h + 6.0, floor(w + 0.999) + 2.0);
            popup_clear();
            popup_items = items;
            popup_selected = index;
        }
    }
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), on = clampf(spring_smooth(id ^ SALT_IND, is_open ? 1.0 : 0.0), 0.0, 1.0);
    fill(x, y, w, h, ink_a(0.035 + 0.03 * hover), 6.0);
    outline(x, y, w, h, mix(ink_a(0.12), with_alpha(theme.accent, 0.8), on), 6.0);
    std::string current = index >= 0 && index < static_cast<int64>(items.size()) ? items[static_cast<uint64>(index)] : "";
    if (clip_begin(x + 4.0, y, w - 34.0, h, true)) {
        text_in_row(current, x + 11.0, y, h, ink_a(0.92));
        render::clip_pop();
    }
    if (on < 0.98) icon("chevron-down", x + w - 16.0, y + h * 0.5, 16.0, ink_a((0.5 + 0.3 * hover) * (1.0 - on)));
    if (on > 0.02) icon("chevron-up", x + w - 16.0, y + h * 0.5, 16.0, ink_a((0.5 + 0.3 * hover) * on));
    return changed;
}

bool begin_menu_id(uint64 id) {
    bool live = (popup_open && popup_kind == 1 && popup_id == id) || (popup_has_result && popup_result_id == id);
    if (!live) return false;
    popup_clear();
    menu_parent = -1;
    menu_building = id;
    return true;
}

// Opens the menu `name` at the pointer.
void open_menu(const std::string& name) { popup_start(widget_id(name), 1, mouse.x + 2.0, mouse.y + 2.0, 236.0); }
bool begin_menu(const std::string& name) { return begin_menu_id(widget_id(name)); }

// A menu that opens on a right click on the item just before it.
bool begin_context_menu(const std::string& name) {
    uint64 id = widget_id(name);
    if (right_pressed && hovered(last_x, last_y, last_w, last_h)) popup_start(id, 1, mouse.x + 2.0, mouse.y + 2.0, 210.0);
    return begin_menu_id(id);
}

int64 menu_push(const std::string& label_text, const std::string& shortcut, const std::string& icon_name, int64 flags) {
    int64 index = static_cast<int64>(popup_items.size());
    popup_items.push_back(label_text);
    popup_keys.push_back(shortcut);
    popup_icons.push_back(icon_name);
    popup_flags.push_back(flags);
    popup_parents.push_back(menu_parent);
    return index;
}

// True on the frame after it was picked.
bool menu_item(const std::string& label_text, const std::string& shortcut, const std::string& icon_name, bool enabled) {
    int64 index = menu_push(label_text, shortcut, icon_name, enabled ? 0 : MENU_DISABLED);
    return popup_has_result && popup_result_id == menu_building && popup_result == index;
}
void menu_separator() { menu_push("", "", "", MENU_SEPARATOR); }
// One level of submenu: the items up to end_submenu() open beside this one.
bool begin_submenu(const std::string& label_text) {
    menu_parent = -1;
    menu_parent = menu_push(label_text, "", "", MENU_SUB);
    return true;
}
void end_submenu() { menu_parent = -1; }
void end_menu() {
    if (popup_has_result && popup_result_id == menu_building) popup_has_result = false;
    menu_building = 0;
    menu_parent = -1;
}

float64 menu_width(int64 parent) { return 236.0; }

// Rows 34 high a step apart, a step in from the panel's edges; a separator 7.
float64 menu_height(int64 parent) {
    float64 h = 6.0;
    for (uint64 i = 0; i < popup_items.size(); i += 1) {
        if (popup_parent_of(i) != parent) continue;
        h += ((popup_flag(i) & MENU_SEPARATOR) != 0 ? 7.0 : 34.0) + 6.0;
    }
    return h;
}

Style popup_style(float64 radius) {
    Style s = style_solid(theme.raised, radius);
    s.stroke = with_alpha(theme.text, 0.12);
    s.stroke_w = 1.0;
    s.shadow = color(0, 0, 0, 120);
    s.shadow_blur = 22.0;
    s.shadow_y = 8.0;
    return s;
}

// The rows under `parent` in a panel at (x, y): a column for a check mark or an icon, the label,
// a shortcut or a submenu's chevron at the right. Returns the row under the pointer, or -1.
int64 menu_rows(int64 parent, float64 x, float64 y, float64 w) {
    float64 rx = floor(x + 6.0), rw = floor(w - 12.0), iy = y + 6.0;
    int64 hot_item = -1;
    if (popup_kind == 0 && popup_selected >= 0) {
        // a combo's selection: a pill gliding to the chosen row (it opens on it)
        uint64 key = kid(popup_id, 90);
        float64 target = 6.0 + 40.0 * static_cast<float64>(popup_selected);
        if (popup_opened_now) spring_reset(key, target);
        float64 at = spring_bouncy(key, target);
        fill(rx, y + at, rw, 34.0, with_alpha(theme.accent, 0.16), theme.rounding);
        outline(rx, y + at, rw, 34.0, with_alpha(theme.accent, 0.35), theme.rounding);
    }
    for (uint64 i = 0; i < popup_items.size(); i += 1) {
        if (popup_parent_of(i) != parent) continue;
        int64 flags = popup_flag(i);
        if ((flags & MENU_SEPARATOR) != 0) {
            fill(rx + 8.0, floor(iy + 3.5), rw - 16.0, 1.0, ink_a(0.08), 0.0);
            iy += 13.0;
            continue;
        }
        bool enabled = (flags & MENU_DISABLED) == 0, sub = (flags & MENU_SUB) != 0;
        bool hot = enabled && in_rect(rx, iy, rw, 34.0);
        bool lit = hot || (parent == -1 && static_cast<int64>(i) == popup_sub);
        uint64 rid = popup_id ^ ((i + 1) * GOLDEN) ^ SALT_PREV;
        float64 hover = spring_snappy(rid, lit ? 1.0 : 0.0), press = spring_snappy(kid(rid, 1), hot && mouse_down ? 1.0 : 0.0);
        bool chosen = popup_kind == 0 && static_cast<int64>(i) == popup_selected;
        float64 on = clampf(spring_smooth(kid(rid, 2), chosen ? 1.0 : 0.0), 0.0, 1.0);
        float64 shade = 0.065 * hover + 0.04 * press, cy = iy + 17.0;
        if (shade > 0.002) fill(rx, iy, rw, 34.0, ink_a(shade), theme.rounding);
        if (i < popup_icons.size() && popup_icons[i].size() != 0) icon(popup_icons[i], rx + 19.0, cy, 18.0, ink_a(enabled ? 0.62 + 0.3 * hover : 0.3));
        else if (on > 0.004) check_mark(rx + 19.0, cy, 16.0, with_alpha(theme.accent, on), on);
        float64 right = rx + rw - 12.0 - (sub ? 16.0 : 0.0), short_w = 0.0;
        if (i < popup_keys.size() && popup_keys[i].size() != 0) {
            vec2 ks = render::get_text_size(font, popup_keys[i], 13.0);
            short_w = ks.x + 12.0;
            text_px(popup_keys[i], right - ks.x, cy - ks.y * 0.5, ink_a(enabled ? 0.42 : 0.24), 13.0);
        }
        float64 room = right - short_w - (rx + 38.0);
        if (text_size(popup_items[i]).x <= room) text_in_row(popup_items[i], rx + 38.0, iy, 34.0, ink_a(enabled ? 0.92 : 0.34));
        else {
            render::clip_push(vec2(rx + 36.0, iy), vec2(room > 10.0 ? room + 2.0 : 12.0, 34.0));
            text_in_row(popup_items[i], rx + 38.0, iy, 34.0, ink_a(enabled ? 0.92 : 0.34));
            render::clip_pop();
        }
        if (sub) icon("chevron-right", rx + rw - 18.0, cy, 16.0, ink_a(0.5 + 0.4 * hover));
        if (hot) { hot_item = static_cast<int64>(i); menu_hot_y = iy; }
        iy += 40.0;
    }
    return hot_item;
}

// One panel with the rows under `parent`.
int64 menu_panel(int64 parent, float64 x, float64 y, float64 w) {
    paint_rect(x, y, w, menu_height(parent), popup_style(18.0));
    return menu_rows(parent, x, y, w);
}

// ----------------------------------------------------------------------------
// Colors
// ----------------------------------------------------------------------------

void rgb_to_hsv(color c, float64& h, float64& s, float64& v) {
    float64 r = static_cast<float64>(c.r) / 255.0, g = static_cast<float64>(c.g) / 255.0, b = static_cast<float64>(c.b) / 255.0;
    float64 hi = r > g ? (r > b ? r : b) : (g > b ? g : b), lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
    float64 d = hi - lo;
    v = hi;
    s = hi > 0.0 ? d / hi : 0.0;
    if (d < 0.00001) return;  // gray: keep the hue it had
    if (hi == r) h = (g - b) / d + (g < b ? 6.0 : 0.0);
    else if (hi == g) h = (b - r) / d + 2.0;
    else h = (r - g) / d + 4.0;
    h = h / 6.0;
}

color hsv_to_rgb(float64 h, float64 s, float64 v) {
    h = (h - floor(h)) * 6.0;
    float64 sector = floor(h), f = h - sector;
    float64 p = v * (1.0 - s), q = v * (1.0 - s * f), t = v * (1.0 - s * (1.0 - f));
    float64 r = v, g = t, b = p;
    if (sector == 1.0) { r = q; g = v; b = p; }
    else if (sector == 2.0) { r = p; g = v; b = t; }
    else if (sector == 3.0) { r = p; g = q; b = v; }
    else if (sector == 4.0) { r = t; g = p; b = v; }
    else if (sector >= 5.0) { r = v; g = p; b = q; }
    return color(static_cast<uint8>(r * 255.0 + 0.5), static_cast<uint8>(g * 255.0 + 0.5), static_cast<uint8>(b * 255.0 + 0.5), 255);
}

std::string hex_text(color c, bool alpha = false) {
    const std::string digits = "0123456789ABCDEF";
    std::string out = "#";
    uint64 parts[4] = {static_cast<uint64>(c.r), static_cast<uint64>(c.g), static_cast<uint64>(c.b), static_cast<uint64>(c.a)};
    for (uint64 i = 0; i < (alpha ? 4 : 3); i += 1) out += digits.substr(parts[i] / 16, 1) + digits.substr(parts[i] % 16, 1);
    return out;
}

// "#RRGGBB" or "#RRGGBBAA" (the # may be left out). The alpha is taken only with `alpha`.
bool parse_hex(const std::string& text_in, color& out, bool alpha) {
    std::string h = text_in;
    if (h.size() != 0 && h[0] == '#') h = h.substr(1);
    if (h.size() != 6 && h.size() != 8) return false;
    int64 v[8];
    for (uint64 i = 0; i < h.size(); i += 1) {
        char ch = h[i];
        if (ch >= '0' && ch <= '9') v[i] = static_cast<int64>(ch) - 48;
        else if (ch >= 'A' && ch <= 'F') v[i] = static_cast<int64>(ch) - 55;
        else if (ch >= 'a' && ch <= 'f') v[i] = static_cast<int64>(ch) - 87;
        else return false;
    }
    uint8 a = out.a;
    if (h.size() == 8 && alpha) a = static_cast<uint8>(v[6] * 16 + v[7]);
    out = color(static_cast<uint8>(v[0] * 16 + v[1]), static_cast<uint8>(v[2] * 16 + v[3]), static_cast<uint8>(v[4] * 16 + v[5]), a);
    return true;
}

// A 64-step ramp of coverage, across (fading out to the right) or down (fading in to the bottom):
// the picker's square where the shader painter is not available.
int64 ramp_texture(bool down) {
    if (down && ramp_down != 0) return ramp_down;
    if (!down && ramp_across != 0) return ramp_across;
    std::vector<uint8> pixels;
    for (int64 i = 0; i < 64; i += 1) {
        float64 a = static_cast<float64>(i) / 63.0;
        uint8 v = static_cast<uint8>((down ? a : 1.0 - a) * 255.0 + 0.5);
        for (int64 k = 0; k < 4; k += 1) pixels.push_back(v);
    }
    int64 made = down ? render::create_texture(1, 64, pixels) : render::create_texture(64, 1, pixels);
    if (down) ramp_down = made;
    else ramp_across = made;
    return made;
}

// Inside a rectangle with rounded corners (r = half its width: a capsule or a circle)?
bool in_round(float64 px, float64 py, float64 x, float64 y, float64 w, float64 h, float64 r) {
    if (px < x || py < y || px > x + w || py > y + h) return false;
    float64 qx = px < x + r ? x + r - px : (px > x + w - r ? px - (x + w - r) : 0.0);
    float64 qy = py < y + r ? y + r - py : (py > y + h - r ? py - (y + h - r) : 0.0);
    return qx * qx + qy * qy <= r * r;
}

// The dark squares of a checkerboard over a shape (what shows through a transparent color), from
// `from_x` on; a square that would reach past the shape's round corners is left out.
void checker_cells(float64 x, float64 y, float64 w, float64 h, float64 r, float64 cell, float64 from_x) {
    color dark = color(189, 189, 189, 255);
    int64 iy = 0;
    for (float64 cy = y; cy < y + h; cy += cell) {
        int64 ix = 0;
        for (float64 cx = x; cx < x + w; cx += cell) {
            if ((ix + iy) % 2 == 1 && cx + cell > from_x) {
                float64 a = cx > from_x ? cx : from_x, b = cx + cell < x + w ? cx + cell : x + w, c = cy + cell < y + h ? cy + cell : y + h;
                if (in_round(a + 0.5, cy + 0.5, x, y, w, h, r) && in_round(b - 0.5, cy + 0.5, x, y, w, h, r) &&
                    in_round(a + 0.5, c - 0.5, x, y, w, h, r) && in_round(b - 0.5, c - 0.5, x, y, w, h, r))
                    fill(a, cy, b - a, c - cy, dark, 0.0);
            }
            ix += 1;
        }
        iy += 1;
    }
}

// A swatch of a color: over a checkerboard when it is not opaque, glowing in its color with `glow`.
void draw_swatch(float64 x, float64 y, float64 w, float64 h, float64 radius, color c, float64 glow) {
    if (glow > 0.004 && paint_ready()) {
        Style halo = style_solid(with_alpha(c, 0.0), radius);
        halo.shadow = with_alpha(c, 0.35 * glow * static_cast<float64>(c.a) / 255.0);
        halo.shadow_blur = 8.0;
        paint_rect(x, y, w, h, halo);
    }
    if (c.a < 255) {
        fill(x, y, w, h, color(237, 237, 237, 255), radius);
        checker_cells(x, y, w, h, radius, 6.0, x);
    }
    fill(x, y, w, h, c, radius);
    outline(x, y, w, h, ink_a(0.16), radius);
}

// The picker's square for `avail` of width; orb: there is room for the orb beside it.
float64 picker_side(float64 avail, bool alpha, bool& orb) {
    float64 bars = (alpha ? 2.0 : 1.0) * 32.0;
    float64 side = avail - bars;
    if (side > 220.0) side = 220.0;
    if (side < 80.0) side = 80.0;
    side = floor(side);
    orb = avail >= side + bars + 6.0 + 84.0;
    return side;
}

// The picker: the saturation / value square glowing in the color picked (not in a popup), the hue
// bar, the alpha bar and - where there is room - an orb of the color with its code. The knobs
// glide where a click sends them and swell while dragged; a click ripples out from where it lands.
bool picker_body(uint64 id, float64 x, float64 y, float64 avail, color& value, bool alpha, bool popup) {
    bool orb = false;
    float64 S = picker_side(avail, alpha, orb);
    x = floor(x + 0.5);
    y = floor(y + 0.5);
    // the color as hue, saturation and value - keeping the hue and saturation it had where it has none
    float64 h = 0.0, sat = 0.0, v = 0.0;
    rgb_to_hsv(value, h, sat, v);
    float64 ch = sget(kid(id, 1), h), cs = sget(kid(id, 2), sat), cv = sget(kid(id, 3), v);
    if (sget(kid(id, 4), 0.0) < 0.5) { ch = h; cs = sat; cv = v; sset(kid(id, 4), 1.0); }
    else {
        color back = hsv_to_rgb(ch, cs, cv);
        if (back.r != value.r || back.g != value.g || back.b != value.b) {
            if (sat > 0.0001 && v > 0.0001) ch = h;
            if (v > 0.0001) cs = sat;
            cv = v;
        }
    }
    float64 bar = 18.0, over = 4.0, step = 6.0, ends = 9.0, run = S - 18.0, in_sv = 18.0, run_sv = S - 36.0;
    float64 hue_x = x + S + step + over, al_x = hue_x + bar + over + step + over;
    float64 a_now = alpha ? static_cast<float64>(value.a) / 255.0 : 1.0;
    bool changed = false, hot = false, held_sv = false, held_hue = false, held_al = false;
    click_behavior(kid(id, 10), x, y, S, S, hot, held_sv);
    click_behavior(kid(id, 11), hue_x - over, y, bar + over * 2.0, S, hot, held_hue);
    if (alpha) click_behavior(kid(id, 12), al_x - over, y, bar + over * 2.0, S, hot, held_al);
    // a press: a ripple from where it landed (four at a time)
    bool any = held_sv || held_hue || held_al;
    if (any && sget(kid(id, 13), 0.0) < 0.5) {
        int64 slot = static_cast<int64>(sget(kid(id, 14), 0.0)) % 4;
        sset(kid(id, 14), static_cast<float64>(slot + 1));
        sset(kid(id, static_cast<uint64>(20 + slot * 4)), mouse.x - x);
        sset(kid(id, static_cast<uint64>(21 + slot * 4)), mouse.y - y);
        sset(kid(id, static_cast<uint64>(22 + slot * 4)), clock_s);
        sset(kid(id, static_cast<uint64>(23 + slot * 4)), held_sv ? 0.0 : (held_hue ? 1.0 : 2.0));
    }
    sset(kid(id, 13), any ? 1.0 : 0.0);
    if (held_sv) {
        cs = clampf((mouse.x - x - in_sv) / run_sv, 0.0, 1.0);
        cv = 1.0 - clampf((mouse.y - y - in_sv) / run_sv, 0.0, 1.0);
        changed = true;
    }
    if (held_hue) {
        ch = clampf((mouse.y - y - ends) / run, 0.0, 0.9999);
        changed = true;
    }
    if (held_al) {
        a_now = 1.0 - clampf((mouse.y - y - ends) / run, 0.0, 1.0);
        changed = true;
    }
    sset(kid(id, 1), ch);
    sset(kid(id, 2), cs);
    sset(kid(id, 3), cv);
    if (changed) {
        color next = hsv_to_rgb(ch, cs, cv);
        value = color(next.r, next.g, next.b, alpha ? static_cast<uint8>(a_now * 255.0 + 0.5) : value.a);
    }
    float64 sx = spring(kid(id, 40), cs, 0.16, 1.0), vy = spring(kid(id, 41), 1.0 - cv, 0.16, 1.0);
    float64 hy = spring(kid(id, 42), ch, 0.16, 1.0), ay = spring(kid(id, 43), 1.0 - a_now, 0.16, 1.0);
    float64 swell_sv = spring_bouncy(kid(id, 44), held_sv ? 1.0 : 0.0), swell_hue = spring_bouncy(kid(id, 45), held_hue ? 1.0 : 0.0);
    float64 swell_al = spring_bouncy(kid(id, 46), held_al ? 1.0 : 0.0);
    color picked = color(value.r, value.g, value.b, 255), hue = hsv_to_rgb(hy, 1.0, 1.0);
    color white = color(255, 255, 255, 255), black = color(0, 0, 0, 255);
    bool fine = paint_ready();

    // the square: a band all round of the run's edge colors, the run's colors inside
    float64 x0 = x + in_sv, x1 = x + S - in_sv, y0 = y + in_sv, y1 = y + S - in_sv, rr = theme.rounding;
    if (fine) {
        if (!popup) {
            Style halo = style_solid(picked, rr - 2.0);
            halo.shadow = with_alpha(picked, 0.75);
            halo.shadow_blur = 16.0;
            paint_rect(x + 2.0, y + 2.0, S - 4.0, S - 4.0, halo);
        }
        paint_piece(x, y, in_sv, in_sv, style_solid(white, 0.0), rr, 0.0, 0.0, 0.0);
        paint_piece(x0, y, run_sv, in_sv, style_grad(white, hue, 0.0), 0.0, 0.0, 0.0, 0.0);
        paint_piece(x1, y, in_sv, in_sv, style_solid(hue, 0.0), 0.0, rr, 0.0, 0.0);
        paint_piece(x, y0, in_sv, run_sv, style_grad(white, black, 90.0), 0.0, 0.0, 0.0, 0.0);
        paint_piece(x0, y0, run_sv, run_sv, style_grad(white, hue, 0.0), 0.0, 0.0, 0.0, 0.0);
        paint_piece(x0, y0, run_sv, run_sv, style_grad(color(0, 0, 0, 0), black, 90.0), 0.0, 0.0, 0.0, 0.0);
        paint_piece(x1, y0, in_sv, run_sv, style_grad(hue, black, 90.0), 0.0, 0.0, 0.0, 0.0);
        paint_piece(x, y1, S, in_sv, style_solid(black, 0.0), 0.0, 0.0, rr, rr);
        Style edge = style_solid(color(0, 0, 0, 0), rr);
        edge.stroke = ink_a(0.12);
        edge.stroke_w = 1.0;
        paint_rect(x, y, S, S, edge);
    } else {
        fill(x, y, S, S, hue, 0.0);
        int64 across = ramp_texture(false), down = ramp_texture(true);
        if (across != 0) render::draw_texture(across, 0, vec2(x, y), vec2(S, S), faded(white));
        if (down != 0) render::draw_texture(down, 0, vec2(x, y), vec2(S, S), faded(black));
        outline(x, y, S, S, ink_a(0.12), 0.0);
    }
    // the hue along the knobs' run, each end the color of the run's end
    if (fine) {
        paint_piece(hue_x, y, bar, ends, style_solid(hsv_to_rgb(0.0, 1.0, 1.0), 0.0), ends, ends, 0.0, 0.0);
        float64 from = y + ends;
        for (int64 i = 0; i < 6; i += 1) {
            float64 a = static_cast<float64>(i) / 6.0, z = static_cast<float64>(i + 1) / 6.0;
            float64 to = i == 5 ? y + S - ends : floor(y + ends + run * z + 0.5);
            paint_piece(hue_x, from, bar, to - from, style_grad(hsv_to_rgb(a, 1.0, 1.0), hsv_to_rgb(z > 0.9999 ? 0.9999 : z, 1.0, 1.0), 90.0), 0.0, 0.0, 0.0, 0.0);
            from = to;
        }
        paint_piece(hue_x, y + S - ends, bar, ends, style_solid(hsv_to_rgb(0.9999, 1.0, 1.0), 0.0), 0.0, 0.0, ends, ends);
    } else {
        for (int64 i = 0; i < 48; i += 1)
            fill(hue_x, y + S * static_cast<float64>(i) / 48.0, bar, S / 48.0 + 1.0, hsv_to_rgb((static_cast<float64>(i) + 0.5) / 48.0, 1.0, 1.0), 0.0);
    }
    if (alpha) {
        fill(al_x, y, bar, S, color(237, 237, 237, 255), ends);
        checker_cells(al_x, y, bar, S, ends, 5.0, al_x);
        if (fine) {
            paint_piece(al_x, y, bar, ends, style_solid(picked, 0.0), ends, ends, 0.0, 0.0);
            paint_piece(al_x, y + ends, bar, S - ends * 2.0, style_grad(picked, with_alpha(picked, 0.0), 90.0), 0.0, 0.0, 0.0, 0.0);
        } else fill(al_x, y, bar, S * 0.5, with_alpha(picked, 0.7), ends);
        outline(al_x, y, bar, S, ink_a(0.12), ends);
    }
    // ripples where it was clicked: a ring spreading out and fading, inside what was clicked
    for (int64 slot = 0; slot < 4; slot += 1) {
        float64 born = sget(kid(id, static_cast<uint64>(22 + slot * 4)), -10.0), age = (clock_s - born) / 0.7;
        if (age < 0.0 || age >= 1.0) continue;
        float64 where = sget(kid(id, static_cast<uint64>(23 + slot * 4)), 0.0);
        float64 cx = where < 0.5 ? x : (where < 1.5 ? hue_x : al_x), cw = where < 0.5 ? S : bar;
        if (!clip_begin(cx, y, cw, S, !popup)) continue;
        float64 ease = 1.0 - (1.0 - age) * (1.0 - age) * (1.0 - age);
        vec2 at = vec2(x + sget(kid(id, static_cast<uint64>(20 + slot * 4)), 0.0), y + sget(kid(id, static_cast<uint64>(21 + slot * 4)), 0.0));
        circle(at, 6.0 + 64.0 * ease, with_alpha(white, 0.85 * (1.0 - age) * (1.0 - age)), 2.0 * (1.0 - age) + 0.5, false);
        render::clip_pop();
    }
    // the knobs: the color under them, a white rim to find them by; they lift as they swell
    float64 sw = clampf(swell_sv, 0.0, 1.3), R = 11.0 + 7.0 * sw;
    float64 kx = x + in_sv + run_sv * sx, ky = y + in_sv + run_sv * vy;
    Style knob = style_solid(hsv_to_rgb(hy, clampf(sx, 0.0, 1.0), 1.0 - clampf(vy, 0.0, 1.0)), R);
    knob.stroke = with_alpha(white, 0.92);
    knob.stroke_w = 1.5;
    knob.shadow = with_alpha(black, 0.32 + 0.12 * clampf(sw, 0.0, 1.0));
    knob.shadow_blur = 8.0 + 10.0 * sw;
    knob.shadow_y = 2.0 + 5.0 * sw;
    paint_rect(kx - R, ky - R, R * 2.0, R * 2.0, knob);
    for (int64 which = 0; which < (alpha ? 2 : 1); which += 1) {
        float64 bx = which == 0 ? hue_x : al_x, at = which == 0 ? hy : ay, swell = clampf(which == 0 ? swell_hue : swell_al, 0.0, 1.3);
        float64 by = y + ends + run * at, half = 6.0 + 4.0 * swell;
        color under = which == 0 ? hue : mix(color(213, 213, 213, 255), picked, 1.0 - clampf(ay, 0.0, 1.0));
        Style lens = style_solid(under, half);
        lens.stroke = with_alpha(white, 0.92);
        lens.stroke_w = 1.5;
        lens.shadow = with_alpha(black, 0.32 + 0.12 * clampf(swell, 0.0, 1.0));
        lens.shadow_blur = 8.0 + 10.0 * swell;
        lens.shadow_y = 2.0 + 5.0 * swell;
        paint_rect(bx - over - 2.0 * swell, by - half, bar + (over + 2.0 * swell) * 2.0, half * 2.0, lens);
    }
    // the orb: the color as it is on its left, over a checkerboard with its alpha on its right;
    // its code and channels under it. It leans in while a knob is dragged.
    if (orb) {
        float64 lean = swell_sv > swell_hue ? swell_sv : swell_hue;
        if (alpha && swell_al > lean) lean = swell_al;
        float64 orr = 42.0 * (1.0 + 0.04 * lean);
        float64 ocx = floor((alpha ? al_x : hue_x) + bar + over + step + 42.0 + 0.5), ocy = y + 42.0;
        color shown = color(value.r, value.g, value.b, static_cast<uint8>(a_now * 255.0 + 0.5));
        if (fine) {
            Style halo = style_solid(picked, orr - 2.0);
            halo.shadow = with_alpha(picked, 0.7);
            halo.shadow_blur = 14.0;
            paint_rect(ocx - orr + 2.0, ocy - orr + 2.0, orr * 2.0 - 4.0, orr * 2.0 - 4.0, halo);
            halo.shadow = with_alpha(black, 0.3);
            halo.shadow_y = 5.0;
            paint_rect(ocx - orr + 2.0, ocy - orr + 2.0, orr * 2.0 - 4.0, orr * 2.0 - 4.0, halo);
            paint_piece(ocx - orr, ocy - orr, orr, orr * 2.0, style_solid(picked, 0.0), orr, 0.0, 0.0, orr);
            if (shown.a < 255) {
                paint_piece(ocx, ocy - orr, orr, orr * 2.0, style_solid(color(237, 237, 237, 255), 0.0), 0.0, orr, orr, 0.0);
                checker_cells(ocx - orr, ocy - orr, orr * 2.0, orr * 2.0, orr, 7.0, ocx);
            }
            paint_piece(ocx, ocy - orr, orr, orr * 2.0, style_solid(shown, 0.0), 0.0, orr, orr, 0.0);
            Style rim = style_solid(color(0, 0, 0, 0), orr);
            rim.stroke = with_alpha(white, 0.35);
            rim.stroke_w = 1.0;
            paint_rect(ocx - orr, ocy - orr, orr * 2.0, orr * 2.0, rim);
        } else {
            circle(vec2(ocx, ocy), orr, picked, 1.0, true);
            circle(vec2(ocx, ocy), orr, ink_a(0.2), 1.0, false);
        }
        std::string code = hex_text(shown, shown.a < 255);
        float64 th = render::get_text_size(font, "Ag", 13.0).y, ty = ocy + 42.0 + 22.0;
        text_px(code, ocx - render::get_text_size(font, code, 13.0).x * 0.5, ty - th * 0.5, ink_a(0.9), 13.0);
        const std::string names[3] = {"R", "G", "B"};
        int64 parts[3] = {static_cast<int64>(value.r), static_cast<int64>(value.g), static_cast<int64>(value.b)};
        for (uint64 i = 0; i < 3; i += 1) {
            ty += 20.0;
            std::string number = std::to_string(parts[i]);
            float64 nw = render::get_text_size(font, "000", 12.5).x, lw = render::get_text_size(font, "R ", 12.5).x;
            float64 left = ocx - (lw + nw) * 0.5;
            text_px(names[i], left, ty - th * 0.5, ink_a(0.55), 12.5);
            text_px(number, left + lw + nw - render::get_text_size(font, number, 12.5).x, ty - th * 0.5, ink_a(0.55), 12.5);
        }
    }
    return changed;
}

// A color picker in the page. With `alpha` it has the alpha bar too.
bool color_picker(const std::string& label_text, color& value, bool alpha = true) {
    uint64 id = widget_id(label_text);
    float64 x = cur_x + 12.0, y = cur_y, avail = cur_w - 12.0;
    bool orb = false;
    float64 S = picker_side(avail, alpha, orb);
    row_pending = false;
    cur_y += S + theme.gap;
    if (y > clip_bottom || y + S < clip_top) return false;
    return picker_body(id, x, y, avail, value, alpha, false);
}

std::string hex_buf = "";
uint64 hex_owner = 0;
bool pick_alpha = false;

// A swatch and the hex code: the swatch opens a picker under it, the code can be typed.
bool color_edit(const std::string& label_text, color& value, bool alpha = false) {
    uint64 id = widget_id(label_text);
    if (!row_pending && visible(label_text).size() != 0) row(label_text, "");
    float64 x, y, w, h;
    if (!take_control(156.0, x, y, w, h)) { w = 156.0; h = 30.0; place(w, h, x, y); }
    bool changed = false;
    color before = value;
    bool is_open = popup_open && popup_kind == 2 && popup_id == id;
    if (is_open && (pick_color.r != value.r || pick_color.g != value.g || pick_color.b != value.b || pick_color.a != value.a))
        value = color(pick_color.r, pick_color.g, pick_color.b, alpha ? pick_color.a : value.a);
    // the swatch
    bool hot, held;
    if (click_behavior(id, x, y, 30.0, h, hot, held)) {
        if (is_open) popup_open = false;
        else {
            popup_start(id, 2, x, y + h + 6.0, 220.0 + (alpha ? 64.0 : 32.0) + 12.0);
            pick_color = alpha ? value : color(value.r, value.g, value.b, 255);
            pick_alpha = alpha;
            sset(kid(id ^ SALT_POP, 4), 0.0);
        }
    }
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), grow = 0.6 * hover;
    draw_swatch(x - grow, y - grow, 30.0 + grow * 2.0, h + grow * 2.0, 6.0, alpha ? value : color(value.r, value.g, value.b, 255), hover);
    // the hex code: typed, it takes the color when it parses
    uint64 hid = kid(id, 2);
    float64 fx = x + 36.0, fw = w - 36.0;
    std::string code = focus_id == hid && ed_buf_id == hid ? ed_buf : hex_text(value, alpha);
    bool entered = false;
    if (edit_text(hid, fx, y, fw, h, code, EDIT_HEX, "", 6.0, 9, entered)) parse_hex(code, value, alpha);
    if (focus_id == hid) { ed_buf = code; ed_buf_id = hid; }
    if (entered) focus_id = 0;
    changed = value.r != before.r || value.g != before.g || value.b != before.b || value.a != before.a;
    if (changed && is_open) pick_color = alpha ? value : color(value.r, value.g, value.b, 255);
    return changed;
}

// A swatch to press: in a row a control (30 x 30), else `size` square. `current` rings it. An inline item.
bool color_button(const std::string& name, color c, float64 size, bool current) {
    uint64 id = widget_id(name);
    float64 x, y, w, h, radius = 6.0;
    if (!take_control(30.0, x, y, w, h)) {
        w = size > 0.0 ? size : 36.0;
        h = w;
        place(w, h, x, y);
        radius = theme.rounding < h * 0.5 ? theme.rounding : h * 0.5;
    }
    bool hot, held;
    bool clicked = click_behavior(id, x, y, w, h, hot, held);
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), press = spring_snappy(kid(id, 1), held ? 1.0 : 0.0);
    float64 on = clampf(spring_bouncy(id ^ SALT_IND, current ? 1.0 : 0.0), 0.0, 1.3);
    float64 grow = w * 0.5 * (0.04 * hover - 0.06 * press);
    draw_swatch(x - grow, y - grow, w + grow * 2.0, h + grow * 2.0, radius, c, hover);
    if (on > 0.02) outline_w(x - 4.0 * on, y - 4.0 * on, w + 8.0 * on, h + 8.0 * on, with_alpha(theme.accent, on), radius + 4.0, 2.0);
    return clicked;
}

// ----------------------------------------------------------------------------
// Lists, tables and plots
// ----------------------------------------------------------------------------

void card(float64 x, float64 y, float64 w, float64 h) {
    fill(x, y, w, h, theme.surface, theme.rounding);
    outline(x, y, w, h, with_alpha(theme.text, 0.08), theme.rounding);
}

// One line that can be chosen, at a place: its surface, the accent's mark at its left while chosen.
bool selectable_at(uint64 id, float64 x, float64 y, float64 w, float64 h, const std::string& s, const std::string& icon_name, bool selected) {
    bool hot, held;
    bool clicked = click_behavior(id, x, y, w, h, hot, held);
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), sel = clampf(spring_smooth(id ^ SALT_IND, selected ? 1.0 : 0.0), 0.0, 1.0);
    float64 press = spring_snappy(kid(id, 1), held ? 1.0 : 0.0);
    float64 shade = 0.045 * hover + 0.07 * sel + 0.03 * press;
    if (shade > 0.002) fill(x, y, w, h, ink_a(shade), theme.rounding < h * 0.5 ? theme.rounding : h * 0.5);
    if (sel > 0.004) fill(x + 4.0, y + h * 0.5 - 8.0 * sel, 2.5, 16.0 * sel, theme.accent, 1.25);
    float64 tx = x + 12.0;
    if (icon_name.size() != 0) {
        icon(icon_name, tx + 9.0, y + h * 0.5, 18.0, mix(ink_a(0.6 + 0.3 * hover), theme.accent, sel));
        tx += 28.0;
    }
    text_in_row(s, tx, y, h, ink_a(0.80 + 0.15 * (sel > hover ? sel : hover)));
    return clicked;
}

// A list in a framed panel `rows` items high; it scrolls when there are more.
bool list_box(const std::string& label_text, const std::vector<std::string>& items, int64& index, int64 rows) {
    uint64 id = widget_id(label_text);
    float64 item = 34.0, pitch = 40.0, h = 6.0 + static_cast<float64>(rows) * pitch, x = cur_x, w = cur_w, y = cur_y;
    cur_y += h + theme.gap;
    row_pending = false;
    fill(x, y, w, h, ink_a(0.03), 18.0);
    outline(x, y, w, h, ink_a(0.08), 18.0);
    float64 content = 6.0 + static_cast<float64>(items.size()) * pitch;
    float64 max_scroll = content > h ? content - h : 0.0, target = sget(id ^ SALT_SCROLL, 0.0);
    if (max_scroll > 0.0 && scroll_delta != 0.0 && hovered(x, y, w, h)) {
        target -= scroll_delta * pitch;
        scroll_delta = 0.0;  // the page under it stays put
    }
    target = clampf(target, 0.0, max_scroll);
    if (max_scroll > 0.0) {
        float64 dragged = scroll_bar(kid(id ^ SALT_SCROLL, 1), x + w - 5.0, y + 12.0, h - 24.0, h / content, 20.0, max_scroll, sget(kid(id, 1) ^ SALT_ANIM, target), target, ink_a(0.20));
        if (dragged != target) { target = dragged; spring_reset(kid(id, 1), target); }  // it follows the pointer at once
    }
    sset(id ^ SALT_SCROLL, target);
    float64 scroll = floor(spring_snappy(kid(id, 1), target) + 0.5);
    float64 saved_top = clip_top, saved_bottom = clip_bottom;
    bool changed = false;
    if (!clip_begin(x, y + 1.0, w, h - 2.0, true)) return false;
    if (y + 1.0 > clip_top) clip_top = y + 1.0;
    if (y + h - 1.0 < clip_bottom) clip_bottom = y + h - 1.0;
    for (uint64 i = 0; i < items.size(); i += 1) {
        float64 iy = y + 6.0 + static_cast<float64>(i) * pitch - scroll;
        if (iy + item < clip_top || iy > clip_bottom) continue;
        if (selectable_at(id ^ ((i + 1) * GOLDEN), x + 6.0, iy, w - 12.0, item, items[i], "", index == static_cast<int64>(i)) && index != static_cast<int64>(i)) {
            index = static_cast<int64>(i);
            changed = true;
        }
    }
    render::clip_pop();
    clip_top = saved_top;
    clip_bottom = saved_bottom;
    return changed;
}

// Table: click a header to sort by it (again: the other way round); drag the border between two
// headers to resize them. The caller sorts its own rows when table_sort_changed(); rows given a
// key travel to their new places.
//
//   if (eui::begin_table("##files", names, weights)) {
//       if (eui::table_sort_changed()) sort_my_rows(eui::table_sort_column(), eui::table_sort_ascending());
//       for (...) { eui::table_row_key(i); eui::table_cell(a, eui::theme.text); eui::table_cell(b, eui::theme.text_muted); }
//       eui::end_table();
//   }
uint64 table_id = 0;
std::vector<float64> table_xs, table_ws;
float64 table_x = 0, table_w = 0, table_top = 0, table_row_y = 0, table_y = 0;
int64 table_col = 0, table_rows = 0, table_sort = -1, table_last_rows = 0;
bool table_changed = false, table_asc = true;

bool begin_table(const std::string& name, const std::vector<std::string>& columns, const std::vector<float64>& weights) {
    uint64 n = columns.size();
    if (n == 0) return false;
    table_id = widget_id(name);
    row_pending = false;
    float64 x = cur_x, w = cur_w, y = cur_y, head = 36.0;
    std::vector<float64> ws;
    float64 total = 0.0;
    for (uint64 i = 0; i < n; i += 1) {
        float64 wv = sget(table_id ^ ((i + 1) * GOLDEN) ^ SALT_W, i < weights.size() ? weights[i] : 1.0);
        ws.push_back(wv);
        total += wv;
    }
    // the borders between the headers, before the headers themselves: they win the press
    std::vector<float64> border_lit;
    float64 at = x;
    for (uint64 i = 0; i + 1 < n; i += 1) {
        float64 left = at;
        at += w * ws[i] / total;
        float64 right = at + w * ws[i + 1] / total;
        uint64 grip = table_id ^ ((i + 1) * GOLDEN) ^ SALT_CLOSE;
        bool hot, held;
        click_behavior(grip, at - 5.0, y + 6.0, 10.0, head - 12.0, hot, held);
        if (held) {
            float64 nx = clampf(mouse.x, left + 48.0, right - 48.0);
            if (right - left > 96.0) {
                ws[i] = (nx - left) / w * total;
                ws[i + 1] = (right - nx) / w * total;
                sset(table_id ^ ((i + 1) * GOLDEN) ^ SALT_W, ws[i]);
                sset(table_id ^ ((i + 2) * GOLDEN) ^ SALT_W, ws[i + 1]);
                at = nx;
            }
        }
        border_lit.push_back(spring_snappy(grip, held || hot ? 1.0 : 0.0));
    }
    table_xs.clear();
    table_ws.clear();
    at = x;
    for (uint64 i = 0; i < n; i += 1) {
        float64 cw = w * ws[i] / total;
        table_xs.push_back(at);
        table_ws.push_back(cw);
        at += cw;
    }
    table_sort = static_cast<int64>(sget(table_id ^ SALT_K, -1.0));
    table_asc = sget(table_id ^ SALT_PREV, 1.0) > 0.5;
    table_changed = false;
    float64 small = 13.0, th = render::get_text_size(font, "Ag", small).y;
    for (uint64 i = 0; i < n; i += 1) {
        uint64 cell = table_id ^ ((i + 1) * GOLDEN);
        bool hot, held;
        if (click_behavior(cell, table_xs[i], y, table_ws[i], head, hot, held)) {
            if (table_sort == static_cast<int64>(i)) table_asc = !table_asc;
            else { table_sort = static_cast<int64>(i); table_asc = true; }
            sset(table_id ^ SALT_K, static_cast<float64>(table_sort));
            sset(table_id ^ SALT_PREV, table_asc ? 1.0 : 0.0);
            table_changed = true;
        }
        float64 hover = spring_snappy(cell, hot ? 1.0 : 0.0), press = spring_snappy(kid(cell, 3), held ? 1.0 : 0.0);
        float64 on = clampf(spring_smooth(kid(cell, 1), table_sort == static_cast<int64>(i) ? 1.0 : 0.0), 0.0, 1.0);
        if (hover + press > 0.004) fill(table_xs[i] + 3.0, y + 4.0, table_ws[i] - 6.0, head - 8.0, ink_a(0.04 * hover + 0.03 * press), 6.0);
        float64 lw = render::get_text_size(font, columns[i], small).x;
        if (lw > table_ws[i] - 40.0) lw = table_ws[i] - 40.0;
        text_px(columns[i], table_xs[i] + 12.0, y + (head - th) * 0.5, mix(ink_a(0.55 + 0.2 * hover), ink_a(0.92), on), small);
        if (on > 0.004) icon(table_asc ? "chevron-up" : "chevron-down", table_xs[i] + 12.0 + lw + 12.0, y + head * 0.5, 14.0, with_alpha(theme.accent, on));
    }
    for (uint64 i = 0; i + 1 < n; i += 1) {
        float64 lit = border_lit[i], bx = floor(table_xs[i + 1] + 0.5);
        fill(bx, y + 10.0 - 3.0 * lit, 1.0 + lit, head - 20.0 + 6.0 * lit, mix(ink_a(0.10), theme.accent, lit), 0.0);
    }
    fill(x + 12.0, y + head, w - 24.0, 1.0, ink_a(0.10), 0.0);
    table_x = x;
    table_w = w;
    table_top = y;
    table_last_rows = static_cast<int64>(sget(table_id ^ SALT_CONTENT, 0.0));
    table_rows = 0;
    table_col = 0;
    table_y = head + 2.0;
    cur_y = y + table_y;
    table_row_y = cur_y;
    return true;
}

bool table_sort_changed() { return table_changed; }
int64 table_sort_column() { return table_sort; }
bool table_sort_ascending() { return table_asc; }

// The next row. A row with a key (0 or more) glides to its place when the order changes.
void table_row_key(int64 key) {
    float64 h = 34.0, top = table_y;
    if (key >= 0) top = spring_smooth(table_id ^ (static_cast<uint64>(key + 1) * GOLDEN) ^ SALT_HUE, table_y);
    table_y += h;
    cur_y = table_top + table_y;
    table_row_y = floor(table_top + top + 0.5);
    table_col = 0;
    uint64 id = key >= 0 ? table_id ^ (static_cast<uint64>(key + 1) * GOLDEN) ^ SALT_IND : table_id ^ (static_cast<uint64>(table_rows + 1) * GOLDEN) ^ SALT_POP;
    float64 hover = spring_snappy(id, active_id == 0 && hovered(table_x, table_row_y, table_w, h) ? 1.0 : 0.0);
    float64 shade = (table_rows % 2 == 1 ? 0.02 : 0.0) + 0.035 * hover;
    if (shade > 0.002) {
        // the last row's corners are the frame's
        float64 r = table_rows + 1 == table_last_rows ? theme.rounding : 0.0;
        if (r > 0.0 && paint_ready()) paint_piece(table_x, table_row_y, table_w, h, style_solid(ink_a(shade), 0.0), 0.0, 0.0, r, r);
        else fill(table_x, table_row_y, table_w, h, ink_a(shade), 0.0);
    }
    table_rows += 1;
}

void table_row() { table_row_key(-1); }

void table_cell(const std::string& s, color c) {
    if (table_col < static_cast<int64>(table_xs.size())) {
        uint64 i = static_cast<uint64>(table_col);
        float64 cx = table_xs[i] + 12.0, cw = table_ws[i] - 18.0;
        if (text_size(s).x <= cw) text_in_row(s, cx, table_row_y, 34.0, c);
        else if (clip_begin(cx - 2.0, table_row_y, cw + 4.0, 34.0, true)) {
            text_in_row(s, cx, table_row_y, 34.0, c);
            render::clip_pop();
        }
    }
    table_col += 1;
}

void end_table() {
    sset(table_id ^ SALT_CONTENT, static_cast<float64>(table_rows));
    outline(table_x, table_top, table_w, table_y, ink_a(0.08), theme.rounding);
    cur_y = table_top + table_y + theme.gap;
}

const uint64 SALT_PLOT = 0x6b2f9d1c53e8a047ULL, SALT_LAST = 0x35c8e1a94f7b2d60ULL;

// The value under the pointer in a pill over the plot.
void plot_pill(float64 cx, float64 cy, float64 left, float64 right, float64 v) {
    std::string shown = format_number(v, 2);
    vec2 size = render::get_text_size(font, shown, 12.0);
    float64 bw = size.x + 14.0;
    cx = clampf(cx, left + bw * 0.5, right - bw * 0.5);
    Style pill = style_solid(theme.accent, 6.0);
    pill.shadow = color(0, 0, 0, 64);
    pill.shadow_blur = 8.0;
    pill.shadow_y = 2.0;
    paint_rect(floor(cx - bw * 0.5 + 0.5), floor(cy - 10.0 + 0.5), bw, 20.0, pill);
    text_px(shown, cx - size.x * 0.5, cy - size.y * 0.5, theme.accent_text, 12.0);
}

// A line or a bar per value. hi <= lo: the scale follows the data. The values as drawn glide to
// the new ones; a line whose values moved left by one (a new one in at the right) slides over.
void plot_common(uint64 id, bool bars, const std::vector<float64>& values, float64 height, float64 lo_in, float64 hi_in) {
    float64 x = cur_x, y = cur_y, w = cur_w;
    cur_y += height + theme.gap;
    row_pending = false;
    int64 n = static_cast<int64>(values.size());
    bool fresh = static_cast<int64>(sget(id ^ SALT_K, -1.0)) != n;
    float64 scroll = sget(kid(id, 70), 0.0);
    if (fresh) {
        for (int64 i = 0; i < n; i += 1) {
            sset(id ^ (static_cast<uint64>(i + 1) * GOLDEN) ^ SALT_PLOT, values[static_cast<uint64>(i)]);
            sset(id ^ (static_cast<uint64>(i + 1) * GOLDEN) ^ SALT_LAST, values[static_cast<uint64>(i)]);
        }
        sset(id ^ SALT_PLOT, n > 0 ? values[0] : 0.0);
        sset(id ^ SALT_K, static_cast<float64>(n));
        scroll = 0.0;
    } else {
        bool same = true, shifted = n > 2 && !bars;
        for (int64 i = 0; i < n; i += 1) {
            float64 was = sget(id ^ (static_cast<uint64>(i + 1) * GOLDEN) ^ SALT_LAST, 0.0);
            if (was != values[static_cast<uint64>(i)]) same = false;
            if (i + 1 < n && values[static_cast<uint64>(i)] != sget(id ^ (static_cast<uint64>(i + 2) * GOLDEN) ^ SALT_LAST, 0.0)) shifted = false;
        }
        if (!same) {
            if (shifted) {
                sset(id ^ SALT_PLOT, sget(id ^ GOLDEN ^ SALT_PLOT, 0.0));
                for (int64 i = 0; i + 1 < n; i += 1)
                    sset(id ^ (static_cast<uint64>(i + 1) * GOLDEN) ^ SALT_PLOT, sget(id ^ (static_cast<uint64>(i + 2) * GOLDEN) ^ SALT_PLOT, 0.0));
                sset(id ^ (static_cast<uint64>(n) * GOLDEN) ^ SALT_PLOT, values[static_cast<uint64>(n - 1)]);
                scroll = scroll + 1.0 < 3.0 ? scroll + 1.0 : 3.0;
                float64 last_shift = sget(kid(id, 75), -1.0);
                if (last_shift >= 0.0) {
                    float64 rate = 1.0 / clampf(clock_s - last_shift, 0.03, 2.0), old = sget(kid(id, 76), 0.0);
                    sset(kid(id, 76), old > 0.0 ? (old + rate) * 0.5 : rate);
                }
                sset(kid(id, 75), clock_s);
            }
            for (int64 i = 0; i < n; i += 1) sset(id ^ (static_cast<uint64>(i + 1) * GOLDEN) ^ SALT_LAST, values[static_cast<uint64>(i)]);
        }
    }
    if (scroll > 0.0) {
        float64 rate = sget(kid(id, 76), 0.0);
        scroll -= (rate > 0.0 ? rate : 4.0) * (scroll > 1.0 ? scroll : 1.0) * dt;
        if (scroll < 0.0) scroll = 0.0;
    }
    sset(kid(id, 70), scroll);
    float64 k = 1.0 - exp(-dt / 0.09), lo = 1e30, hi = -1e30;
    std::vector<float64> shown;
    for (int64 i = 0; i < n; i += 1) {
        uint64 key = id ^ (static_cast<uint64>(i + 1) * GOLDEN) ^ SALT_PLOT;
        float64 v = sget(key, values[static_cast<uint64>(i)]);
        v += (values[static_cast<uint64>(i)] - v) * k;
        sset(key, v);
        shown.push_back(v);
        if (values[static_cast<uint64>(i)] < lo) lo = values[static_cast<uint64>(i)];
        if (values[static_cast<uint64>(i)] > hi) hi = values[static_cast<uint64>(i)];
    }
    if (n == 0) { lo = 0.0; hi = 1.0; }
    if (hi_in > lo_in) { lo = lo_in; hi = hi_in; }
    else {
        float64 pad = (hi - lo) * 0.1;
        if (pad < 0.001) pad = 0.001;
        if (!bars) lo -= pad;
        else if (lo > 0.0) lo = 0.0;
        hi += pad;
    }
    float64 L = spring_smooth(kid(id, 71), lo), H = spring_smooth(kid(id, 72), hi);
    if (H < L + 0.000001) H = L + 0.000001;
    fill(x, y, w, height, ink_a(0.03), 18.0);
    outline(x, y, w, height, ink_a(0.08), 18.0);
    float64 ix = x + 14.0, iy = y + 16.0, iw = w - 28.0, ih = height - 30.0;
    // three faint lines across, the range at the left
    for (int64 i = 0; i <= 2; i += 1) fill(ix, floor(iy + ih * static_cast<float64>(i) / 2.0 + 0.5), iw, 1.0, ink_a(0.05), 0.0);
    float64 th = render::get_text_size(font, "0", 11.0).y;
    text_px(format_number(H, 2), ix + 2.0, iy - 7.0 - th * 0.5, ink_a(0.36), 11.0);
    text_px(format_number(L, 2), ix + 2.0, iy + ih - 7.0 - th * 0.5, ink_a(0.36), 11.0);
    if (n <= 0) return;
    bool over = active_id == 0 && hovered(x, y, w, height);
    float64 hs = clampf(spring_snappy(kid(id, 73), over ? 1.0 : 0.0), 0.0, 1.0);
    float64 base_alpha = global_alpha;
    if (!bars) {
        float64 step = iw / static_cast<float64>(n > 1 ? n - 1 : 1);
        // the points `scroll` values right of their places, the one before them off at the left
        std::vector<float64> px, py;
        for (int64 j = -1; j < n; j += 1) {
            float64 at = n > 1 ? ix + step * (static_cast<float64>(j) + scroll) : ix + iw * 0.5;
            if (at < ix - step || at > ix + iw + step) continue;
            float64 v = j < 0 ? sget(id ^ SALT_PLOT, shown[0]) : shown[static_cast<uint64>(j)];
            px.push_back(at);
            py.push_back(iy + ih - (v - L) / (H - L) * ih);
        }
        uint64 m = px.size();
        if (m >= 2) {
            // the area under it, fading down: in bands, each cut to its height
            int64 bands = 5;
            for (int64 b = 0; b < bands; b += 1) {
                float64 by = iy + ih * static_cast<float64>(b) / static_cast<float64>(bands), bh = ih / static_cast<float64>(bands);
                if (!clip_begin(ix, by, iw, bh + 0.5, true)) continue;
                color shade = faded(with_alpha(theme.accent, 0.30 * (1.0 - (static_cast<float64>(b) + 0.5) / static_cast<float64>(bands))));
                for (uint64 i = 0; i + 1 < m; i += 1) {
                    float64 topmost = py[i] < py[i + 1] ? py[i] : py[i + 1];
                    if (topmost > by + bh) continue;
                    std::vector<float32> quad;
                    poly_point(quad, px[i], py[i]);
                    poly_point(quad, px[i + 1], py[i + 1]);
                    poly_point(quad, px[i + 1], iy + ih);
                    poly_point(quad, px[i], iy + ih);
                    render::draw_polygon(quad, shade, 1.0, true);
                }
                render::clip_pop();
            }
            // the line, rounded through its points, a glow of it under it
            if (clip_begin(ix, y, iw, height, true)) {
                for (int64 pass = 0; pass < 2; pass += 1) {
                    color c = pass == 0 ? with_alpha(theme.accent, 0.14) : theme.accent;
                    float64 thick = pass == 0 ? 6.0 : 2.0;
                    vec2 prev = vec2(px[0], py[0]);
                    for (uint64 i = 0; i + 1 < m; i += 1) {
                        uint64 a = i == 0 ? 0 : i - 1, d = i + 2 < m ? i + 2 : m - 1;
                        for (int64 q = 1; q <= 4; q += 1) {
                            float64 t = static_cast<float64>(q) / 4.0, t2 = t * t, t3 = t2 * t;
                            float64 qy = 0.5 * ((2.0 * py[i]) + (py[i + 1] - py[a]) * t + (2.0 * py[a] - 5.0 * py[i] + 4.0 * py[i + 1] - py[d]) * t2 + (3.0 * py[i] - py[a] - 3.0 * py[i + 1] + py[d]) * t3);
                            vec2 p = vec2(px[i] + (px[i + 1] - px[i]) * t, qy);
                            line(prev, p, c, thick);
                            prev = p;
                        }
                    }
                }
                render::clip_pop();
            }
        }
        // the value under the pointer: a guide, a dot, the number (gliding from sample to sample)
        if (over) {
            float64 entry = clampf(floor((mouse.x - ix) / step - scroll + 0.5), 0.0, static_cast<float64>(n - 1));
            if (hs < 0.05) spring_reset(kid(id, 74), entry);
            sset(kid(id, 77), entry);
        }
        float64 fj = clampf(spring(kid(id, 74), sget(kid(id, 77), 0.0), 0.12, 1.0), 0.0, static_cast<float64>(n - 1));
        if (hs > 0.004) {
            uint64 j0 = static_cast<uint64>(floor(fj)), j1 = j0 + 1 < static_cast<uint64>(n) ? j0 + 1 : j0;
            float64 v = shown[j0] + (shown[j1] - shown[j0]) * (fj - floor(fj));
            vec2 at = vec2(n > 1 ? ix + step * (fj + scroll) : ix + iw * 0.5, iy + ih - (v - L) / (H - L) * ih);
            global_alpha = base_alpha * hs;
            fill(floor(at.x + 0.5), iy, 1.0, ih, ink_a(0.18), 0.0);
            circle(at, 5.0, with_alpha(theme.raised, 1.0), 1.0, true);
            circle(at, 3.5, theme.accent, 1.0, true);
            plot_pill(at.x, at.y - 22.0 > y + 12.0 ? at.y - 22.0 : y + 12.0, ix, ix + iw, v);
            global_alpha = base_alpha;
        }
        return;
    }
    float64 slot = iw / static_cast<float64>(n), gap = slot * 0.25 < 6.0 ? slot * 0.25 : 6.0;
    int64 hover_index = -1;
    if (over) {
        hover_index = static_cast<int64>(clampf((mouse.x - ix) / iw, 0.0, 0.9999) * static_cast<float64>(n));
        sset(kid(id, 77), static_cast<float64>(hover_index));
    }
    float64 zero = L > 0.0 ? L : 0.0, base = iy + ih - (zero - L) / (H - L) * ih;
    for (int64 i = 0; i < n; i += 1) {
        float64 x0 = ix + slot * static_cast<float64>(i) + gap * 0.5, bw = slot - gap;
        float64 yv = iy + ih - (shown[static_cast<uint64>(i)] - L) / (H - L) * ih;
        float64 lit = spring_snappy(id ^ (static_cast<uint64>(i + 1) * GOLDEN), i == hover_index ? 1.0 : 0.0);
        float64 top = yv < base - 1.0 ? yv : base - 1.0, r = bw * 0.5 < 4.0 ? bw * 0.5 : 4.0;
        Style st = style_grad(mix(theme.accent, theme.accent2, 0.35 * lit), with_alpha(theme.accent, 0.55 + 0.25 * lit), 90.0);
        paint_piece(floor(x0 + 0.5), top, floor(bw + 0.5), base - top, st, r, r, 0.0, 0.0);
    }
    if (hs > 0.004) {
        int64 hi_index = static_cast<int64>(sget(kid(id, 77), 0.0));
        if (hi_index >= 0 && hi_index < n) {
            float64 v = shown[static_cast<uint64>(hi_index)], yv = iy + ih - (v - L) / (H - L) * ih;
            global_alpha = base_alpha * hs;
            plot_pill(ix + slot * (static_cast<float64>(hi_index) + 0.5), yv - 16.0 > y + 12.0 ? yv - 16.0 : y + 12.0, ix, ix + iw, v);
            global_alpha = base_alpha;
        }
    }
}

// A line through the values. hi <= lo: the scale follows the data.
void plot_lines(const std::string& name, const std::vector<float64>& values, float64 height, float64 lo, float64 hi) {
    plot_common(widget_id(name), false, values, height > 0.0 ? height : 150.0, lo, hi);
}

// A bar per value.
void plot_bars(const std::string& name, const std::vector<float64>& values, float64 height, float64 lo, float64 hi) {
    plot_common(widget_id(name), true, values, height > 0.0 ? height : 150.0, lo, hi);
}

const std::string THEME_NOTES[8] = {"Monochrome, after hours", "Monochrome, daylight", "Green phosphor", "Magenta and cyan", "Retro terminal", "Cold blue", "Red alert", "Violet and teal"};

// A card that previews Cipher theme `index`; `current` rings it. An inline item.
bool theme_card(int64 index, bool current, float64 w, float64 h) {
    if (index < 0 || index >= THEME_COUNT) return false;
    uint64 id = hash("##theme-card", win_id) ^ (static_cast<uint64>(index + 1) * GOLDEN);
    float64 x, y;
    place(w, h, x, y);
    bool hot, held;
    bool clicked = click_behavior(id, x, y, w, h, hot, held);
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0), on = clampf(spring_bouncy(id ^ SALT_IND, current ? 1.0 : 0.0), 0.0, 1.3);
    uint64 at = static_cast<uint64>(index) * 8;
    color canvas = hex_color(THEME_HEX[at]), raised = hex_color(THEME_HEX[at + 3]), ink = hex_color(THEME_HEX[at + 4]);
    color accent = hex_color(THEME_HEX[at + 5]), accent2 = hex_color(THEME_HEX[at + 7]);
    fill(x, y, w, h, canvas, 16.0);
    outline(x, y, w, h, with_alpha(ink, 0.10), 16.0);
    float64 wx = x + 12.0, wy = y + 12.0 - 2.0 * hover, ww = w - 24.0, wh = 52.0;
    fill(wx, wy, ww, wh, raised, 10.0);
    outline(wx, wy, ww, wh, with_alpha(ink, 0.08), 10.0);
    fill(wx + 12.0, wy + 13.0, 54.0, 5.0, with_alpha(ink, 0.45), 2.5);
    fill(wx + 12.0, wy + 26.0, 84.0, 4.0, with_alpha(ink, 0.22), 2.0);
    float64 tx = wx + ww - 42.0;
    fill(tx, wy + 9.0, 30.0, 17.0, accent, 8.5);
    circle(vec2(tx + 21.5, wy + 17.5), 5.5, color(255, 255, 255, 255), 1.0, true);
    float64 sy = wy + 39.0, sw = ww - 24.0;
    fill(wx + 12.0, sy, sw, 2.0, with_alpha(ink, 0.18), 1.0);
    fill(wx + 12.0, sy - 0.5, sw * 0.62, 3.0, accent, 1.5);
    circle(vec2(wx + 12.0 + sw * 0.62, sy + 1.0), 4.0, canvas, 1.0, true);
    circle(vec2(wx + 12.0 + sw * 0.62, sy + 1.0), 4.0, accent, 1.5, false);
    text_px(THEME_NAMES[index], x + 14.0, y + h - 47.0, ink, 15.0);
    text_px(THEME_NOTES[index], x + 14.0, y + h - 26.0, with_alpha(ink, 0.55), 12.5);
    circle(vec2(x + w - 34.0, y + h - 22.0), 7.0, accent, 1.0, true);
    circle(vec2(x + w - 22.0, y + h - 22.0), 7.0, accent2, 1.0, true);
    if (on > 0.02) outline_w(x - 3.0 * on, y - 3.0 * on, w + 6.0 * on, h + 6.0 * on, with_alpha(theme.text, on), 16.0 + 3.0 * on, 2.0);
    return clicked;
}

// ----------------------------------------------------------------------------
// Modal dialog. Call begin_modal after the window it belongs to (after end_hub),
// so it is drawn over it; while it is open nothing under it takes the mouse.
//
//   if (eui::button("Delete")) eui::open_modal("Delete it?");
//   ...
//   eui::end_hub();
//   if (eui::begin_modal("Delete it?", 380.0)) {
//       eui::text_wrapped("This cannot be undone.", eui::theme.text_muted);
//       if (eui::button_kind("Delete", eui::BTN_DANGER, "")) eui::close_modal();
//       eui::end_modal();
//   }
// ----------------------------------------------------------------------------

uint64 modal_drawing = 0;
float64 modal_top = 0;

uint64 modal_key(const std::string& name) { return hash(name, 0x4d4f44414cULL); }

void open_modal(const std::string& name) {
    modal_id = modal_key(name);
    spring_reset(modal_id ^ SALT_SHOWN, 0.0);
    spring_reset(modal_id ^ SALT_K, 0.0);
}
void close_modal() { modal_id = 0; }

bool begin_modal(const std::string& name, float64 w) {
    uint64 id = modal_key(name);
    if (modal_id != id) return false;
    input_blocked = false;
    disabled = false;
    in_window = false;
    row_pending = false;
    same_pending = false;
    float64 shown = clampf(spring(id ^ SALT_SHOWN, 1.0, 0.34, 0.9), 0.0, 1.0);
    // its height glides to its content's
    float64 h = floor(clampf(spring_smooth(kid(id, 1), sget(id ^ SALT_CONTENT, 180.0)), 120.0, win_h - 80.0) + 0.5);
    // the scrim: everything behind dimmed; a click on it shakes the dialog (it wants an answer)
    global_alpha = 1.0;
    fill(win_x, win_y, win_w, win_h, color(0, 0, 0, static_cast<uint8>(97.0 * shown)), theme.window_rounding);
    global_alpha = shown;
    float64 shake = spring(id ^ SALT_K, 0.0, 0.16, 0.22);
    float64 x = floor(win_x + (win_w - w) * 0.5 + shake + 0.5), y = floor(win_y + (win_h - h) * 0.5 + 14.0 * (1.0 - shown) + 0.5);
    if (mouse_pressed && !in_rect(x, y, w, h) && !popup_open) sset((id ^ SALT_K) ^ SALT_VEL, 700.0);
    // it grows in from 94 %
    float64 grow = 0.03 * (1.0 - shown);
    paint_rect(x + w * grow, y + h * grow, w * (1.0 - grow * 2.0), h * (1.0 - grow * 2.0), popup_style(theme.window_rounding));
    float64 big = 16.5, th = render::get_text_size(font, "Ag", big).y;
    text_px(visible(name), x + 24.0, y + 30.0 - th * 0.5, ink_a(0.95), big);
    modal_drawing = id;
    modal_top = y;
    cur_x = x + 12.0;
    cur_w = w - 36.0;
    cur_y = y + 54.0;
    clip_top = y;
    clip_bottom = y + h;
    return true;
}

void end_modal() {
    sset(modal_drawing ^ SALT_CONTENT, floor(cur_y - theme.gap - modal_top + 18.0 + 0.999));
    global_alpha = 1.0;
    input_blocked = true;
    modal_drawing = 0;
}

// ----------------------------------------------------------------------------
// Notifications (toasts) and the watermark, drawn at the top of the screen.
//
//   eui::notify(eui::NOTE_SUCCESS, "Saved", "The theme is stored with your profile.", 4.0);
//   eui::watermark("eui", "", true);     // once; it stays, with the frame rate
// ----------------------------------------------------------------------------

std::vector<int64> toast_kind, toast_state;  // state: 0 shown, 1 leaving, 2 gone
std::vector<std::string> toast_title, toast_body;
std::vector<float64> toast_left, toast_total;
std::vector<uint64> toast_uid;
uint64 toast_serial = 0;

void notify(int64 kind, const std::string& title, const std::string& body, float64 seconds) {
    toast_serial += 1;
    uint64 uid = (toast_serial * GOLDEN) ^ SALT_TOAST;
    toast_kind.push_back(kind);
    toast_state.push_back(0);
    toast_title.push_back(title);
    toast_body.push_back(body);
    toast_left.push_back(seconds);
    toast_total.push_back(seconds);
    toast_uid.push_back(uid);
    int64 standing = 0;
    for (uint64 i = 0; i < toast_state.size(); i += 1)
        if (toast_state[i] == 0) standing += 1;
    for (uint64 i = 0; i < toast_state.size() && standing > 6; i += 1)
        if (toast_state[i] == 0) { toast_state[i] = 1; standing -= 1; }
}

std::string note_icon(int64 kind) {
    if (kind == NOTE_SUCCESS) return "circle-check";
    if (kind == NOTE_WARNING) return "triangle-alert";
    if (kind == NOTE_ERROR) return "circle-x";
    return "info";
}

// The overlays (notifications, watermark) may be drawn by a routine of their own, perhaps while
// a window is being drawn: they have their own clock, pointer, springs and icon tiles, and
// draw straight through render::, so they share no state with the windows.
std::unordered_map<uint64, float64> ov_store;
std::unordered_map<uint64, int64> ov_tiles;
float64 ov_dt = 0.016, ov_alpha = 1.0;
vec2 ov_mouse;
bool ov_down = false, ov_was_down = false, ov_pressed = false;

float64 ov_spring(uint64 id, float64 target, float64 start, float64 response, float64 damping) {
    uint64 kv = id ^ SALT_ANIM, kvel = id ^ SALT_VEL;
    if (ov_store.count(kv) == 0) { ov_store[kv] = start; ov_store[kvel] = 0.0; }
    float64 x = ov_store[kv] - target, vel = ov_store[kvel];
    if (fabs(x) < 0.0005 && fabs(vel) < 0.0005) { ov_store[kv] = target; ov_store[kvel] = 0.0; return target; }
    float64 w = 6.283185307 / response, nx, nv;
    if (damping >= 1.0) {
        float64 c = vel + w * x, e = exp(-w * ov_dt);
        nx = (x + c * ov_dt) * e;
        nv = (vel - c * w * ov_dt) * e;
    } else {
        float64 a = damping * w, wd = w * sqrt(1.0 - damping * damping), e = exp(-a * ov_dt);
        float64 b = (vel + a * x) / wd, cs = cos(wd * ov_dt), sn = sin(wd * ov_dt);
        nx = e * (x * cs + b * sn);
        nv = e * ((b * wd - a * x) * cs - (a * b + x * wd) * sn);
    }
    ov_store[kv] = target + nx;
    ov_store[kvel] = nv;
    return target + nx;
}

color ov_color(color c) { return color(c.r, c.g, c.b, static_cast<uint8>(c.a * clampf(ov_alpha, 0.0, 1.0))); }
void ov_fill(float64 x, float64 y, float64 w, float64 h, color c, float64 rounding) {
    render::draw_rect_filled(vec2(floor(x + 0.5), floor(y + 0.5)), vec2(w, h), ov_color(c), rounding, 15);
}
void ov_outline(float64 x, float64 y, float64 w, float64 h, color c, float64 rounding) {
    render::draw_rect(vec2(floor(x + 0.5), floor(y + 0.5)), vec2(w, h), ov_color(c), 1.0, rounding, 15);
}
void ov_text(const std::string& s, float64 x, float64 y, color c, float64 px) {
    render::draw_text(s, vec2(floor(x + 0.5), floor(y + 0.5)), ov_color(c), font, 0, color(0, 0, 0, 0), 0.0, px);
}
void ov_icon(const std::string& name, float64 cx, float64 cy, int64 px, color c) {
    int64 index = icon_index(name);
    if (index < 0) return;
    uint64 key = static_cast<uint64>(index) * 4096 + static_cast<uint64>(px);
    if (ov_tiles.count(key) == 0) {
        int64 made = icon_build(index, px, 3);
        ov_tiles[key] = made;
    }
    int64 tile = ov_tiles[key];
    if (tile == 0) return;
    float64 side = static_cast<float64>(px);
    render::draw_texture(tile, 0, vec2(floor(cx - side * 0.5 + 0.5), floor(cy - side * 0.5 + 0.5)), vec2(side, side), ov_color(c));
}
void ov_ring(float64 cx, float64 cy, float64 r, float64 fraction, color c, float64 thickness) {
    fraction = clampf(fraction, 0.0, 1.0);
    if (fraction <= 0.001) return;
    int64 n = static_cast<int64>(32.0 * fraction) + 2;
    float64 sweep = 6.283185307 * fraction;
    vec2 prev = vec2(cx, cy - r);
    for (int64 k = 1; k <= n; k += 1) {
        float64 a = -1.570796327 + sweep * static_cast<float64>(k) / static_cast<float64>(n);
        vec2 p = vec2(cx + cos(a) * r, cy + sin(a) * r);
        render::draw_line(prev, p, ov_color(c), thickness);
        prev = p;
    }
}
void ov_release() {
    for (auto item : ov_tiles)
        if (item.second != 0) render::destroy_texture(item.second);
    ov_tiles.clear();
}

// A shape through the shader painter, at the overlays' own opacity.
void ov_paint(float64 x, float64 y, float64 w, float64 h, const Style& st) {
    float64 keep = global_alpha;
    global_alpha = clampf(ov_alpha, 0.0, 1.0);
    paint_rect(x, y, w, h, st);
    global_alpha = keep;
}

// Text with its middle on cy.
void ov_text_mid(const std::string& s, float64 x, float64 cy, color c, float64 px) {
    ov_text(s, x, cy - render::get_text_size(font, s, px).y * 0.5, c, px);
}

// The text cut short with an ellipsis where it is wider than max_w.
std::string ov_fit(const std::string& s, float64 max_w, float64 px) {
    if (render::get_text_size(font, s, px).x <= max_w) return s;
    uint64 n = s.size();
    while (n > 1) {
        n -= 1;
        if ((static_cast<uint8>(s[n]) & 0xC0) == 0x80) continue;  // not inside a UTF-8 sequence
        std::string cutted = s.substr(0, n) + "...";
        if (render::get_text_size(font, cutted, px).x <= max_w) return cutted;
    }
    return "...";
}

uint64 toast_drag = 0;   // the notification being swiped
float64 toast_grab = 0.0;

// Notifications: the newest at the top right, the others under it. Each is 400 by 64 and slides in
// from beyond the display's edge with a little bounce, and out again; it can be swiped away to the
// right, and the stack closes up as one leaves. The ring round its close button is the time left,
// running out from the top clockwise - held while the pointer is on the notification.
void draw_toasts() {
    if (toast_uid.size() == 0) { toast_drag = 0; return; }
    vec2 view = render::get_view_size();
    float64 w = 400.0, h = 64.0, gap = 10.0, margin = 16.0, travel = w + margin + 32.0, y = margin;
    float64 side = 32.0, ring_outer = 12.0, text_x = 84.0, text_w = w - text_x - (side + ring_outer + 12.0);
    bool any_gone = false, drag_alive = false;
    for (uint64 n = toast_uid.size(); n > 0; n -= 1) {
        uint64 i = n - 1, uid = toast_uid[i];
        bool closing = toast_state[i] != 0, dragging = toast_drag == uid;
        uint64 kx = kid(uid, 2);
        float64 ty = ov_spring(kid(uid, 1), y, y, 0.34, 1.0);
        float64 tx = dragging ? ov_store[kx ^ SALT_ANIM] : ov_spring(kx, closing ? 1.0 : 0.0, 1.0, closing ? 0.22 : 0.42, closing ? 1.0 : 0.72);
        float64 shown = ov_spring(kid(uid, 3), closing ? 0.0 : 1.0, 0.0, closing ? 0.30 : 0.22, 1.0);
        float64 a = clampf(shown, 0.0, 1.0);
        y += (h + gap) * (closing ? a : 1.0);  // a closing one gives its room back as it leaves
        if (closing && shown <= 0.002) { toast_state[i] = 2; any_gone = true; continue; }
        float64 x = floor(view.x - margin - w + tx * travel + 0.5), top = floor(ty + 0.5), cy = top + h * 0.5;
        bool over = ov_mouse.x >= x && ov_mouse.x < x + w && ov_mouse.y >= top && ov_mouse.y < top + h;
        float64 ccx = x + w - side;
        bool hot_close = fabs(ov_mouse.x - ccx) <= ring_outer + 2.0 && fabs(ov_mouse.y - cy) <= ring_outer + 2.0;
        // a swipe: dragged sideways (to the left against a resistance); let go far or fast enough
        // to the right and it leaves, else it springs back from where it is
        if (!closing && toast_drag == 0 && over && !hot_close && ov_pressed) {
            toast_drag = uid;
            toast_grab = ov_mouse.x - tx * travel;
            dragging = true;
        }
        if (dragging) {
            if (ov_down && !closing) {
                float64 dx = ov_mouse.x - toast_grab, nx = (dx >= 0.0 ? dx : dx * 0.3) / travel;
                ov_store[kx ^ SALT_VEL] = ov_dt > 0.0 ? (nx - tx) / ov_dt : 0.0;
                ov_store[kx ^ SALT_ANIM] = nx;
                tx = nx;
                x = floor(view.x - margin - w + tx * travel + 0.5);
                ccx = x + w - side;
                drag_alive = true;
            } else {
                toast_drag = 0;
                dragging = false;
                if (tx * travel > w * 0.3 || ov_store[kx ^ SALT_VEL] * travel > 900.0) { toast_state[i] = 1; closing = true; }
            }
        }
        if (!over && !dragging && !closing) toast_left[i] -= ov_dt;
        if (toast_left[i] <= 0.0 && !closing) { toast_state[i] = 1; closing = true; }
        if (hot_close && ov_pressed && !closing && !dragging) { toast_state[i] = 1; closing = true; }

        ov_alpha = a;
        color kc = note_color(toast_kind[i]);
        Style surface = style_solid(with_alpha(theme.raised, 0.97), 18.0);
        surface.stroke = with_alpha(theme.text, 0.12);
        surface.stroke_w = 1.0;
        surface.shadow = color(0, 0, 0, theme.dark ? 110 : 60);
        surface.shadow_blur = 24.0;
        surface.shadow_y = 8.0;
        ov_paint(x, top, w, h, surface);
        // a hint of the kind's color at the left: even inside, its edge 56 in at mid-height, leaning
        // 0.35 across for every unit down and softened 16 either way, cut to the corners
        if (paint_ready()) {
            for (int64 k = 0; k < 16; k += 1) {
                float64 sy = top + static_cast<float64>(k) * 4.0, mid = sy + 2.0;
                float64 edge = x + 56.0 - 0.35 * (mid - cy), in = 1.0;
                float64 from_end = mid - top < top + h - mid ? mid - top : top + h - mid;
                if (from_end < 18.0) {
                    float64 q = 18.0 - (from_end - 2.0 > 0.0 ? from_end - 2.0 : 0.0);
                    if (q > 18.0) q = 18.0;
                    in = 18.0 - sqrt(18.0 * 18.0 - q * q) + 1.0;
                }
                float64 left = x + in, solid_end = floor(edge - 16.0);
                if (solid_end > left) ov_paint(left, sy, solid_end - left, 4.0, style_solid(with_alpha(kc, 0.28), 0.0));
                else solid_end = left;
                ov_paint(solid_end, sy, edge + 16.0 - solid_end, 4.0, style_grad(with_alpha(kc, 0.28), with_alpha(kc, 0.0), 0.0));
            }
        } else {
            ov_fill(x + 1.0, top + 1.0, 44.0, h - 2.0, with_alpha(kc, 0.20), 17.0);
            ov_fill(x + 1.0, top + 1.0, 64.0, h - 2.0, with_alpha(kc, 0.10), 17.0);
        }
        ov_icon(note_icon(toast_kind[i]), x + 30.0, cy, 22, kc);
        bool has_body = toast_body[i].size() != 0;
        ov_text_mid(ov_fit(toast_title[i], text_w, 15.5), x + text_x, has_body ? top + 22.0 : cy, with_alpha(theme.text, 0.94), 15.5);
        if (has_body) ov_text_mid(ov_fit(toast_body[i], text_w, 13.5), x + text_x, top + 43.0, with_alpha(theme.text, 0.64), 13.5);
        // the close button and its ring
        float64 held = ov_spring(kid(uid, 4), over || dragging ? 1.0 : 0.0, 0.0, 0.22, 1.0);
        float64 hov = ov_spring(kid(uid, 5), hot_close ? 1.0 : 0.0, 0.0, 0.22, 1.0);
        if (hov > 0.004) render::draw_circle(vec2(ccx, cy), ring_outer - 0.5, ov_color(with_alpha(theme.text, 0.08 * hov)), 1.0, true);
        float64 left_share = clampf(toast_left[i] / (toast_total[i] > 0.1 ? toast_total[i] : 0.1), 0.0, 1.0);
        ov_ring(ccx, cy, ring_outer - 1.0, 1.0, with_alpha(theme.text, 0.09), 2.0);
        ov_ring(ccx, cy, ring_outer - 1.0, left_share, with_alpha(kc, 0.70 + 0.30 * held), 2.0);
        ov_icon("x", ccx, cy, 13, with_alpha(theme.text, clampf(0.42 + 0.18 * held + 0.35 * hov, 0.0, 1.0)));
    }
    if (toast_drag != 0 && !drag_alive) toast_drag = 0;
    ov_alpha = 1.0;
    if (!any_gone) return;
    std::vector<int64> kinds, states;
    std::vector<std::string> titles, bodies;
    std::vector<float64> lefts, totals;
    std::vector<uint64> uids;
    for (uint64 i = 0; i < toast_uid.size(); i += 1) {
        if (toast_state[i] == 2) {
            for (uint64 k = 1; k <= 5; k += 1) {
                ov_store.erase(kid(toast_uid[i], k) ^ SALT_ANIM);
                ov_store.erase(kid(toast_uid[i], k) ^ SALT_VEL);
            }
            continue;
        }
        kinds.push_back(toast_kind[i]);
        states.push_back(toast_state[i]);
        titles.push_back(toast_title[i]);
        bodies.push_back(toast_body[i]);
        lefts.push_back(toast_left[i]);
        totals.push_back(toast_total[i]);
        uids.push_back(toast_uid[i]);
    }
    toast_kind = kinds;
    toast_state = states;
    toast_title = titles;
    toast_body = bodies;
    toast_left = lefts;
    toast_total = totals;
    toast_uid = uids;
}

std::string mark_name = "", mark_text = "";
bool mark_on = false, mark_fps = false;
float64 overlay_fps = 60.0;
// The clock in the watermark is the host's, which runs on UTC: the hours your time zone is ahead of it.
float64 utc_offset_hours = 0.0;
float64 frame_ms = 0.0;                      // what the last frame of windows took to build
float64 mark_fps_shown = 0.0, mark_ms_shown = 0.0, mark_ms_sum = 0.0, mark_held = 1.0;
int64 mark_ms_count = 0, mark_corner = 0;
bool mark_dragging = false;
float64 mark_grab_x = 0.0, mark_grab_y = 0.0;
const uint64 SALT_MARK = 0x2f6b9d41c85e37a9ULL;

// The watermark: a pill in a corner of the display - a turning diamond, the name, then the frame
// rate (with show_fps: and what a frame takes), `info` and the time. Drag it: it snaps to the
// nearest corner. It stays until watermark_hide().
void watermark(const std::string& name, const std::string& info, bool show_fps) {
    mark_name = name;
    mark_text = info;
    mark_fps = show_fps;
    mark_on = true;
}
void watermark_hide() { mark_on = false; }

std::string two_digits(int64 v) { return (v < 10 ? "0" : "") + std::to_string(v); }

float64 mark_divider(float64 x, float64 cy) {
    ov_fill(x + 12.0, cy - 7.0, 1.0, 14.0, with_alpha(theme.text, 0.14), 0.0);
    return x + 25.0;
}

void draw_watermark() {
    if (!mark_on) return;
    vec2 view = render::get_view_size();
    // the numbers change twice a second: one that changes every frame cannot be read
    mark_ms_sum += frame_ms;
    mark_ms_count += 1;
    mark_held += ov_dt;
    if (mark_held >= 0.5) {
        mark_fps_shown = overlay_fps;
        mark_ms_shown = mark_ms_sum / static_cast<float64>(mark_ms_count);
        mark_ms_sum = 0.0;
        mark_ms_count = 0;
        mark_held = 0.0;
    }
    std::string fps = format_number(mark_fps_shown, 0), ms = format_number(mark_ms_shown, 2);
    int64 secs = static_cast<int64>(now_us() / 1000000) + static_cast<int64>(utc_offset_hours * 3600.0);
    int64 day = ((secs % 86400) + 86400) % 86400;
    std::string clock = two_digits(day / 3600) + ":" + two_digits(day / 60 % 60) + ":" + two_digits(day % 60);
    std::string brand = upper(mark_name);
    float64 num = 12.0, unit = 11.5, brand_w = 0.0;
    for (uint64 i = 0; i < brand.size(); i += 1)
        brand_w += render::get_text_size(font, brand.substr(i, 1), num).x + (i + 1 < brand.size() ? 2.2 : 0.0);
    // a number's slot is as wide as its usual digits, wider only when a digit comes - gliding then;
    // the numbers are right-aligned in them, so the digits and the unit after them stay put
    float64 w3 = render::get_text_size(font, "000", num).x, w4 = render::get_text_size(font, "0.00", num).x;
    float64 fps_text = render::get_text_size(font, fps, num).x, ms_text = render::get_text_size(font, ms, num).x;
    float64 fps_num = ov_spring(kid(SALT_MARK, 3), fps_text > w3 ? fps_text : w3, fps_text > w3 ? fps_text : w3, 0.34, 1.0);
    float64 ms_num = ov_spring(kid(SALT_MARK, 4), ms_text > w4 ? ms_text : w4, ms_text > w4 ? ms_text : w4, 0.34, 1.0);
    float64 fps_unit = render::get_text_size(font, "fps", unit).x, ms_unit = render::get_text_size(font, "ms", unit).x;
    float64 info_w = mark_text.size() != 0 ? render::get_text_size(font, mark_text, unit).x : 0.0;
    float64 clock_w = render::get_text_size(font, "00:00:00", num).x, sep = 25.0;
    float64 w = 14.0 + 16.0 + 8.0 + brand_w + 14.0, h = 32.0, margin = 16.0;
    if (mark_fps) w += sep + fps_num + 4.0 + fps_unit + sep + ms_num + 4.0 + ms_unit;
    if (info_w > 0.0) w += sep + info_w;
    w += sep + clock_w;
    w = floor(w + 0.999);
    // its place: a corner, or under the pointer while it is dragged
    float64 corner_x = mark_corner % 2 == 1 ? view.x - margin - w : margin, corner_y = mark_corner >= 2 ? view.y - margin - h : margin;
    uint64 kx = kid(SALT_MARK, 1), ky = kid(SALT_MARK, 2);
    float64 x, y;
    if (mark_dragging && ov_down) {
        x = ov_spring(kx, ov_mouse.x - mark_grab_x, corner_x, 0.08, 1.0);
        y = ov_spring(ky, ov_mouse.y - mark_grab_y, corner_y, 0.08, 1.0);
    } else {
        if (mark_dragging) {
            // let go: to the nearest corner, keeping its speed
            mark_dragging = false;
            float64 mx = ov_store[kx ^ SALT_ANIM] + w * 0.5, my = ov_store[ky ^ SALT_ANIM] + h * 0.5;
            mark_corner = (mx > view.x * 0.5 ? 1 : 0) + (my > view.y * 0.5 ? 2 : 0);
            corner_x = mark_corner % 2 == 1 ? view.x - margin - w : margin;
            corner_y = mark_corner >= 2 ? view.y - margin - h : margin;
        }
        x = ov_spring(kx, corner_x, corner_x, 0.42, 0.72);
        y = ov_spring(ky, corner_y, corner_y, 0.42, 0.72);
    }
    x = floor(x + 0.5);
    y = floor(y + 0.5);
    bool over = ov_mouse.x >= x && ov_mouse.x < x + w && ov_mouse.y >= y && ov_mouse.y < y + h;
    if (over && ov_pressed && !mark_dragging && toast_drag == 0) {
        mark_dragging = true;
        mark_grab_x = ov_mouse.x - x;
        mark_grab_y = ov_mouse.y - y;
    }
    float64 lift = ov_spring(kid(SALT_MARK, 5), over || mark_dragging ? 1.0 : 0.0, 0.0, 0.22, 1.0);
    ov_alpha = 1.0;
    float64 grow = 0.03 * lift * 0.5;
    Style pill = style_solid(with_alpha(theme.raised, 0.86 + 0.10 * lift), (h + h * grow * 2.0) * 0.5);
    pill.stroke = with_alpha(theme.text, 0.12 + 0.06 * lift);
    pill.stroke_w = 1.0;
    pill.shadow = color(0, 0, 0, theme.dark ? 90 : 50);
    pill.shadow_blur = 16.0 + 6.0 * lift;
    pill.shadow_y = 5.0;
    ov_paint(x - w * grow, y - h * grow, w + w * grow * 2.0, h + h * grow * 2.0, pill);
    float64 cy = y + h * 0.5, at = x + 14.0;
    // the mark: a diamond turning, a smaller one turning the other way in it
    float64 spin = static_cast<float64>(now_us() % 9000000) / 9000000.0 * 6.283185307;  // 40 degrees a second
    std::vector<float32> outer, inner;
    for (int64 k = 0; k < 4; k += 1) {
        float64 a = spin + 1.570796327 * static_cast<float64>(k), b = -spin + 1.570796327 * static_cast<float64>(k);
        outer.push_back(static_cast<float32>(at + 8.0 + cos(a) * 7.5)); outer.push_back(static_cast<float32>(cy + sin(a) * 7.5));
        inner.push_back(static_cast<float32>(at + 8.0 + cos(b) * 3.0)); inner.push_back(static_cast<float32>(cy + sin(b) * 3.0));
    }
    render::draw_polygon(outer, mix(theme.accent2, theme.accent, 0.5), 1.0, true);
    render::draw_polygon(inner, with_alpha(theme.window_bg, 0.85), 1.0, true);
    at += 24.0;
    for (uint64 i = 0; i < brand.size(); i += 1) {
        std::string letter = brand.substr(i, 1);
        if (letter != " ") ov_text_mid(letter, at, cy, with_alpha(theme.text, 0.92), num);
        at += render::get_text_size(font, letter, num).x + 2.2;
    }
    at -= 2.2;
    if (mark_fps) {
        // the frame rate's color follows it through green, amber and red
        color fps_color = mark_fps_shown >= 100.0 ? theme.success : (mark_fps_shown >= 50.0 ? theme.warning : theme.danger);
        at = mark_divider(at, cy);
        ov_text_mid(fps, at + fps_num - fps_text, cy, fps_color, num);
        at += fps_num + 4.0;
        ov_text_mid("fps", at, cy, with_alpha(theme.text, 0.46), unit);
        at += fps_unit;
        at = mark_divider(at, cy);
        ov_text_mid(ms, at + ms_num - ms_text, cy, with_alpha(theme.text, 0.90), num);
        at += ms_num + 4.0;
        ov_text_mid("ms", at, cy, with_alpha(theme.text, 0.46), unit);
        at += ms_unit;
    }
    if (info_w > 0.0) {
        at = mark_divider(at, cy);
        ov_text_mid(mark_text, at, cy, with_alpha(theme.text, 0.70), unit);
        at += info_w;
    }
    at = mark_divider(at, cy);
    ov_text_mid(clock, at, cy, with_alpha(theme.text, 0.90), num);
}

// One pass of the overlays, on their own clock and pointer.
void overlay_pass() {
    uint64 t = now_us();
    float64 real = overlay_last == 0 ? 0.016 : clampf(static_cast<float64>(t - overlay_last) / 1000000.0, 0.0, 0.1);
    overlay_last = t;
    if (real > 0.0005) overlay_fps += (1.0 / real - overlay_fps) * 0.05;
    if (!mark_on && toast_uid.size() == 0) return;
    if (font == 0 || !themed) return;  // a window has not drawn yet
    ov_dt = real;
    ov_mouse = get_mouse_pos();
    ov_down = key_down(vk::lbutton);
    ov_pressed = ov_down && !ov_was_down;
    ov_was_down = ov_down;
    draw_watermark();
    draw_toasts();
}

void draw_tooltip() {
    if (tip_seen == 0) { tip_id = 0; return; }
    tip_seen = 0;
    tip_wait += dt;
    if (tip_wait < 0.45) return;
    global_alpha = clampf((tip_wait - 0.45) * 8.0, 0.0, 1.0);
    float64 small = theme.font_px - 2.0;
    vec2 size = render::get_text_size(font, tip_text, small);
    float64 w = size.x + 20.0, h = size.y + 12.0;
    paint_rect(tip_x - w * 0.5, tip_y, w, h, popup_style(8.0));
    text_px(tip_text, tip_x - size.x * 0.5, tip_y + 6.0, theme.text, small);
    global_alpha = 1.0;
}

void draw_popup() {
    if (!popup_open) return;
    float64 a = clampf(spring(popup_id ^ SALT_POP, 1.0, 0.28, 0.86), 0.0, 1.0);
    vec2 view = render::get_view_size();
    bool drop = popup_kind != 1, orb = false;
    float64 w = popup_w > 0.0 ? popup_w : 236.0, h = 0.0;
    if (popup_kind == 2) h = picker_side(w - 12.0, pick_alpha, orb) + 12.0;
    else h = menu_height(-1);
    if (popup_x + w > view.x - 8.0) popup_x = view.x - 8.0 - w;
    if (popup_y + h > view.y - 8.0) popup_y = view.y - 8.0 - h;
    popup_h = h;
    popup_draw_w = w;
    // its surface grows from the edge at the control, what is in it shown as far as it has come
    float64 rolled = drop ? (h * a > 1.0 ? h * a : 1.0) : h;
    global_alpha = drop ? smooth01(0.0, 0.3, a) : a;
    paint_rect(popup_x, popup_y, w, rolled, popup_style(rolled * 0.5 < 18.0 ? rolled * 0.5 : 18.0));
    global_alpha = drop ? smooth01(0.15, 0.75, a) : a;
    bool clipped = drop && a < 0.999;
    if (clipped) render::clip_push(vec2(popup_x - 8.0, popup_y), vec2(w + 16.0, rolled));
    if (popup_kind == 2) {
        picker_body(popup_id ^ SALT_POP, popup_x + 6.0, popup_y + 6.0, w - 12.0, pick_color, pick_alpha, true);
        if (clipped) render::clip_pop();
        if (mouse_pressed && !popup_opened_now && !in_rect(popup_x, popup_y, w, h)) popup_open = false;
        global_alpha = 1.0;
        return;
    }
    int64 hot = menu_rows(-1, popup_x, popup_y, w);
    if (clipped) render::clip_pop();
    bool inside = in_rect(popup_x, popup_y, w, h);
    if (hot >= 0) {
        if ((popup_flag(static_cast<uint64>(hot)) & MENU_SUB) != 0) {
            if (popup_sub != hot) spring_reset(kid(popup_id, 91), 0.0);
            popup_sub = hot;
            sub_y = menu_hot_y - 6.0;
        } else popup_sub = -1;
    }
    int64 sub_hot = -1;
    bool in_sub = false;
    sub_shown = popup_sub >= 0;
    if (sub_shown) {
        // to the right of its menu, or to the left when the display has no room there
        sub_w = menu_width(popup_sub);
        sub_h = menu_height(popup_sub);
        sub_x = popup_x + w + 4.0;
        if (sub_x + sub_w > view.x - 8.0 && popup_x - 4.0 - sub_w >= 8.0) sub_x = popup_x - 4.0 - sub_w;
        if (sub_y + sub_h > view.y - 8.0) sub_y = view.y - 8.0 - sub_h;
        global_alpha = a * clampf(spring(kid(popup_id, 91), 1.0, 0.28, 0.86), 0.0, 1.0);
        sub_hot = menu_panel(popup_sub, sub_x, sub_y, sub_w);
        // the way across from the row to the submenu belongs to it too
        in_sub = in_rect(sub_x, sub_y, sub_w, sub_h) || in_rect(sub_x < popup_x ? sub_x + sub_w : popup_x + w, menu_hot_y, 4.0, 34.0);
    }
    if (mouse_pressed && !popup_opened_now) {
        int64 pick = in_sub ? sub_hot : hot;
        if (pick >= 0 && (popup_flag(static_cast<uint64>(pick)) & MENU_SUB) == 0) {
            popup_result_id = popup_id;
            popup_result = pick;
            popup_has_result = true;
            if (popup_kind == 0) popup_selected = pick;  // a combo stays open: the selection glides there
            else popup_open = false;
        } else if (!inside && !in_sub) popup_open = false;
    }
    global_alpha = 1.0;
}

// Ends the frame: draws what sits above the windows - tooltips, popups, notifications, the watermark.
void end_frame() {
    input_blocked = false;
    disabled = false;
    in_window = false;
    global_alpha = 1.0;
    draw_tooltip();
    draw_popup();
    frame_ms = static_cast<float64>(now_us() - now) / 1000.0;
    if (overlay_routine_id == -1) overlay_pass();
    global_alpha = 1.0;
}

// The overlay routine draws the notifications and the watermark on the whole screen, every frame,
// whether a window is open or not - a host frame only draws inside its own rectangle.
// host_create() starts it; without a host call overlay_start() yourself (and overlay_stop() in unload()).
void overlay_draw(int64 data) { overlay_pass(); }

void overlay_start() {
    if (overlay_routine_id != -1) return;
    overlay_routine_id = register_routine(reinterpret_cast<int64>(overlay_draw), 0);
}

void overlay_stop() {
    if (overlay_routine_id != -1) unregister_routine(overlay_routine_id);
    overlay_routine_id = -1;
    ov_release();
}

// ----------------------------------------------------------------------------
// Hub: a settings window laid out after Esia Cipher's hub - a title bar, a
// sidebar of tabs in sections, and the selected tab's content beside it.
//
//   if (eui::begin_hub("Title", x, y, w, h)) {            // or begin_host_hub("Title")
//       eui::hub_section("General");
//       if (eui::hub_tab("Controls", "sliders-horizontal", "Basic widgets")) {  // true while selected
//           eui::group("Basics");
//           eui::row("Enabled", "");  eui::toggle("##enabled", enabled);
//       }
//       if (eui::hub_tab("Theme", "palette", "")) { ... }
//   }
//   eui::end_hub();
//
// Selecting a tab cross-fades the pages (the old one leaves quicker than the new one
// arrives). The title bar has minimize (to a pill) and maximize buttons, the corner
// resizes, and hub_footer() before begin_hub adds a footer with a profile tile.
// Tabs take a Lucide icon name (see the Icons section for the list).
// ----------------------------------------------------------------------------

const uint64 SALT_MODE = 0x76882197aea33454ULL, SALT_RW = 0x1dcac40ca9b6568bULL, SALT_RH = 0xa49747eec0093b12ULL, SALT_AX = 0x99bdd91d2e2df119ULL, SALT_AY = 0xaec7be6243dbd9a9ULL,
             SALT_AW = 0xe579fb955ddf7388ULL, SALT_AH = 0x03c513e0abe9b84cULL, SALT_SIDE = 0x75f37fc4e452c48cULL, SALT_BTN = 0x53d63f799d3f9508ULL;

float64 hub_side_w = 210.0, hub_foot_h = 0.0, hub_min_w = 680.0, hub_min_h = 440.0;
float64 hub_alpha = 1.0, hub_body_y = 0, hub_body_h = 0;
float64 page_x = 0, page_w = 0, hub_dir = 1.0;
uint64 page_id = 0, hub_selected = 0;
int64 hub_mode = 0;  // 0 normal, 1 maximized, 2 minimized (pill)
bool hub_drawn = false, hub_hosted = false, page_open = false, page_ghost = false, page_saved_block = false;
std::string hub_profile = "", hub_version = "", hub_crumb = "";
std::vector<std::string> hub_labels;
std::vector<uint64> hub_ids;  // 0 = section caption
std::vector<int64> hub_icons; // icon_index of each tab, -1 = none (first letter in a box)

void glyph(const std::string& label_text, float64 cx, float64 cy, color c) {
    float64 box = 20.0;
    outline(cx - box * 0.5, cy - box * 0.5, box, box, c, 5.0);
    if (label_text.size() == 0) return;
    std::string letter = label_text.substr(0, 1);
    vec2 size = text_size(letter);
    text(letter, cx - size.x * 0.5, cy - size.y * 0.5, c);
}

std::string upper(const std::string& s) {
    std::string out = "";
    for (uint64 i = 0; i < s.size(); i += 1) {
        int64 code = static_cast<int64>(s[i]);
        if (code >= 97 && code <= 122) out += std::string(1, static_cast<char>(code - 32));
        else out += s.substr(i, 1);
    }
    return out;
}

// Text with extra space between its letters (section captions). Returns its width.
float64 spaced_text(const std::string& s, float64 x, float64 y, color c, float64 px, float64 spacing) {
    float64 at = x;
    for (uint64 i = 0; i < s.size(); i += 1) {
        std::string letter = s.substr(i, 1);
        text_px(letter, at, y, c, px);
        at += floor(render::get_text_size(font, letter, px).x + spacing + 0.5);
    }
    return at - x;
}

// Appends a circular arc (degrees, clockwise on screen from a0 to a1) to a polygon's points.
void arc_points(std::vector<float32>& pts, float64 cx, float64 cy, float64 r, float64 a0, float64 a1) {
    int64 steps = 8;
    for (int64 i = 0; i <= steps; i += 1) {
        float64 a = (a0 + (a1 - a0) * static_cast<float64>(i) / static_cast<float64>(steps)) * 0.01745329252;
        pts.push_back(static_cast<float32>(cx + cos(a) * r));
        pts.push_back(static_cast<float32>(cy + sin(a) * r));
    }
}

void poly_point(std::vector<float32>& pts, float64 x, float64 y) {
    pts.push_back(static_cast<float32>(x));
    pts.push_back(static_cast<float32>(y));
}

float64 tile_top(float64 x, float64 xlt, float64 xlb, float64 y0, float64 y1, float64 r) {
    if (xlb < xlt && x < xlt) return y0 + (y1 - y0) * (xlt - x) / (xlt - xlb);
    if (r > 0.0 && x < xlt + r) {
        float64 d = xlt + r - x, q = r * r - d * d;
        return y0 + r - (q > 0.0 ? sqrt(q) : 0.0);
    }
    return y0;
}
float64 tile_bottom(float64 x, float64 xrt, float64 xrb, float64 y0, float64 y1, float64 r) {
    if (xrb < xrt && x > xrb) return y1 - (y1 - y0) * (x - xrb) / (xrt - xrb);
    if (r > 0.0 && x > xrt - r) {
        float64 d = x - (xrt - r), q = r * r - d * d;
        return y1 - r + (q > 0.0 ? sqrt(q) : 0.0);
    }
    return y1;
}

// A tile between y0 and y1 whose left side runs from (xlt, y0) to (xlb, y1) and whose right side
// from (xrt, y0) to (xrb, y1) - either may slant - with a round top left and bottom right corner,
// filled with a gradient from c0 on the left to c1 on the right (in thin upright strips).
void strip_tile(float64 xlt, float64 xlb, float64 xrt, float64 xrb, float64 y0, float64 y1, float64 r_tl, float64 r_br, color c0, color c1) {
    float64 xa = xlt < xlb ? xlt : xlb, xz = xrt > xrb ? xrt : xrb;
    if (xz <= xa) return;
    // a pixel a strip: a rounded corner follows the window's closely, with no steps to show
    // what is behind it
    int64 n = static_cast<int64>(xz - xa + 0.999);
    if (n < 1) n = 1;
    float64 step = (xz - xa) / static_cast<float64>(n);
    for (int64 k = 0; k < n; k += 1) {
        float64 a = xa + step * static_cast<float64>(k), b = a + step + (k + 1 < n ? 0.5 : 0.0);
        std::vector<float32> pts;
        poly_point(pts, a, tile_top(a, xlt, xlb, y0, y1, r_tl));
        poly_point(pts, b, tile_top(b, xlt, xlb, y0, y1, r_tl));
        poly_point(pts, b, tile_bottom(b, xrt, xrb, y0, y1, r_br));
        poly_point(pts, a, tile_bottom(a, xrt, xrb, y0, y1, r_br));
        render::draw_polygon(pts, faded(mix(c0, c1, (static_cast<float64>(k) + 0.5) / static_cast<float64>(n))), 1.0, true);
    }
}

// The mark: two diamonds turning over together like a coin every 8 s, the inner one a beat behind.
void hub_mark(float64 cx, float64 cy) {
    float64 local = static_cast<float64>(now % 8000000) / 1000000.0;
    for (int64 k = 0; k < 2; k += 1) {
        float64 t = clampf((local - (k == 1 ? 0.12 : 0.0)) / 1.2, 0.0, 1.0);
        float64 eased = t < 0.5 ? 4.0 * t * t * t : 1.0 - (2.0 - 2.0 * t) * (2.0 - 2.0 * t) * (2.0 - 2.0 * t) * 0.5;
        float64 sx = cos(eased * 6.2831853072);
        float64 radius = k == 0 ? 8.0 : 3.2;
        float64 half = (fabs(sx) > 0.06 ? fabs(sx) : 0.06) * radius;
        color c = k == 0 ? with_alpha(theme.accent_text, 0.9) : mix(theme.accent2, theme.accent, 0.5);
        if (sx < 0.0) c = mix(c, color(0, 0, 0, c.a), 0.25);  // its back shows a shade darker
        std::vector<float32> pts;
        poly_point(pts, cx, cy - radius);
        poly_point(pts, cx + half, cy);
        poly_point(pts, cx, cy + radius);
        poly_point(pts, cx - half, cy);
        render::draw_polygon(pts, faded(c), 1.0, true);
    }
}

// Round badge with the name's initials on the accent color and a status dot on its edge.
void avatar(const std::string& name, float64 cx, float64 cy, float64 radius) {
    circle(vec2(cx, cy), radius, theme.text, 1.0, true);
    std::string initials = "";
    for (uint64 i = 0; i < name.size() && initials.size() < 2; i += 1) {
        bool starts = i == 0 || name[i - 1] == ' ';
        if (starts && name[i] != ' ') initials += upper(name.substr(i, 1));
    }
    float64 px = radius * 0.95;
    vec2 size = render::get_text_size(font, initials, px);
    text_px(initials, cx - size.x * 0.5, cy - size.y * 0.5, theme.window_bg, px);
    circle(vec2(cx + radius * 0.72, cy + radius * 0.72), radius * 0.34, theme.window_bg, 1.0, true);
    circle(vec2(cx + radius * 0.72, cy + radius * 0.72), radius * 0.22, theme.success, 1.0, true);
}

// Call before begin_hub: adds the footer - where you are on the left, and in the corner a tile
// with the mark, the profile's name and the version - and puts the profile's avatar in the
// title bar. Two empty strings remove the footer.
void hub_footer(const std::string& profile, const std::string& version) {
    hub_profile = profile;
    hub_version = version;
    hub_foot_h = profile.size() != 0 || version.size() != 0 ? 40.0 : 0.0;
}

// Point at distance s clockwise along a rounded rectangle's outline, starting on the top
// edge just after the top-left corner.
vec2 outline_point(float64 x, float64 y, float64 w, float64 h, float64 r, float64 s) {
    float64 limit = w < h ? w * 0.5 : h * 0.5;
    if (r > limit) r = limit;
    float64 sw = w - 2.0 * r, sh = h - 2.0 * r, arc = 1.5707963268 * r;
    float64 total = 2.0 * (sw + sh) + 4.0 * arc;
    if (total < 1.0) return vec2(x, y);
    s -= floor(s / total) * total;
    if (s < sw) return vec2(x + r + s, y);
    s -= sw;
    if (s < arc) { float64 t = s / r; return vec2(x + w - r + sin(t) * r, y + r - cos(t) * r); }
    s -= arc;
    if (s < sh) return vec2(x + w, y + r + s);
    s -= sh;
    if (s < arc) { float64 t = s / r; return vec2(x + w - r + cos(t) * r, y + h - r + sin(t) * r); }
    s -= arc;
    if (s < sw) return vec2(x + w - r - s, y + h);
    s -= sw;
    if (s < arc) { float64 t = s / r; return vec2(x + r - sin(t) * r, y + h - r + cos(t) * r); }
    s -= arc;
    if (s < sh) return vec2(x, y + h - r - s);
    s -= sh;
    float64 t = r > 0.0 ? s / r : 0.0;
    return vec2(x + r - cos(t) * r, y + r - sin(t) * r);
}

// A small light travelling round the selected tab's stroke once every five seconds, its
// tail fading behind it. Drawn as short 1 px pieces that follow the rounded outline.
void comet(float64 x, float64 y, float64 w, float64 h, float64 r, float64 strength) {
    float64 limit = w < h ? w * 0.5 : h * 0.5;
    if (r > limit) r = limit;
    float64 total = 2.0 * (w - 2.0 * r + h - 2.0 * r) + 6.2831853072 * r;
    if (w < 2.0 || h < 2.0 || total < 8.0) return;
    float64 head = static_cast<float64>(now % 5000000) / 5000000.0 * total;
    int64 pieces = 14;
    float64 step = 3.0;
    for (int64 j = 0; j < pieces; j += 1) {
        float64 fall = 1.0 - static_cast<float64>(j) / static_cast<float64>(pieces);
        vec2 a = outline_point(x, y, w, h, r, head - step * static_cast<float64>(j));
        vec2 b = outline_point(x, y, w, h, r, head - step * static_cast<float64>(j + 1));
        line(a, b, with_alpha(theme.accent, 0.60 * fall * fall * strength), 1.0);
    }
}

// Round title-bar button with a Lucide icon; lights up under the pointer.
bool title_button(uint64 id, float64 cx, float64 cy, const std::string& icon_name) {
    bool hot, held;
    bool clicked = click_behavior(id, cx - 15.0, cy - 15.0, 30.0, 30.0, hot, held);
    float64 hover = spring_snappy(id, hot ? 1.0 : 0.0);
    if (hover > 0.004) circle(vec2(cx, cy), 15.0, with_alpha(theme.text, 0.09 * hover), 1.0, true);
    icon(icon_name, cx, cy, 16.0, mix(theme.text_muted, theme.text, hover));
    return clicked;
}

bool hub_palette_hit = false;
// True on the frame the palette button in the title bar was clicked.
bool hub_palette_clicked() { return hub_palette_hit; }

bool begin_hub(const std::string& title, float64 x, float64 y, float64 w, float64 h) {
    hub_palette_hit = false;
    hub_drawn = false;
    page_open = false;
    win_drawn = false;
    hub_hosted = use_host;
    hub_labels.clear();
    hub_ids.clear();
    hub_icons.clear();
    if (font == 0) return false;
    win_id = hash(title, 0);
    vec2 view = render::get_view_size();
    if (hub_hosted && store.count(win_id ^ SALT_X) == 0) {
        vec2 pos = host_frame.get_pos(), size = host_frame.get_size();
        x = pos.x; y = pos.y; w = size.x; h = size.y;
    }
    // the rect it rests at when neither maximized nor minimized
    float64 rx = sget(win_id ^ SALT_X, x), ry = sget(win_id ^ SALT_Y, y);
    float64 rw = sget(win_id ^ SALT_RW, w), rh = sget(win_id ^ SALT_RH, h);
    hub_mode = static_cast<int64>(sget(win_id ^ SALT_MODE, 0.0));
    float64 th = theme.title_height;

    // where it is now: springs between its own rect, the display and the pill
    float64 tx = rx, ty = ry, tw = rw, tht = rh;
    if (hub_mode == 1) { tx = 0.0; ty = 0.0; tw = view.x; tht = view.y; }
    if (hub_mode == 2) { tw = rw < 300.0 ? rw : 300.0; tht = th; }
    win_x = spring(win_id ^ SALT_AX, tx, 0.45, 1.0);
    win_y = spring(win_id ^ SALT_AY, ty, 0.45, 1.0);
    win_w = spring(win_id ^ SALT_AW, tw, 0.45, 1.0);
    win_h = spring(win_id ^ SALT_AH, tht, 0.45, 1.0);

    float64 buttons_w = 168.0 + (hub_profile.size() != 0 ? 44.0 : 0.0);
    if (hub_mode != 1) {
        if (!input_blocked && in_rect(win_x, win_y, win_w - buttons_w, th) && mouse_pressed && active_id == 0) {
            active_id = win_id;
            drag_off_x = mouse.x - win_x;
            drag_off_y = mouse.y - win_y;
        }
        if (active_id == win_id && mouse_down) {
            rx = clampf(mouse.x - drag_off_x, 0.0, view.x - win_w > 0.0 ? view.x - win_w : 0.0);
            ry = clampf(mouse.y - drag_off_y, 0.0, view.y - th > 0.0 ? view.y - th : 0.0);
            sset(win_id ^ SALT_X, rx);
            sset(win_id ^ SALT_Y, ry);
            spring_reset(win_id ^ SALT_AX, rx);
            spring_reset(win_id ^ SALT_AY, ry);
            win_x = rx;
            win_y = ry;
        }
    }
    uint64 grip = win_id ^ SALT_RW;
    if (hub_mode == 0) {
        if (!input_blocked && in_rect(win_x + win_w - 18.0, win_y + win_h - 18.0, 18.0, 18.0) && mouse_pressed && active_id == 0) {
            active_id = grip;
            drag_off_x = win_x + win_w - mouse.x;
            drag_off_y = win_y + win_h - mouse.y;
        }
        if (active_id == grip && mouse_down) {
            rw = mouse.x + drag_off_x - win_x;
            rh = mouse.y + drag_off_y - win_y;
            if (rw < hub_min_w) rw = hub_min_w;
            if (rh < hub_min_h) rh = hub_min_h;
            sset(win_id ^ SALT_RW, rw);
            sset(win_id ^ SALT_RH, rh);
            spring_reset(win_id ^ SALT_AW, rw);
            spring_reset(win_id ^ SALT_AH, rh);
            win_w = rw;
            win_h = rh;
        }
    }
    if (hub_hosted) {
        host_frame.set_pos(vec2(win_x, win_y));
        host_frame.set_size(vec2(win_w, win_h));
        host_widget.set_size(vec2(win_w, win_h));
    }

    hub_alpha = appear(hash(title, SALT_SHOWN));
    global_alpha = hub_alpha;
    float64 radius = theme.window_rounding;
    if (radius > win_h * 0.5) radius = win_h * 0.5;
    frame_surface(win_x, win_y, win_w, win_h, th, radius);

    // the logo's tile in the corner: slanted, in the accent, the mark on it
    float64 tile = 46.0, slant = 14.0, inner = radius - 1.0;
    strip_tile(win_x + 1.0, win_x + 1.0, win_x + tile + slant, win_x + tile, win_y + 1.0, win_y + th, inner, 0.0, theme.accent, mix(theme.accent, theme.accent2, 0.8));
    hub_mark(win_x + (tile + slant * 0.5) * 0.5 + 1.0, win_y + th * 0.5);
    text_px(visible(title), win_x + tile + slant + 16.0, win_y + (th - render::get_text_size(font, title, theme.font_px + 1.0).y) * 0.5,
            theme.text, theme.font_px + 1.0);
    if (hub_mode != 2) fill(win_x + 1.0, win_y + th, win_w - 2.0, 1.0, with_alpha(theme.text, 0.07), 0.0);

    in_window = true;
    clip_top = win_y;
    clip_bottom = win_y + win_h;
    float64 by = win_y + th * 0.5, bx = win_x + win_w - 30.0;
    if (title_button(win_id ^ SALT_BTN, bx, by, "x")) {
        if (hub_hosted) host_layer.set_visible(false);
        else hub_mode = 2;
    }
    if (title_button(win_id ^ SALT_BTN ^ GOLDEN, bx - 36.0, by, hub_mode == 1 ? "minimize-2" : "maximize-2")) hub_mode = hub_mode == 1 ? 0 : 1;
    if (title_button(win_id ^ SALT_BTN ^ (GOLDEN * 2), bx - 72.0, by, hub_mode == 2 ? "square" : "minus")) hub_mode = hub_mode == 2 ? 0 : 2;
    fill(bx - 96.0, by - 9.0, 1.0, 18.0, with_alpha(theme.text, 0.12), 0.0);
    hub_palette_hit = title_button(win_id ^ SALT_BTN ^ (GOLDEN * 3), bx - 120.0, by, "palette");
    if (hub_profile.size() != 0) avatar(hub_profile, bx - 158.0, by, 11.0);
    sset(win_id ^ SALT_MODE, static_cast<float64>(hub_mode));

    if (hub_mode == 2 || win_h < th + hub_foot_h + 60.0) {  // the pill, or on its way to it
        global_alpha = 1.0;
        in_window = false;
        return false;
    }
    hub_body_y = win_y + th + 1.0;
    hub_body_h = win_h - th - 1.0 - hub_foot_h;
    clip_top = hub_body_y;
    clip_bottom = win_y + win_h - 1.0;
    hub_drawn = true;
    return true;
}

// Hub inside the PCX menu host frame (see host_create). Replays its fade-in each time the menu opens.
bool begin_host_hub(const std::string& title) {
    if (!host_visible()) {
        spring_reset(hash(title, SALT_SHOWN), 0.0);
        hub_drawn = false;
        win_drawn = false;
        active_id = 0; focus_id = 0; listen_id = 0; popup_open = false;
        return false;
    }
    use_host = true;
    bool open = begin_hub(title, 0, 0, 0, 0);
    use_host = false;
    return open;
}

void close_page() {
    if (!page_open) return;
    end_columns();
    row_pending = false;
    render::clip_pop();
    paint_cut = false;
    // 22 above the content (see open_page) and as much below: the last widget's gap and 14 more
    float64 view_h = hub_body_h, content_h = 22.0 + cur_y - content_top + 14.0;
    float64 track = hub_foot_h > 0.0 ? view_h - 4.0 : view_h - 22.0;  // clear of the resize grip
    float64 max_scroll = content_h > view_h ? content_h - view_h : 0.0;
    scroll_end(page_id ^ SALT_SCROLL, !input_blocked && in_rect(page_x, hub_body_y, page_w, view_h), max_scroll,
               page_x + page_w - 8.0, hub_body_y + 2.0, track, view_h / content_h, with_alpha(theme.text, 0.18));
    if (page_ghost) { input_blocked = page_saved_block; page_ghost = false; }
    clip_top = hub_body_y;
    clip_bottom = win_y + win_h - 1.0;
    global_alpha = hub_alpha;
    id_scope = 0;
    page_open = false;
}

// shown: 0..1 presence; offset: vertical shift in pixels; ghost: a page on its way out (no input).
void open_page(uint64 id, const std::string& title, const std::string& note, float64 shown, float64 offset, bool ghost) {
    global_alpha = hub_alpha * shown;
    page_id = id;
    id_scope = id;
    page_x = win_x + hub_side_w;
    page_w = win_w - hub_side_w;
    clip_top = hub_body_y;
    clip_bottom = hub_body_y + hub_body_h - 1.0;
    render::clip_push(vec2(page_x, clip_top), vec2(page_w, clip_bottom - clip_top));
    paint_cut = true; paint_cut_top = clip_top; paint_cut_bottom = clip_bottom;
    cur_x = page_x + 20.0;
    cur_w = page_w - 40.0 - 6.0;
    content_top = floor(clip_top + 22.0 - scroll_glide(page_id ^ SALT_SCROLL) + offset + 0.5);
    cur_x = floor(cur_x + 0.5);
    cur_y = content_top;
    col_active = false;
    row_pending = false;
    row_index = 0;
    page_open = true;
    page_ghost = ghost;
    if (ghost) { page_saved_block = input_blocked; input_blocked = true; }
    else hub_crumb = "";

    // page heading: the tab's name, its note under it
    float64 big = theme.font_px + 7.5;
    text_px(title, cur_x + 12.0, cur_y, theme.text, big);
    cur_y += render::get_text_size(font, title, big).y + 6.0;
    if (note.size() != 0) {
        float64 small = theme.font_px - 2.0;
        text_px(note, cur_x + 12.0, cur_y, theme.text_muted, small);
        cur_y += render::get_text_size(font, note, small).y;
    }
    cur_y += 12.0;
}

// A caption above the sidebar tabs that follow.
void hub_section(const std::string& label_text) {
    if (!hub_drawn) return;
    close_page();
    hub_labels.push_back(label_text);
    hub_ids.push_back(0);
    hub_icons.push_back(-1);
}

// A sidebar tab with an icon by name ("" or an unknown name: the label's first letter in a
// box). Returns true while its content should be emitted: while it is selected,
// and for the moment it takes to fade out after another tab was picked.
bool hub_tab(const std::string& label_text, const std::string& icon_name, const std::string& note) {
    if (!hub_drawn) return false;
    close_page();
    uint64 id = hash(label_text, win_id ^ 0x48554254);
    hub_labels.push_back(visible(label_text));
    hub_ids.push_back(id);
    hub_icons.push_back(icon_index(icon_name));
    if (hub_selected == 0) hub_selected = id;
    bool selected = id == hub_selected;
    // in at the pace of a state change, out quicker: the new content leads
    float64 shown = clampf(spring(id ^ SALT_SHOWN, selected ? 1.0 : 0.0, selected ? 0.34 : 0.20, 1.0), 0.0, 1.0);
    if (!selected && shown <= 0.003) return false;
    float64 offset = floor((selected ? 1.0 : -1.0) * hub_dir * 12.0 * (1.0 - shown) + 0.5);
    open_page(id, visible(label_text), note, shown, offset, !selected);
    return true;
}

// A bar of pill tabs inside a page (Cipher's tab bar): icon and label each, the selection a
// lighter pill that slides to the tab picked. Its label also becomes the footer's second crumb.
// `icons` may be shorter than `labels`. Returns true when the selection changed.
bool pill_tabs(const std::string& name, const std::vector<std::string>& labels, const std::vector<std::string>& icons, int64& index) {
    if (labels.size() == 0) return false;
    uint64 base = widget_id(name);
    float64 h = 42.0, x = floor(cur_x + 12.0), y = floor(cur_y);
    cur_y += h + 12.0;
    row_pending = false;
    row_index = 0;
    // the tabs: capsules a step in from the track's edge and a step apart
    std::vector<float64> widths, starts;
    float64 at = 6.0;
    for (uint64 i = 0; i < labels.size(); i += 1) {
        bool has_icon = i < icons.size() && icons[i].size() != 0;
        float64 w = floor(text_size(labels[i]).x + (has_icon ? 26.0 : 0.0) + 32.0 + 0.999);
        widths.push_back(w);
        starts.push_back(at);
        at += w + 6.0;
    }
    fill(x, y, at, h, ink_a(0.035), h * 0.5);
    outline(x, y, at, h, ink_a(0.07), h * 0.5);
    bool changed = false;
    std::vector<float64> hovers, presses;
    for (uint64 i = 0; i < labels.size(); i += 1) {
        uint64 tid = base ^ ((i + 1) * GOLDEN);
        bool hot, held;
        if (click_behavior(tid, x + starts[i], y + 6.0, widths[i], h - 12.0, hot, held) && index != static_cast<int64>(i)) {
            index = static_cast<int64>(i);
            changed = true;
        }
        hovers.push_back(spring_snappy(tid, hot ? 1.0 : 0.0));
        presses.push_back(spring_snappy(kid(tid, 2), held ? 1.0 : 0.0));
    }
    if (index < 0) index = 0;
    if (index >= static_cast<int64>(labels.size())) index = static_cast<int64>(labels.size()) - 1;
    // the pill: glides to the selected tab, stretching with its speed
    uint64 kx = base ^ SALT_IND, kw = base ^ SALT_IND ^ GOLDEN;
    float64 sel_x = spring_bouncy(kx, starts[static_cast<uint64>(index)]), sel_w = spring_bouncy(kw, widths[static_cast<uint64>(index)]);
    float64 stretch = fabs(sget(kx ^ SALT_VEL, 0.0)) * 0.012;
    if (stretch > 10.0) stretch = 10.0;
    Style pill = style_solid(with_alpha(mix(theme.raised, theme.text, theme.dark ? 0.24 : 0.08), 0.92), (h - 12.0) * 0.5);
    pill.stroke = theme.dark ? color(255, 255, 255, 76) : color(0, 0, 0, 26);
    pill.stroke_w = 1.0;
    pill.shadow = color(0, 0, 0, theme.dark ? 66 : 26);
    pill.shadow_blur = 10.0;
    pill.shadow_y = 3.0;
    paint_rect(x + sel_x - stretch * 0.5, y + 6.0, sel_w + stretch, h - 12.0, pill);
    // the labels: the selected one brightest, its icon in the accent
    for (uint64 i = 0; i < labels.size(); i += 1) {
        uint64 tid = base ^ ((i + 1) * GOLDEN);
        bool has_icon = i < icons.size() && icons[i].size() != 0;
        float64 k = clampf(spring_smooth(tid ^ SALT_SHOWN, index == static_cast<int64>(i) ? 1.0 : 0.0), 0.0, 1.0);
        float64 shade = (0.04 * hovers[i] + 0.03 * presses[i]) * (1.0 - k);
        if (shade > 0.002) fill(x + starts[i], y + 6.0, widths[i], h - 12.0, ink_a(shade), (h - 12.0) * 0.5);
        color c = mix(ink_a(0.60 + 0.2 * hovers[i]), ink_a(0.96), k);
        float64 content = (has_icon ? 26.0 : 0.0) + text_size(labels[i]).x;
        float64 ix = floor(x + starts[i] + (widths[i] - content) * 0.5 + 0.5);
        if (has_icon) {
            icon(icons[i], ix + 9.0, y + h * 0.5, 18.0, mix(c, theme.accent, k));
            ix += 26.0;
        }
        text_in_row(labels[i], ix, y, h, c);
    }
    if (!page_ghost) hub_crumb = labels[static_cast<uint64>(index)];
    return changed;
}

void end_hub() {
    if (!hub_drawn) { global_alpha = 1.0; in_window = false; return; }
    close_page();

    // sidebar, drawn from the tabs declared this frame; it scrolls when they do not fit
    float64 x = win_x, y = hub_body_y, w = hub_side_w, h = hub_body_h;
    fill(x + 1.0, y, w - 1.0, h, with_alpha(theme.sidebar, 0.55), 0.0);
    fill(x + w - 1.0, y, 1.0, h, with_alpha(theme.text, 0.07), 0.0);
    float64 side_scroll = sget(win_id ^ SALT_SIDE, 0.0);
    float64 iy = y + 8.0 - floor(scroll_glide(win_id ^ SALT_SIDE) + 0.5), ix = x + 8.0, iw = w - 17.0, item = 36.0;
    float64 list_top = iy;
    clip_top = y;
    clip_bottom = y + h;
    render::clip_push(vec2(x, y), vec2(w - 1.0, h));
    int64 selected_index = -1, clicked_index = -1;
    for (uint64 i = 0; i < hub_ids.size(); i += 1)
        if (hub_ids[i] == hub_selected) selected_index = static_cast<int64>(i);
    bool first = true;
    for (uint64 i = 0; i < hub_ids.size(); i += 1) {
        uint64 id = hub_ids[i];
        if (id == 0) {
            // a section: its name, small, upper case and a little spaced out
            float64 sh = first ? 30.0 : 44.0, px = theme.font_px - 3.5;
            float64 th = render::get_text_size(font, "A", px).y;
            spaced_text(upper(hub_labels[i]), ix + 12.0, iy + sh - 11.0 - th * 0.5, with_alpha(theme.text, 0.42), px, 1.1);
            iy += sh;
            first = false;
            continue;
        }
        first = false;
        bool hot, held;
        if (click_behavior(id, ix, iy, iw, item, hot, held) && hub_selected != id) clicked_index = static_cast<int64>(i);
        bool selected = hub_selected == id;
        float64 hover = spring_snappy(id, hot ? 1.0 : 0.0);
        float64 on = clampf(spring_smooth(id ^ SALT_IND, selected ? 1.0 : 0.0), 0.0, 1.0);
        float64 shade = 0.045 * hover + 0.10 * on + (held ? 0.03 : 0.0);
        if (shade > 0.002) fill(ix, iy, iw, item, with_alpha(theme.text, shade), theme.rounding);
        if (on > 0.004) {
            // the stroke and its light open from the left as the tab is selected
            float64 open_w = (iw + 4.0) * (1.0 - (1.0 - on) * (1.0 - on) * (1.0 - on));
            float64 top = iy - 2.0 > y ? iy - 2.0 : y;
            float64 bottom = iy + item + 2.0 < y + h ? iy + item + 2.0 : y + h;
            if (bottom > top) {
                render::clip_push(vec2(ix - 2.0, top), vec2(open_w, bottom - top));
                outline(ix, iy, iw, item, with_alpha(theme.text, 0.42 * on), theme.rounding);
                comet(ix + 0.5, iy + 0.5, iw - 1.0, item - 1.0, theme.rounding, on);
                render::clip_pop();
            }
        }
        float64 lit = on > hover ? on : hover;
        color icon_color = with_alpha(theme.text, 0.58 + 0.2 * hover + 0.42 * on);
        if (hub_icons[i] >= 0) icon_at(hub_icons[i], ix + 21.0, iy + item * 0.5, 18.0, icon_color);
        else glyph(hub_labels[i], ix + 21.0, iy + item * 0.5, icon_color);
        text_in_row(hub_labels[i], ix + 42.0, iy, item, with_alpha(theme.text, 0.70 + 0.25 * lit));
        iy += item + 6.0;
    }
    render::clip_pop();
    if (clicked_index >= 0) {
        hub_dir = clicked_index > selected_index ? 1.0 : -1.0;
        hub_selected = hub_ids[static_cast<uint64>(clicked_index)];
        selected_index = clicked_index;
    }
    float64 list_h = iy - list_top + 16.0, max_side = list_h > h ? list_h - h : 0.0;
    if (!input_blocked && scroll_delta != 0.0 && in_rect(x, y, w, h)) side_scroll -= scroll_delta * 40.0;
    sset(win_id ^ SALT_SIDE, clampf(side_scroll, 0.0, max_side));

    clip_top = win_y;
    clip_bottom = win_y + win_h;
    if (hub_foot_h > 0.0) {
        float64 fy = win_y + win_h - hub_foot_h, cy = fy + hub_foot_h * 0.5;
        float64 right = win_x + win_w - 1.0, bottom = win_y + win_h - 1.0;
        fill(win_x + 1.0, fy, win_w - 2.0, 1.0, with_alpha(theme.text, 0.07), 0.0);

        // where you are: the tab's icon and name, then the tab bar's selection
        float64 fx = win_x + 18.0;
        if (selected_index >= 0) {
            uint64 si = static_cast<uint64>(selected_index);
            float64 come = clampf(spring_smooth(hub_ids[si] ^ SALT_BTN, 1.0), 0.0, 1.0);
            if (hub_icons[si] >= 0) icon_at(hub_icons[si], fx + 8.0, cy, 15.0, with_alpha(theme.text, 0.85 * come));
            fx += 24.0;
            float64 small = theme.font_px - 2.5;
            float64 th = render::get_text_size(font, "Ag", small).y;
            text_px(hub_labels[si], fx, cy - th * 0.5, with_alpha(theme.text, 0.78), small);
            fx += render::get_text_size(font, hub_labels[si], small).x + 8.0;
            float64 crumb = clampf(spring_smooth(win_id ^ SALT_BTN ^ SALT_IND, hub_crumb.size() != 0 ? 1.0 : 0.0), 0.0, 1.0);
            if (crumb > 0.004 && hub_crumb.size() != 0) {
                icon("chevron-right", fx + 6.0, cy, 13.0, with_alpha(theme.text, 0.30 * crumb));
                text_px(hub_crumb, fx + 18.0, cy - th * 0.5, with_alpha(theme.text, 0.52 * crumb), small);
            }
        }

        // the corner tile: the mark, who you are, the version
        float64 name_px = theme.font_px - 2.0, version_px = theme.font_px - 3.0;
        float64 name_w = hub_profile.size() != 0 ? render::get_text_size(font, hub_profile, name_px).x : 0.0;
        float64 version_w = hub_version.size() != 0 ? render::get_text_size(font, hub_version, version_px).x : 0.0;
        float64 slant = 14.0 * hub_foot_h / theme.title_height;
        float64 version_x = right - 18.0 - version_w;
        float64 name_x = version_x - (name_w > 0.0 && version_w > 0.0 ? 8.0 : 0.0) - name_w;
        float64 mark_x = name_x - 10.0 - 8.0;
        float64 tile_w = right - (mark_x - 8.0 - 14.0) - slant * 0.5;
        float64 corner = theme.window_rounding - 1.0;
        if (corner > hub_foot_h) corner = hub_foot_h;
        strip_tile(right - tile_w, right - tile_w - slant, right, right, fy, bottom, 0.0, corner, theme.accent, mix(theme.accent, theme.accent2, 0.8));
        hub_mark(mark_x, cy);
        if (name_w > 0.0) text_px(hub_profile, name_x, cy - render::get_text_size(font, hub_profile, name_px).y * 0.5, with_alpha(theme.accent_text, 0.95), name_px);
        if (version_w > 0.0) text_px(hub_version, version_x, cy - render::get_text_size(font, hub_version, version_px).y * 0.5, with_alpha(theme.accent_text, 0.68), version_px);
    } else if (hub_mode == 0) {  // resize grip (with a footer the corner tile sits there)
        float64 gx = win_x + win_w - 8.0, gy = win_y + win_h - 8.0;
        bool near_grip = active_id == (win_id ^ SALT_RW) || in_rect(gx - 10.0, gy - 10.0, 18.0, 18.0);
        color c = near_grip ? theme.accent : theme.border;
        line(vec2(gx - 9.0, gy), vec2(gx, gy - 9.0), c, 1.5);
        line(vec2(gx - 4.0, gy), vec2(gx, gy - 4.0), c, 1.5);
    }

    global_alpha = 1.0;
    in_window = false;
    win_drawn = false;
    hub_drawn = false;
}

}  // namespace eui
