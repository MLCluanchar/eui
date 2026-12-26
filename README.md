# eui

An immediate-mode UI kit for [enma](https://perception.cx) scripts on Perception PCX: one file,
`eui.em`, that draws a flat, animated settings window with a sidebar, pages, tab bars and the
usual controls. Its layout, metrics, themes and motion are a port of
[Esia Cipher](https://github.com/0xDEADBEEFC0DEBABE/EsiaCipher) to enma.

It is a front end only. It uses `render::*`, `key_down`, `get_mouse_pos`, `get_scroll_delta` and
`now_us`, and nothing else: no process access, no memory access, no network.

![The demo's overview page](docs/hero.png)

## Motion

Every state change runs on a spring, so an animation that is interrupted turns round from where
it is, at the speed it has. Stills do not show it; load the demo to see:

- pages cross-fading as you move through the sidebar, the tab bar's pill gliding and stretching;
- switch knobs stretching, sliders growing a drop and a value bubble while they are dragged;
- combos rolling down, submenus opening beside their row, a dialog shaking when you click past it;
- table rows travelling to their places when you sort, plot values gliding;
- every color of the interface blending into a new theme's;
- the Overview page's Motion tab, where you can slow the clock down, pause it and step a frame.

## What is in it

- **A hub window**: title bar, sidebar with sections and tabs, pages that scroll, a footer with
  a breadcrumb. It registers in the PCX menu's taskbar and follows the menu's visibility; it can
  be dragged, resized, minimized to a pill and maximized.
- **Controls**: buttons (primary, secondary, outline, ghost, danger, small, icon), switches,
  check boxes, radio buttons, selectables, sliders (horizontal, vertical, integer), drag fields,
  progress bars, text fields (single line, password, multi-line), number fields with steppers,
  combos, segmented controls, key pickers.
- **Structure**: group captions, rows (a title and a description with a control at the right),
  pill tab bars, collapsing headers, trees, disabled regions.
- **Data**: color fields with a picker (hue bar, alpha bar, hex), swatches, list boxes, tables
  that sort and resize, line plots and bar plots.
- **Overlays**: context menus with icons, shortcuts and submenus, modal dialogs, tooltips,
  notifications and a watermark.
- **Eight themes** (Graphite, Porcelain, Matrix, Neon, Amber, Glacier, Crimson, Aurora) and
  111 [Lucide](https://lucide.dev) icons, built in.
- **A shader painter** for exact rounded corners, gradients and soft shadows, with a plain
  fallback where a custom shader is not available.

| | |
|---|---|
| ![Buttons](docs/buttons.png) | ![Sliders](docs/sliders.png) |
| ![Menus](docs/menus.png) | ![Plots](docs/plots.png) |

![The themes page](docs/themes.png)

## Using it

Put this folder, named `eui`, in your Perception scripts folder. To see the demo, load
`eui/eui_demo.em` and open the PCX menu: `eui` appears in its taskbar.

If the script list does not show files in subfolders, save this one line as `eui.em` in the
scripts folder itself, next to the `eui` folder, and load that:

```cpp
#include "eui/eui_demo.em"
```

In your own script, include the kit (includes are resolved from the scripts folder):

```cpp
#include "eui/eui.em"

bool vsync = true;
float64 scale = 1.0;

void draw(int64 widget) {
    eui::begin_frame();
    if (eui::begin_host_hub("My tool")) {
        if (eui::hub_tab("General", "settings", "What this page is for")) {
            eui::group("Display");
            eui::row("Vertical sync", "Frames wait for the display's refresh.");
            eui::toggle("##vsync", vsync);
            eui::row("Scale", "");
            eui::slider_float("##scale", scale, 0.5, 2.0, 2);
            if (eui::button("Apply")) { /* ... */ }
        }
    }
    eui::end_hub();
    eui::end_frame();
}

int64 main() {
    eui::theme_cipher(0);  // 0..7, see THEME_NAMES
    return eui::host_create("My tool", 920, 640, reinterpret_cast<int64>(draw)) ? 1 : 0;
}

int64 unload() {
    eui::host_destroy();
    return 0;
}
```

A few things to know:

- **Ids come from labels**, scoped to the window and the page. `"Label##suffix"` gives two
  widgets the same text but different ids, `"##name"` has no visible label, and
  `"Label###name"` keeps the id while the visible text changes.
- **Rows**: `eui::row(title, description)` followed by one control puts the control at the
  right of the row. A control with a visible label and no row before it makes its own row.
- **Without the PCX menu**: call `begin_window()` / `end_window()` between `begin_frame()` and
  `end_frame()` in a routine of your own, and `eui::shutdown()` from `unload()`.

`eui.em` starts with a longer overview, and every section in it opens with a comment showing
how its widgets are called. `eui_demo.em` uses all of them.

## Limits

- Text input is ASCII only (keys are polled as virtual keys), and the multi-line field types at
  its end only.
- One font weight: no semibold titles, no monospaced numbers.
- No glass materials; surfaces are translucent fills with a shadow.
- Overlapping windows do not occlude each other's input.
- The watermark's clock is the host's, which runs on UTC: set `eui::utc_offset_hours`.

## License

MIT, see [LICENSE](LICENSE). Esia Cipher (MIT) and Lucide (ISC) are credited in
[THIRD_PARTY.md](THIRD_PARTY.md).
