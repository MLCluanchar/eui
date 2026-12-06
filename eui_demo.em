// eui_demo.em - a tour of every widget in eui.em, laid out after Esia Cipher's demo.
//
// Put the eui folder in your Perception scripts folder and load this file: includes are
// resolved from the scripts folder, so the line below expects eui/eui.em there.

#include "eui/eui.em"

namespace eui_demo {

std::vector<std::string> t_overview, i_overview, t_buttons, i_buttons, t_toggles, i_toggles, t_sliders, i_sliders, t_inputs, i_inputs,
                         t_menus, i_menus, t_structure, i_structure, t_data, i_data, t_notes, i_notes, t_themes, i_themes;
int64 tab_overview = 0, tab_buttons = 0, tab_toggles = 0, tab_sliders = 0, tab_inputs = 0, tab_menus = 0, tab_structure = 0, tab_data = 0,
      tab_notes = 0, tab_themes = 0;

// overview
bool across = false;
float64 job = 0.0;
int64 sent = 0;
// buttons
bool following = false, buttons_on = true;
// toggles
bool sound = true, haptics = true, telemetry = false, updates = true;
bool check_a = true, check_b = false, check_c = false, check_lock = true;
int64 flags = 1, api = 0, picked = 1;
// sliders
float64 scale = 1.0, speed = 0.6, opacity = 0.8, gamma = 2.2, volume = 0.5;
int64 quality = 3, threads = 8;
float64 bands[6] = {0.62, 0.48, 0.70, 0.52, 0.36, 0.58};
// inputs
std::string display_name = "Operator", search = "", secret = "hunter2", host = "localhost", notes = "";
float64 gain = 0.75, ratio = 1.618;
int64 samples = 16;
// menus
int64 backend = 0, text_mode = 1, face = 0;
std::vector<std::string> backends, text_modes, faces;
std::string last_pick = "nothing yet";
// structure
bool vsync = true, hdr = false, spatial = true, ipv6 = false;
float64 fov = 90.0, master = 0.8;
int64 file = 2;
// data
float64 drag_speed = 1.0, drag_offset = 0.0;
int64 drag_samples = 64;
color accent_pick = color(90, 169, 255, 255), tint_pick = color(255, 176, 0, 255), picker_pick = color(157, 123, 255, 255);
std::vector<std::string> list_items;
int64 list_selected = 2, swatch = -1;
std::vector<std::string> columns, file_names, file_kinds;
std::vector<float64> weights, frames, builds;
std::vector<int64> file_sizes, file_days, order;
// notifications
float64 stay = 4.0;
// themes
int64 theme_index = 5;

void add(std::vector<std::string>& labels, std::vector<std::string>& icons, const std::string& label, const std::string& icon_name) {
    labels.push_back(label);
    icons.push_back(icon_name);
}

void add_file(const std::string& name, const std::string& kind, int64 size, int64 days) {
    order.push_back(static_cast<int64>(file_names.size()));
    file_names.push_back(name);
    file_kinds.push_back(kind);
    file_sizes.push_back(size);
    file_days.push_back(days);
}

bool file_before(int64 a, int64 b, int64 column) {
    uint64 x = static_cast<uint64>(a), y = static_cast<uint64>(b);
    if (column == 0) return file_names[x] < file_names[y];
    if (column == 1) return file_kinds[x] < file_kinds[y];
    if (column == 2) return file_sizes[x] < file_sizes[y];
    return file_days[x] < file_days[y];
}

void sort_files(int64 column, bool ascending) {
    for (uint64 i = 1; i < order.size(); i += 1) {
        for (uint64 k = i; k > 0; k -= 1) {
            bool swap = ascending ? file_before(order[k], order[k - 1], column) : file_before(order[k - 1], order[k], column);
            if (!swap) break;
            int64 held = order[k];
            order[k] = order[k - 1];
            order[k - 1] = held;
        }
    }
}

// A drop on a track: it follows a loose spring, and bounces off the ends it is thrown past.
void drop_track() {
    float64 x = eui::cur_x + 12.0, y = eui::cur_y, w = eui::cur_w - 24.0, h = 64.0;
    eui::cur_y += h + eui::theme.gap;
    eui::card(x, y, w, h);
    float64 x0 = x + 34.0, x1 = x + w - 34.0, cy = y + h * 0.5;
    for (int64 i = 0; i <= 20; i += 1) {
        float64 tick = i % 5 == 0 ? 12.0 : 6.0;
        eui::fill(x0 + (x1 - x0) * static_cast<float64>(i) / 20.0, cy - tick * 0.5, 1.0, tick, eui::with_alpha(eui::theme.text, i % 5 == 0 ? 0.22 : 0.12), 0.0);
    }
    eui::fill(x0, cy - 1.5, x1 - x0, 3.0, eui::with_alpha(eui::theme.accent, 0.55), 1.5);
    float64 k = eui::spring(eui::widget_id("##drop"), across ? 1.0 : 0.0, 0.55, 0.62);
    if (k > 1.0) k = 1.0 - (k - 1.0) * 0.6;
    if (k < 0.0) k = -k * 0.6;
    vec2 at = vec2(x0 + (x1 - x0) * k, cy);
    eui::circle(at, 17.0, eui::with_alpha(eui::theme.accent, 0.25), 1.0, true);
    eui::circle(at, 12.0, eui::theme.accent, 1.0, true);
    eui::circle(vec2(at.x - 4.0, at.y - 4.0), 3.0, eui::with_alpha(color(255, 255, 255, 255), 0.7), 1.0, true);
}

void page_overview() {
    eui::pill_tabs("##overview", t_overview, i_overview, tab_overview);
    if (tab_overview == 0) {
        eui::group("Panels");
        eui::row("Shader painter", "Shadows, gradients and exact rounded corners through a custom shader. Off: plain rectangles.");
        eui::toggle("##painter", eui::paint_enabled);
        eui::row("Frosted glass", "Experimental: blurs what is behind the window. Needs the shader painter.");
        eui::toggle("##glass", eui::glass);
        eui::row("Frost", "How much the glass blurs what lies behind it.");
        eui::slider_float("##blur", eui::glass_blur, 0.0, 12.0, 1);
    } else if (tab_overview == 1) {
        eui::group("The clock");
        eui::row("Time scale", "Every animation runs on this clock: slow it down to watch one.");
        eui::slider_float("##timescale", eui::time_scale, 0.05, 1.5, 2);
        eui::row("Pause", "Every spring stops where it is; step them a frame at a time.");
        eui::toggle("##paused", eui::paused);
        eui::row("Step one frame", "A sixtieth of a second, while paused.");
        eui::begin_disabled(!eui::paused);
        if (eui::button_kind("Step", eui::BTN_SECONDARY, "step-forward")) eui::step_pending = true;
        eui::end_disabled();
        eui::group("Interrupt it");
        eui::row("Send the drop across", "Click again before it lands: it turns around from where it is, at its speed.");
        if (eui::button_kind(across ? "Back###drop-button" : "Across###drop-button", eui::BTN_PRIMARY, across ? "rewind" : "play")) across = !across;
        drop_track();
    } else {
        job += eui::dt * 0.12;
        if (job > 1.2) job = 0.0;
        eui::group("Progress");
        eui::row("Indexing", "A job that knows how far it is.");
        eui::progress_bar(job);
        eui::row("Syncing", "No end in sight: an indeterminate bar.");
        eui::progress_bar(-1.0);
    }
}

void page_buttons() {
    eui::pill_tabs("##buttons", t_buttons, i_buttons, tab_buttons);
    if (tab_buttons == 0) {
        eui::group("Kinds");
        eui::button_kind("Primary", eui::BTN_PRIMARY, "");
        eui::same_line(6.0);
        eui::button("Secondary");
        eui::same_line(6.0);
        eui::button_kind("Outline", eui::BTN_OUTLINE, "");
        eui::same_line(6.0);
        eui::button_kind("Ghost", eui::BTN_GHOST, "");
        eui::same_line(6.0);
        eui::button_kind("Delete", eui::BTN_DANGER, "trash");
        eui::group("With icons");
        eui::button_kind("Deploy", eui::BTN_PRIMARY, "rocket");
        eui::same_line(6.0);
        eui::button_kind("Run", eui::BTN_SECONDARY, "terminal");
        eui::same_line(6.0);
        eui::icon_button("##copy", "copy", "Copy");
        eui::same_line(6.0);
        eui::icon_button("##refresh", "refresh-cw", "Refresh");
        eui::same_line(6.0);
        eui::icon_button("##settings", "settings", "Settings");
    } else if (tab_buttons == 1) {
        eui::group("Storage");
        eui::row("Clear the cache", "Removes 1.2 GB of rasterized glyphs and icons.");
        eui::button_kind("Clear", eui::BTN_SECONDARY, "");
        eui::row("Export the settings", "A file you can take to another machine.");
        eui::button_kind("Export", eui::BTN_OUTLINE, "package");
        eui::row("Reset everything", "Back to the defaults - this cannot be undone.");
        eui::button_kind("Reset", eui::BTN_DANGER, "");
    } else {
        eui::group("A label and a kind that change");
        eui::row("Follow the channel", "The button blends into its new kind as its label rolls over.");
        if (eui::button_kind(following ? "Following###follow" : "Follow###follow", following ? eui::BTN_SECONDARY : eui::BTN_PRIMARY, following ? "check" : "plus")) following = !following;
        eui::group("Disabled");
        eui::row("Buttons enabled", "The buttons under it dim as they are disabled.");
        eui::toggle("##buttons-on", buttons_on);
        eui::begin_disabled(!buttons_on);
        eui::button_kind("Save", eui::BTN_PRIMARY, "");
        eui::same_line(6.0);
        eui::button("Discard");
        eui::same_line(6.0);
        eui::small_button("Small", eui::BTN_SECONDARY);
        eui::same_line(6.0);
        eui::small_button("Small primary", eui::BTN_PRIMARY);
        eui::end_disabled();
    }
}

void page_toggles() {
    eui::pill_tabs("##toggles", t_toggles, i_toggles, tab_toggles);
    if (tab_toggles == 0) {
        eui::group("Device");
        eui::row("Sound effects", "");
        eui::toggle("##sound", sound);
        eui::row("Haptics", "A tick under the finger as a switch turns.");
        eui::toggle("##haptics", haptics);
        eui::row("Telemetry", "Anonymous frame times, to tune the renderer.");
        eui::toggle("##telemetry", telemetry);
        eui::row("Update automatically", "");
        eui::toggle("##updates", updates);
    } else if (tab_toggles == 1) {
        eui::group("Overlays");
        eui::checkbox("Show hit boxes", check_a);
        eui::checkbox("Show glyph pages", check_b);
        eui::checkbox("Show backdrop captures", check_c);
        eui::row("Lock the layout", "A check box in a row.");
        eui::checkbox("##lock", check_lock);
        eui::group("Flags");
        eui::checkbox_flags("Bold", flags, 1);
        eui::same_line(18.0);
        eui::checkbox_flags("Italic", flags, 2);
        eui::same_line(18.0);
        eui::checkbox_flags("Underline", flags, 4);
    } else {
        eui::group("Radio buttons");
        eui::radio("Direct3D 12", api, 0);
        eui::same_line(18.0);
        eui::radio("Vulkan", api, 1);
        eui::same_line(18.0);
        eui::radio("OpenGL", api, 2);
        eui::group("Selectables");
        if (eui::selectable("Graphite", picked == 0, "palette")) picked = 0;
        if (eui::selectable("Matrix", picked == 1, "terminal")) picked = 1;
        if (eui::selectable("Neon", picked == 2, "zap")) picked = 2;
        if (eui::selectable("Amber", picked == 3, "sun")) picked = 3;
    }
}

void page_sliders() {
    eui::pill_tabs("##sliders", t_sliders, i_sliders, tab_sliders);
    if (tab_sliders == 0) {
        eui::group("Display");
        eui::row("Render scale", "Pixels per UI unit. Drag it: the knob turns into a drop.");
        eui::slider_float("##scale", scale, 0.5, 2.0, 2);
        eui::row("Animation speed", "");
        eui::slider_float("##speed", speed, 0.0, 1.0, 2);
        eui::row("Quality", "0 is the fastest, 5 the finest.");
        eui::slider_int("##quality", quality, 0, 5);
    } else if (tab_sliders == 1) {
        eui::group("Equalizer");
        const std::string names[6] = {"60 Hz", "230 Hz", "910 Hz", "3.6 kHz", "14 kHz", "Gain"};
        for (int64 i = 0; i < 6; i += 1) {
            if (i > 0) eui::same_line(26.0);
            eui::vslider_float(names[i], 56.0, 180.0, bands[i], 0.0, 1.0, 2);
        }
    } else {
        eui::group("Renderer");
        eui::slider_int("Worker threads", threads, 1, 32);
        eui::slider_float("Opacity##2", opacity, 0.0, 1.0, 2);
        eui::slider_float("Gamma", gamma, 1.0, 3.0, 2);
        eui::slider_float("Volume", volume, 0.0, 1.0, 2);
    }
}

void page_inputs() {
    eui::pill_tabs("##inputs", t_inputs, i_inputs, tab_inputs);
    if (tab_inputs == 0) {
        eui::group("Fields");
        eui::row("Display name", "Shown in the footer and on notifications.");
        eui::text_input("##name", display_name, 24);
        eui::row("Search", "");
        eui::text_input_ex("##search", search, 32, "Type to filter the icons...", false);
        eui::row("Password", "Stars for the characters.");
        eui::text_input_ex("##secret", secret, 32, "", true);
        eui::row("Host", "");
        eui::text_input("##host", host, 40);
    } else if (tab_inputs == 1) {
        eui::group("Numbers");
        eui::row("Gain", "Type a value or step it.");
        eui::input_float("##gain", gain, 0.05, 2);
        eui::row("Samples", "");
        eui::input_int("##count", samples, 1);
        eui::input_float("Ratio", ratio, 0.0, 3);
    } else {
        eui::group("Several lines");
        eui::text_multiline("##notes", notes, 160.0, 600);
        eui::caption("Click it and type; Enter starts a new line, Escape lets go of the keyboard.");
    }
}

void page_menus() {
    eui::pill_tabs("##menus", t_menus, i_menus, tab_menus);
    if (tab_menus == 0) {
        eui::group("Combos");
        eui::row("Graphics API", "The backend the renderer draws with.");
        eui::combo("##api", backends, backend);
        eui::row("Text rendering", "");
        eui::combo("##text", text_modes, text_mode);
        eui::combo("Interface font", faces, face);
    } else if (tab_menus == 1) {
        eui::group("Context menu");
        eui::row("Right-click the button", "A context menu with icons, shortcuts and a submenu. Last pick: " + last_pick + ".");
        eui::button("Right-click me");
        if (eui::begin_context_menu("##ctx")) {
            if (eui::menu_item("Copy", "Ctrl+C", "copy", true)) last_pick = "Copy";
            if (eui::menu_item("Duplicate", "Ctrl+D", "layers", true)) last_pick = "Duplicate";
            if (eui::begin_submenu("Move to")) {
                if (eui::menu_item("Overview", "", "", true)) last_pick = "Move to Overview";
                if (eui::menu_item("Archive", "", "", true)) last_pick = "Move to Archive";
                eui::menu_item("Trash", "", "", false);
                eui::end_submenu();
            }
            eui::menu_separator();
            if (eui::menu_item("Delete", "Del", "trash", true)) last_pick = "Delete";
            eui::end_menu();
        }
    } else {
        eui::group("Dialog");
        eui::row("A modal dialog", "Over a scrim; a click beside it shakes it.");
        if (eui::button_kind("Open dialog", eui::BTN_PRIMARY, "")) eui::open_modal("Delete 3 snapshots?");
    }
}

bool tested = false;

void tree_file(const std::string& name, int64 index, const std::string& icon_name) {
    if (eui::selectable(name, file == index, icon_name)) file = index;
}

void page_structure() {
    eui::pill_tabs("##structure", t_structure, i_structure, tab_structure);
    if (tab_structure == 0) {
        if (eui::header("Display", true)) {
            eui::row("Vertical sync", "Frames wait for the display's refresh.");
            eui::toggle("##vsync", vsync);
            eui::row("HDR output", "On displays that take it.");
            eui::begin_disabled(!vsync);
            eui::toggle("##hdr", hdr);
            eui::end_disabled();
            eui::row("Field of view", "");
            eui::slider_float("##fov", fov, 60.0, 120.0, 0);
        }
        if (eui::header("Audio", false)) {
            eui::row("Master volume", "");
            eui::slider_float("##master", master, 0.0, 1.0, 2);
            eui::row("Spatial audio", "Sound placed around the listener.");
            eui::toggle("##spatial", spatial);
        }
        if (eui::header("Network", false)) {
            eui::row("Prefer IPv6", "");
            eui::toggle("##ipv6", ipv6);
            eui::row("Test the connection", "Pings the update server.");
            if (eui::button_kind(tested ? "Connected###test" : "Test###test", eui::BTN_SECONDARY, tested ? "check" : "radar")) tested = !tested;
        }
    } else {
        eui::group("Project");
        if (eui::tree_node("eui", true, "folder")) {
            if (eui::tree_node("render", false, "folder")) {
                tree_file("painter.em", 0, "file");
                tree_file("icons.em", 1, "file");
                eui::tree_pop();
            }
            if (eui::tree_node("text", true, "folder")) {
                tree_file("fields.em", 2, "file");
                tree_file("wrap.em", 3, "file");
                eui::tree_pop();
            }
            tree_file("eui.em", 4, "code");
            eui::tree_pop();
        }
        if (eui::tree_node("docs", false, "folder")) {
            tree_file("README.md", 5, "file-text");
            tree_file("LICENSE", 6, "file-text");
            eui::tree_pop();
        }
    }
}

void page_data() {
    eui::pill_tabs("##data", t_data, i_data, tab_data);
    if (tab_data == 0) {
        eui::group("Drag a number");
        eui::row("Speed", "Drag sideways: Shift is faster, Alt finer; a double click types.");
        eui::drag_float("##speed", drag_speed, 0.005, 0.0, 4.0, 3);
        eui::row("Samples", "Whole numbers from 1 to 256.");
        eui::drag_int("##samples", drag_samples, 0.25, 1, 256);
        eui::row("Offset", "No range: as far as it is dragged.");
        eui::drag_float("##offset", drag_offset, 0.1, 0.0, 0.0, 1);
    } else if (tab_data == 1) {
        eui::group("Edit");
        eui::row("Accent", "The swatch opens the picker; or type a hex code.");
        eui::color_edit("##accent", accent_pick, true);
        eui::row("Tint", "Three channels, no alpha.");
        eui::color_edit("##tint", tint_pick);
        eui::group("Picker");
        eui::color_picker("##picker", picker_pick);
        eui::group("Swatches");
        const color swatches[7] = {color(255, 93, 108, 255), color(245, 184, 61, 255), color(61, 214, 140, 255), color(91, 168, 255, 255),
                                   color(157, 123, 255, 255), color(255, 63, 216, 255), color(255, 255, 255, 128)};
        for (int64 i = 0; i < 7; i += 1) {
            if (i > 0) eui::same_line(10.0);
            if (eui::color_button("##swatch" + std::to_string(i), swatches[i], 36.0, false)) picker_pick = swatches[i];
        }
    } else if (tab_data == 2) {
        eui::group("List box");
        eui::list_box("##list", list_items, list_selected, 5);
    } else if (tab_data == 3) {
        eui::group("Files");
        if (eui::begin_table("##files", columns, weights)) {
            if (eui::table_sort_changed()) sort_files(eui::table_sort_column(), eui::table_sort_ascending());
            for (uint64 i = 0; i < order.size(); i += 1) {
                uint64 f = static_cast<uint64>(order[i]);
                eui::table_row_key(order[i]);
                eui::table_cell(file_names[f], eui::theme.text);
                eui::table_cell(file_kinds[f], eui::theme.text_muted);
                eui::table_cell(std::to_string(file_sizes[f]) + " KB", eui::theme.text);
                if (file_days[f] == 0) eui::table_cell("today", eui::note_color(eui::NOTE_SUCCESS));
                else eui::table_cell(std::to_string(file_days[f]) + (file_days[f] == 1 ? " day ago" : " days ago"), eui::theme.text);
            }
            eui::end_table();
        }
        eui::caption("Click a header to sort by it (the rows travel to their places), again to reverse; drag the borders between headers.");
    } else {
        eui::group("Frame times");
        eui::plot_lines("##frames", frames, 150.0, 0.0, 0.0);
        eui::group("Builds per hour");
        eui::plot_bars("##builds", builds, 150.0, 0.0, 0.0);
        eui::caption("The values glide as they change; the pointer reads them.");
    }
}

void page_themes() {
    eui::pill_tabs("##themes", t_themes, i_themes, tab_themes);
    if (tab_themes == 0) {
        eui::group("Pick one");
        float64 gap = 12.0, w = floor((eui::cur_w - 24.0 - gap * 2.0) / 3.0);
        for (int64 i = 0; i < eui::THEME_COUNT; i += 1) {
            if (i % 3 != 0) eui::same_line(gap);
            else if (i > 0) eui::spacing(gap - eui::theme.gap);
            if (eui::theme_card(i, theme_index == i, w, 124.0)) {
                theme_index = i;
                eui::theme_cipher(i);
            }
        }
    } else {
        eui::group("Metrics");
        eui::row("Rounding", "The corners of the controls.");
        eui::slider_float("##rounding", eui::theme.rounding, 0.0, 16.0, 0);
        eui::row("Window rounding", "");
        eui::slider_float("##window-rounding", eui::theme.window_rounding, 0.0, 28.0, 0);
        eui::row("Font size", "");
        eui::slider_float("##font", eui::theme.font_px, 12.0, 20.0, 1);
    }
}

void page_icons() {
    eui::group("The set");
    eui::spacing(4.0);
    float64 cell = 92.0;
    int64 per_row = static_cast<int64>(eui::cur_w / cell);
    if (per_row < 1) per_row = 1;
    for (int64 i = 0; i < eui::ICON_COUNT; i += 1) {
        float64 gx = eui::cur_x + 12.0 + cell * static_cast<float64>(i % per_row);
        float64 gy = eui::cur_y + 62.0 * static_cast<float64>(i / per_row);
        eui::icon_at(i, gx + cell * 0.5 - 6.0, gy + 12.0, 20.0, eui::theme.text);
        vec2 size = render::get_text_size(eui::font, eui::ICON_NAMES[i], 11.0);
        eui::text_px(eui::ICON_NAMES[i], gx + cell * 0.5 - 6.0 - size.x * 0.5, gy + 30.0, eui::theme.text_muted, 11.0);
    }
    eui::spacing(62.0 * static_cast<float64>((eui::ICON_COUNT + per_row - 1) / per_row));
}

void draw(int64 widget) {
    eui::begin_frame();
    eui::hub_footer(display_name, "v1.0");
    bool open = eui::begin_host_hub("eui");
    if (eui::hub_palette_clicked()) {
        theme_index = (theme_index + 1) % eui::THEME_COUNT;
        eui::theme_cipher(theme_index);
    }
    if (open) {
        eui::hub_section("Start");
        if (eui::hub_tab("Overview", "layout-grid", "Glass, motion and the session")) page_overview();
        eui::hub_section("Controls");
        if (eui::hub_tab("Buttons", "mouse-pointer-click", "Kinds, icons and states")) page_buttons();
        if (eui::hub_tab("Toggles", "toggle-right", "Switches, check boxes and choices")) page_toggles();
        if (eui::hub_tab("Sliders", "sliders-horizontal", "In rows, vertical and with a label column")) page_sliders();
        if (eui::hub_tab("Inputs", "text-cursor-input", "Text, numbers and notes")) page_inputs();
        if (eui::hub_tab("Menus", "menu", "Combos, context menus and dialogs")) page_menus();
        if (eui::hub_tab("Structure", "list-tree", "Headers and trees")) page_structure();
        if (eui::hub_tab("Data", "database", "Drags, colors, list boxes, tables and plots")) page_data();
        eui::hub_section("Style");
        if (eui::hub_tab("Themes", "palette", "Eight themes, after Cipher's")) page_themes();
        if (eui::hub_tab("Icons", "star", "The built-in Lucide set")) page_icons();
    }
    eui::end_hub();
    if (open) {
        if (eui::begin_modal("Delete 3 snapshots?", 400.0)) {
            eui::text_wrapped("The snapshots are removed from this device. This cannot be undone.", eui::theme.text_muted);
            eui::spacing(6.0);
            float64 half = floor((eui::cur_w - 24.0 - 6.0) * 0.5);
            eui::next_width(half);
            if (eui::button_kind("Delete", eui::BTN_DANGER, "")) {
                eui::close_modal();
            }
            eui::same_line(6.0);
            eui::next_width(half);
            if (eui::button_kind("Cancel", eui::BTN_SECONDARY, "")) eui::close_modal();
            eui::end_modal();
        }
    } else eui::close_modal();
    eui::end_frame();
}

void setup() {
    add(t_overview, i_overview, "Glass", "droplets");
    add(t_overview, i_overview, "Motion", "orbit");
    add(t_overview, i_overview, "Session", "activity");
    add(t_buttons, i_buttons, "Kinds", "shapes");
    add(t_buttons, i_buttons, "In rows", "rows-3");
    add(t_buttons, i_buttons, "States", "toggle-right");
    add(t_toggles, i_toggles, "Switches", "toggle-right");
    add(t_toggles, i_toggles, "Check boxes", "square-check");
    add(t_toggles, i_toggles, "Choices", "list-checks");
    add(t_sliders, i_sliders, "In rows", "sliders-horizontal");
    add(t_sliders, i_sliders, "Vertical", "sliders-vertical");
    add(t_sliders, i_sliders, "Label column", "columns-3");
    add(t_inputs, i_inputs, "Text", "type");
    add(t_inputs, i_inputs, "Numbers", "hash");
    add(t_inputs, i_inputs, "Notes", "file-text");
    add(t_menus, i_menus, "Combos", "chevrons-up-down");
    add(t_menus, i_menus, "Context menu", "mouse-pointer-click");
    add(t_menus, i_menus, "Dialog", "message-square");
    add(t_structure, i_structure, "Headers", "panel-top");
    add(t_structure, i_structure, "Tree", "list-tree");
    add(t_data, i_data, "Drags", "move-horizontal");
    add(t_data, i_data, "Colors", "pipette");
    add(t_data, i_data, "Lists", "list");
    add(t_data, i_data, "Table", "table");
    add(t_data, i_data, "Plots", "chart-line");
    add(t_themes, i_themes, "Themes", "palette");
    add(t_themes, i_themes, "Metrics", "sliders-horizontal");

    backends.push_back("Direct3D 12");
    backends.push_back("Direct3D 11");
    backends.push_back("Vulkan");
    backends.push_back("OpenGL");
    backends.push_back("Metal");
    backends.push_back("Software");
    text_modes.push_back("Design outlines");
    text_modes.push_back("Light hinting");
    text_modes.push_back("Crisp (GDI)");
    text_modes.push_back("ClearType");
    faces.push_back("Inter");
    faces.push_back("Segoe UI");
    faces.push_back("Monospace");

    const std::string items[10] = {"Direct3D 12", "Direct3D 11", "Vulkan", "OpenGL", "Metal", "Direct3D 10", "Direct3D 9", "OpenGL ES", "WebGPU", "Software"};
    for (int64 i = 0; i < 10; i += 1) list_items.push_back(items[i]);

    columns.push_back("Name");
    columns.push_back("Kind");
    columns.push_back("Size");
    columns.push_back("Changed");
    weights.push_back(2.2);
    weights.push_back(1.2);
    weights.push_back(1.0);
    weights.push_back(1.2);
    add_file("painter.em", "Script", 48, 0);
    add_file("icons.em", "Script", 212, 3);
    add_file("README.md", "Text", 6, 1);
    add_file("hero.png", "Image", 840, 12);
    add_file("themes.json", "Data", 3, 0);
    add_file("LICENSE", "Text", 1, 40);
    add_file("fields.em", "Script", 31, 7);

    for (int64 i = 0; i < 48; i += 1) {
        float64 t = static_cast<float64>(i);
        frames.push_back(8.0 + sin(t * 0.45) * 2.2 + sin(t * 1.7) * 0.9 + (i % 11 == 0 ? 5.0 : 0.0));
    }
    const float64 per_hour[12] = {3.0, 5.0, 4.0, 8.0, 12.0, 9.0, 14.0, 11.0, 7.0, 10.0, 6.0, 4.0};
    for (int64 i = 0; i < 12; i += 1) builds.push_back(per_hour[i]);
}

}  // namespace eui_demo

int64 main() {
    eui_demo::setup();
    eui::theme_cipher(eui_demo::theme_index);
    if (!eui::host_create("eui", 920, 640, reinterpret_cast<int64>(eui_demo::draw))) {
        println("[eui] could not register in the PCX taskbar");
        return 0;
    }
    println("[eui] demo loaded - open it from the PCX menu taskbar");
    return 1;
}

int64 unload() {
    eui::host_destroy();
    return 0;
}
