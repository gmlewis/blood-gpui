# gmlewis/blood-gpui (experimental)

![blood gpui mascot](assets/blood-gpui-mascot.png)

Pure Blood bindings for [Zed's `gpui`](https://crates.io/crates/gpui):
native desktop windows, GPU-rendered by GPUI, compiled with Blood. No
JavaScript, Bun, npm, `node_modules`, or browser runtime.

This is a complete port of the MoonBit `gmlewis/gpui` package. The Blood side
owns application state and describes an element tree each frame. A Rust static
library turns that tree into real GPUI elements and sends input events back to
Blood.

## Features

- Flexbox and grid layout, spacing, colors, gradients, per-side borders,
  corner radii, shadows, opacity and scrolling.
- Text, paragraphs, single-line inputs and a multi-line editor with IME,
  mouse caret, selection, clipboard and undo/redo.
- Local images with loading/fallback states, tintable SVG, and a canvas API
  for rects, circles, lines, text and vector paths.
- Virtual lists, drag and drop, focus/tab order, hover/active/focus
  refinements, opacity animation and easing.
- Multiple windows (normal, popup, floating, dialog), menus, key bindings,
  key contexts, native prompts and file/folder/save dialogs.
- Repeating and one-shot timers, animation clocks, clipboard access and
  display enumeration.
- A pure-Blood 2D `CanvasPath` software rasterizer (`rasterize_paths`).
- A typed API throughout: window kinds, easings, cursors, shadows, filters
  and other closed sets are Blood enums, so typos are compile errors instead
  of silent no-ops. Raw JSON escape hatches remain available via `Style.set`.

## Requirements

- Blood 0.0.26 (`blood --version`) and Clang 16+.
- Rust 1.100 or newer (`native/gpui_shim/rust-toolchain.toml` pins 1.100).
  GPUI is pinned to `gpui` 0.3.0 in `native/gpui_shim/Cargo.toml`.
- The ABI contract between Blood and the shim is documented in
  [`ABI.md`](ABI.md). `abi_version()` and `gpui_version()` expose the live
  values.

### Platform support

| Platform | Status | Notes |
| --- | --- | --- |
| macOS (Apple Silicon) | ✅ supported | Primary local target. Builds and runs the demo and hello examples. |
| Linux (Wayland or X11) | ✅ supported (CI) | Both backends are built in. gpui picks Wayland when `WAYLAND_DISPLAY` is set, then X11 when `DISPLAY` is set, and otherwise runs headless. |
| Windows | ❌ untested | The Rust shim keeps Windows support, but CI covers Linux only. |

## Build and run

```sh
./build.sh                 # builds the Rust shim, then the hello and demo examples
./test.sh                  # runs all workspace tests (needs the shim built first)
./run.sh                   # build + open the demo .app on macOS, or run _build/demo on Linux
blood run gpui.hello.main  # run the hello counter directly
```

`build.sh` runs `cargo build --release` in `native/gpui_shim` and then
`blood build` for `gpui.hello.main` and `gpui.demo.main`, writing `_build/hello`
and `_build/demo`.

```sh
blood check                # type-check the whole workspace including examples
blood test                 # fast unit tests + native integration tests
blood test --skip-tag slow # pure unit tests only (still links the shim)
blood test --tag slow      # native integration tests linked against GPUI
```

Local test runs finish in under 5 seconds once the shim is built.

### Linux

Ubuntu/Debian build dependencies:

```sh
sudo apt-get install -y build-essential pkg-config binutils clang \
  libxkbcommon-dev libxkbcommon-x11-dev libxcb1-dev \
  libwayland-dev libvulkan-dev \
  libfontconfig-dev libfreetype-dev
```

At runtime a Wayland or X11 session is used when available, together with
`libxkbcommon`, `libxkbcommon-x11`, `libxcb`, `libfontconfig`, `libfreetype`
and a Vulkan driver (`mesa-vulkan-drivers` for software rendering, or your
GPU vendor's driver). Wayland sessions also load `libwayland-client` and
`libwayland-egl` dynamically. File and folder dialogs use
`xdg-desktop-portal`, which desktop environments provide by default; without
it a dialog request resolves as cancelled.

Then `./build.sh` and run `_build/demo` (or `./run.sh`) from a Wayland or X11
session. With no `WAYLAND_DISPLAY` and no `DISPLAY`, the app starts headless:
layout and events work, but nothing is drawn. `GPUI_HEADLESS=1` forces
headless mode even when a display is set.

The Linux CI workflow (`.github/workflows/check.yml`) builds the Rust shim,
runs `blood check`, the fast unit tests, the longer native integration tests
(`--tag slow`) and builds the examples on every push and pull request. A daily
schedule (`daily-tests.yml`) runs the same workflow. There are no macOS,
Windows or matrix jobs.

### Using the package in your own project

Add the repository as a dependency in `package.blood`:

```blood
Package {
    name: "my.app"
    version: "0.1.0"
    entry: "my.app.main"
    deps: [
        Dep {
            name: "gpui"
            source: .Path { path: "../blood-gpui" }
            allow_ffi: true
        }
    ]
}
```

Put the app package in a `workspace.blood` alongside `gpui` (Blood requires
workspace members to resolve path dependencies). The Blood package links the
prebuilt Rust shim (`native/gpui_shim/target/release/libgpui_shim.a`) and the
platform libraries declared in `package.blood`. Blood does not run Cargo
itself, so build the shim once with `cargo build --release` in
`native/gpui_shim` (or run `./build.sh`) and rebuild it whenever the Rust
sources change.

## Quick start

```blood
namespace my.app

@derive(Copy, Eq)
enum Msg {
    Inc
}

struct Counter {
    count: i64 = 0
}

fn view(app: Counter, ui: gpui.Ui<Counter, Msg>) -> gpui.Node<Counter, Msg> {
    ui.div()
        .flex_col()
        .w_full()
        .h_full()
        .bg("#0b0b0d")
        .items_center()
        .justify_center()
        .gap(16)
        .child(ui.text_view("Count: ${app.count}").text_size(32).text_color("#ededed"))
        .child(
            ui.div()
                .px(16)
                .py(9)
                .bg("#7c9cff")
                .rounded(9)
                .cursor_pointer()
                .hover_bg("#a6e3fa")
                .active_bg("#89b4fa")
                .on_click(Msg.Inc)
                .child(ui.text("+1").text_color("#0b0b0d").font_weight(700)),
        )
}

fn update(mut app: Counter, event: gpui.Event, msg: Option<Msg>) {
    let _ = event
    match msg {
        .Some(Msg.Inc) => app.count += 1i64,
        _ => ()
    }
}

pub fn main() -> u8 {
    provide { gpui.Shim } {
        gpui.run(
            Counter { count: 0 },
            view,
            update,
            title: "My app",
            width: 800,
            height: 600,
        )
    }
    0u8
}
```

### How state and events work

Blood closures are second-class: a capturing closure can be passed to a call,
but cannot be stored inside a `Node` or across frames. The binding is shaped
around that rule the way Blood's own `ui` package is: state lives in a value
`S`, the view is a function `|S, Ui<S, Msg>| -> Node<S, Msg>`, and node
handlers emit plain data messages `Msg`.

- `gpui.Ui<S, Msg>` fixes the state and message types for every tree
  constructor, so `ui.div()`, `ui.text_view(...)`, `ui.image(...)` and
  friends need no type arguments. The free functions (`div()`, `text_view()`,
  ...) remain available when you pass explicit `<S, Msg>` arguments.
- `update(mut state, event, msg)` runs for every input event. When a node
  handler matched, `msg` is `.Some(message)`; for window-level events and
  unmatched events it is `.None`. Every event's full fields remain available
  on `event` (so an `input` change handler can read `event.value`, a
  keyboard handler can read `event.key`, and so on).
- `view` receives a read borrow of the state and returns the tree. It is
  rebuilt each frame; the shim repaints after every event.
- `run_with_options` and `run` are generic over the state `S` (must be
  `std.Storable`, which plain structs/enums with owned fields satisfy) and
  the message `Msg` (must be `std.Clone + std.Storable`).
- All window, menu, timer, clipboard, focus and scroll functions carry
  `needs { gpui.Shim }`; `main` provides the shim with
  `provide { gpui.Shim } { ... }`. Pure code (styles, nodes, JSON, events,
  rasterization) needs nothing.

## Architecture

```
Blood view ──JSON per frame──▶ Rust gpui_shim ──▶ GPUI window
      ▲                                  │
      └──────────── event JSON ──────────┘
```

1. `gpui.run_with_options(state, view, update, options)` stores `state` in a
   thread-local hot box and calls the Rust `gpui_run_with_options` C ABI with
   a single Blood callback closure.
2. GPUI asks the root `Render` implementation for a frame.
3. Rust calls the Blood callback (kind 0), which runs `view`, registers the
   handlers and returns the JSON element tree in a caller-provided buffer.
4. Rust parses the tree and builds GPUI elements, applying styles and
   attaching listeners.
5. Input is serialized to JSON and passed back through the callback (kind 1).
   Blood parses the event, dispatches the matching node message and runs
   `update`; GPUI then renders again.
6. Virtual-list rows are requested through the same callback (kind 2) by list
   key and range.

The Rust half lives in [`native/gpui_shim`](native/gpui_shim).

## API

### Tree constructors

Through a `Ui<S, Msg>` (`ui`):

```blood
ui.div(), ui.row(children), ui.column(children), ui.text(value),
ui.text_view(value), ui.paragraph(value), ui.input(value, placeholder),
ui.input_with(value, placeholder, .{ on_change: .Some(msg) }),
ui.editor(value, placeholder), ui.editor_with(...),
ui.text_runs(spans), gpui.span(text, ...),
ui.image(src, width: 100, height: 80),
ui.image_with(src, loading, fallback),
ui.svg(src, color: "#ededed", width: 24, height: 24),
ui.canvas(ops, w, h), ui.canvas_paths(paths, w, h),
ui.list(key, count, rows_fn), ui.spacer(), ui.el(tag),
ui.anchored(child, x, y, priority: 5), ui.deferred(child, priority: 2)
```

`rows_fn` for `list` has type `fn(S, i64) -> Node<S, Msg>` (the state is
passed in; it cannot capture locals). Canvas ops: `canvas_rect`,
`canvas_circle`, `canvas_line`, `canvas_text`; coordinates are fractions of
the canvas box. Vector paths use `canvas_path(commands, fill: ..., stroke: ...,
width: ..., dash: ...)` with `path_move`, `path_line`, `path_quad`,
`path_cubic`, `path_arc`, `path_close`.

The same constructors are available as free functions: `gpui.div<S, Msg>()`,
`gpui.text_view<S, Msg>(value)`, and so on.

### Node builders

- identity: `named(id)` for stable ids used by `focus`/`scroll_to`,
  `capture_bounds()` for measured bounds, `key_context(name)` for scoped keys
- children: `child`, `children`
- events (each takes a `Msg` value; `.on(event_name, msg)` for custom event
  names): `on_click`, `on_mouse_down`, `on_mouse_up`, `on_mouse_down_out`,
  `on_mouse_up_out`, `on_mouse_exit`, `on_aux_click`, `on_mouse_move`,
  `on_mouse_window(kinds)`, `on_hover`, `on_scroll`, `on_key_down`,
  `on_key_up`, `on_drop`, `on_focus`, `on_blur`,
  `drag_with(payload, ghost_color:, ghost_label:)`
- layout: `flex_row`, `flex_col`, `flex_wrap`, `grid`, `items_center`,
  `items_start`, `items_end`, `items_stretch`, `align_self`,
  `justify_center`, `justify_start`, `justify_end`, `justify_between`, `gap`,
  `row_gap`, `column_gap`, `grow`, `shrink`, `basis`, `aspect_ratio`
- box: `p`, `px`, `py`, `pt`, `pr`, `pb`, `pl`, `m`, `mx`, `my`, `mt`, `mb`,
  `w`, `h`, `w_full`, `h_full`, `w_percent`, `h_percent`, `min_w`, `min_h`,
  `max_w`, `max_h`, `bg`, `bg_gradient(..., color_space: .Oklab)`,
  `color`/`text_color`, `border`, `border_color`, `border_dashed`,
  `border_top/right/bottom/left`, `rounded`, `rounded_corners(tl, tr, br, bl)`,
  `pattern_slash(color, width: 1.0, interval: 6.0)`, `shadow`, `opacity`
- grid depth: `grid_rows`, `col_span`, `row_span`, `col_start`, `row_start`
- refinements: `hover_style(key, json)`, `active_style(key, json)`,
  `focus_style(key, json)`, `focus_visible_style(key, json)`
- position: `absolute`, `relative`, `top`, `right`, `bottom`, `left`
- overflow: `overflow_y_scroll`, `overflow_x_scroll`, `overflow_hidden`,
  `overflow_clip`
- text: `text_size`, `font_weight`, `font_family`, `italic`, `underline`,
  `strikethrough`, `underline_style(color:, thickness:, wavy:)`,
  `strikethrough_style(color:, thickness:)`, `line_clamp`,
  `disable_ligatures`, `line_height`, `text_center`, `text_right`,
  `text_left`, `text_align`, `ellipsis`, `white_space`, `text_background`,
  `text_overflow_truncate`
- focus: `focusable(tab_index:, tab_stop:)`, `focus_ring(color, width:)`
- motion: `animate_opacity(from, to, duration_ms:, easing:)`,
  `pulse_opacity(from, to, duration_ms:, easing:)`
- interaction: `cursor(kind)`, `cursor_pointer`, `hover_bg`, `hover_color`,
  `active_bg`
- images: `object_fit(fit)`, `grayscale(bool)`

### Windows

```blood
gpui.run(state, view, update, title: "App", width: 800, height: 600)

gpui.run_with_options(state, view, update,
  gpui.RunOptions.new()
    .title("App").size(1200, 800).min_size(800, 600)
    .titlebar(.Normal).app_id("example.app")
    .resizable(true).movable(true).minimizable(true)
    .background(.Opaque)
    .decorations(.Server))

gpui.open_window(gpui.RunOptions.new()
  .title("Inspector").size(380, 660)
  .kind(.Floating).tag("inspector"))       // kind: Normal|Popup|Floating|Dialog
gpui.window_id()                           // current window, 0 outside
gpui.window_tag()                          // app tag from RunOptions.tag
gpui.window_info()                         // id, tag, bounds, scale, active, ...
gpui.window_bounds()                       // (x, y, w, h)
gpui.scale_factor(), gpui.is_active(), gpui.is_fullscreen(),
gpui.is_minimized(), gpui.is_maximized(), gpui.window_title()
gpui.resize_window(w, h), gpui.set_bounds(x, y, w, h)
gpui.set_fullscreen(bool), gpui.set_minimized(bool), gpui.set_maximized(bool)
gpui.close_window(), gpui.close_window_id(id)
gpui.activate_window()                     // bring to front and focus
gpui.zoom_window()                         // toggle maximized (macOS green-button zoom)
gpui.set_close_veto(true)                  // refuse OS close requests
gpui.set_window_edited(true)               // macOS "unsaved document" dot
gpui.set_title("New title"), gpui.minimize(), gpui.toggle_fullscreen(),
gpui.quit(), gpui.after(100u64, 1i64)
gpui.capture_window_png("shot.png")        // PNG + CaptureInfo (macOS, Linux X11)
```

`capture_window_png` returns `Result<CaptureInfo, str>` with the PNG pixel
size, backing scale and the logical offset of the GPUI viewport inside the
image. It works on macOS (`screencapture`) and on Linux X11 (`GetImage`).
Wayland compositors do not let a client read its own window, so Wayland and
headless windows return an error.

`RunOptions` also supports `display_id(id)`, `traffic_light_position(x, y)`,
`tabbing_identifier(id)`, `app_owns_titlebar_drag(true)`, `use_display_p3(true)`,
and frame-interval throttles (`inactive_frame_interval(ms)` with `0` disabling
the limit, plus `low_power_frame_interval` and `thermal_frame_interval`).

For fully custom titlebars, `app_owns_titlebar_drag(true)` (macOS) stops the
system from dragging/interacting with your titlebar area, and mouse handlers
on your titlebar can call `start_window_move()` / `start_window_resize(edge)`
to initiate platform drags themselves (implemented on macOS, Linux Wayland
and Linux X11).

`set_close_veto(true)` makes OS close requests (the window close button or
your window manager's close shortcut) dispatch a `closeRequest` event instead
of closing the window — use it to protect unsaved work. `close_window()` / `close_window_id()` always close immediately. `set_bounds`
sets the size; gpui 0.3 has no public position setter after a window exists,
so `x`/`y` are accepted but not applied.

### Shortcuts, dialogs, timers, clipboard

```blood
gpui.bind_keys("cmd-s=save; cmd-o=open")   // fires a keyAction event
gpui.bind_keys_scoped("AlphaKeys", "cmd-shift-k=alpha")
gpui.menu_action_with_key("Save", 11, "cmd-s")

gpui.open_paths(request_id: 1i64, prompt: "Choose a file")
gpui.open_paths(request_id: 2i64, files: false, directories: true)
gpui.open_paths(request_id: 3i64, multiple: true)
gpui.new_path(request_id: 10i64, suggested_name: "notes.txt")

gpui.tick(7i64, 250i64)        // repeating timer, timerKind "tick"
gpui.tick_stop(7i64)
gpui.delay(8i64, 800i64)       // one-shot timer, timerKind "delay"
gpui.delay_cancel(8i64)
gpui.animation(9i64, 2000i64, .EaseInOut)
gpui.animation_pause(9i64); gpui.animation_resume(9i64); gpui.animation_stop(9i64)
gpui.animation_phase(9i64)     // eased 0..1
gpui.animation_state(9i64)     // AnimationState { phase, raw, state, running }
gpui.easing_at(.EaseOut, 0.5)

gpui.write_clipboard("text")
gpui.read_clipboard()          // last value read by the shim
gpui.request_clipboard()       // dispatches a clipboard event {text}
gpui.displays()                // [{id, x, y, width, height}]
gpui.primary_display()        // Option<Display>
```

### Focus, scrolling, menus and prompts

```blood
gpui.focus("card-a")           // node must be .named("card-a").focusable()
gpui.focus_next()
gpui.focus_previous()
gpui.blur()
gpui.focused_id()              // "" when nothing focusable is focused

gpui.scroll_to("activity-scroller", 0.0, 0.0)
gpui.scroll_offset("activity-scroller")         // (x, y) scrolled so far
gpui.scroll_extent("activity-scroller")         // content/view/max/offset
gpui.node_bounds("tip-right")                   // last measured node bounds
gpui.scroll_to_index("demo-rows", 9999i64)
gpui.list_offset("demo-rows")                   // (top row, y)

gpui.set_menus([
  gpui.menu("Demo", [
    gpui.menu_action("About", 0, checked: true),
    gpui.menu_action("Export", 1, disabled: true),
    gpui.menu_separator(),
    gpui.menu_action("Quit", 2),
    gpui.menu_services(),
  ]),
  gpui.menu("View", [gpui.menu_submenu(gpui.menu("Theme", [...]))]),
])

gpui.prompt(.Warning, "Quit?", "State is lost.", ["Quit", "Stay"], 1i64)
```

Menu items arrive as `menu` events with `menuId`. Prompt answers arrive as
`prompt` events with `promptId` and `answer` (the button index, or `-1` when
dismissed). The first menu on macOS becomes the application menu. Menu
actions use 32 slots (ids 0–31; higher ids clamp to 31), and named key
bindings use 64 slots (`bind_keys`/`bind_keys_scoped` ignore bindings beyond
64).

The native menu bar is macOS-only in gpui 0.3: on Linux `set_menus` still
installs each item's keyboard accelerator (firing `menu` events), but no
system menu bar is drawn. `gpui.prompt` falls back to gpui's in-window dialog
on Linux when the platform has no native prompt.

### Keyboard input

The root owns a GPUI `FocusHandle`, so app-level keys arrive as
`keyDown`/`keyUp` on the root. Tab and Shift-Tab move focus between tab stops.
`bind_keys` installs GPUI key bindings that dispatch `keyAction` events; menu
items with `keys` install and fire their accelerator (macOS also displays it in
the menu).

Shortcut strings are portable: `cmd` means ⌘ on macOS and Ctrl on Linux, in
`bind_keys`, `bind_keys_scoped` and `menu_action_with_key`. `Event.command()`
is true for either; the raw fields are `event.cmd` (Command on macOS, Super on
Linux) and `event.ctrl` (Ctrl).

**Cmd/Ctrl+Q quits the app out of the box.** The shim binds `cmd-q` (⌘Q on
macOS, Ctrl+Q on Linux) to a built-in quit action at startup. Apps that want
to intercept it can bind their own `cmd-q` (later registrations take
precedence); to keep the app from quitting, bind `cmd-q` to your own action
and do not call `quit()` from its handler.

`input` is a single-line field. `editor` is a multi-line field. Both use
GPUI's `EntityInputHandler`/`ElementInputHandler` path and support IME
composition, click-to-place caret, drag selection (including outside the
field), Shift+arrow selection, Home/End, Cmd/Ctrl+Home/End, Up/Down,
PgUp/PgDn, Cmd/Ctrl+A, Cmd/Ctrl+C/X/V, Cmd/Ctrl+Z (Shift for redo) and
Cmd/Ctrl+Y. `input` submits on Enter; `editor` inserts a newline on Enter and
submits on Cmd/Ctrl+Enter.

A focusable node with `.key_context("Name")` matches
`bind_keys_scoped("Name", spec)` only while it has focus, so one stroke can
resolve to different actions in different parts of the UI.

## Style reference

Base styles and `hoverStyle`/`activeStyle`/`focusStyle`/`focusVisibleStyle`
refinements accept exactly the same keys. `Style.unknown_keys()` reports any
key the shim does not understand.

**Layout and size:** `display` (`flex|grid|block|none`), `visibility`
(`visible|hidden`), `flexDirection`, `flexWrap`, `justifyContent`,
`alignItems`, `alignSelf`, `alignContent`, `gridCols`, `gridRows`, `colSpan`,
`rowSpan`, `colStart`, `rowStart`, `aspectRatio`, `flexGrow`, `flexShrink`,
`flexBasis`, `width`, `height`, `minWidth`, `minHeight`, `maxWidth`,
`maxHeight`.

**Spacing and position:** `gap`, `rowGap`, `columnGap`, `padding`,
`paddingX/Y`, `paddingTop/Right/Bottom/Left`, `margin`, `marginX/Y`,
`marginTop/Right/Bottom/Left`, `position`, `top/right/bottom/left`.

**Paint:** `backgroundColor`, `backgroundGradient` (`angle`, `stops`,
`colorSpace` `srgb|oklab`), `patternSlash`, `color`, `textBackground`,
`borderColor`, `borderWidth`, `borderTopWidth/RightWidth/BottomWidth/LeftWidth`,
`borderStyle`, `borderRadius`, `borderTopLeftRadius/TopRightRadius/BottomRightRadius/BottomLeftRadius`,
`shadow` (`sm|md|lg|xl`), `opacity`, `overflow`, `overflowX`, `overflowY`,
`scrollbarWidth`, `allowConcurrentScroll`, `restrictScrollToAxis`, `cursor`.

**Text:** `fontSize`, `fontWeight`, `fontFamily`, `italic`, `underline`,
`strikethrough`, `lineHeight`, `lineClamp`, `disableLigatures`, `textAlign`,
`textEllipsis`, `textOverflow`, `whiteSpace`, `underlineColor`,
`underlineThickness`, `underlineWavy`, `strikethroughColor`,
`strikethroughThickness`.

**Images:** `objectFit`, `grayscale`.

**Interaction and motion:** `hoverBackground`, `hoverColor`,
`activeBackground`, `hoverStyle`, `activeStyle`, `focusStyle`,
`focusVisibleStyle`, `focusable`, `tabIndex`, `tabStop`, `focusRingColor`,
`focusRingWidth`, `keyContext`, `animation`.

Named colors (`transparent`, `white`, `black`, `red`, `green`, `blue`,
`gray`/`grey`, `yellow`, `orange`, `purple`, `pink`, `teal`, `cyan`) and hex
(`#rgb`, `#rgba`, `#rrggbb`, `#rrggbbaa`) are accepted. A font size sets a
`1.3×` line height unless `lineHeight` is given.

`Style` itself is a mutable builder: `let s = gpui.Style.new(); s.padding(4);
s.bg("#111"); s.to_json()`. Node methods provide the fluent surface.

## Typed enums

```blood
gpui.WindowKind::{Normal, Popup, Floating, Dialog}
gpui.Titlebar::{Normal, Transparent, Hidden}
gpui.WindowBackground::{Opaque, Transparent, Blurred, Mica, MicaAlt}
gpui.WindowDecorations::{Server, Client}
gpui.PromptLevel::{Info, Warning, Critical}
gpui.Easing::{Linear, EaseIn, EaseOut, EaseInOut}
gpui.Cursor::*        // all 21 gpui cursors
gpui.Shadow::{Sm, Md, Lg, Xl}
gpui.WhiteSpace::{Normal, Nowrap}
gpui.TextAlign::{Left, Center, Right}
gpui.AlignItems::{Start, End, FlexStart, FlexEnd, Center, Baseline, Stretch}
gpui.AlignContent::{Start, End, FlexStart, FlexEnd, Center, Stretch,
                    SpaceBetween, SpaceAround, SpaceEvenly}
gpui.ObjectFit::{Fill, Contain, Cover, ScaleDown, None_}
gpui.MouseWindowKind::{MouseDown, MouseMove, MouseUp}
gpui.Anchor::{TopLeft, TopRight, BottomLeft, BottomRight}
gpui.ColorSpace::{Srgb, Oklab}
gpui.ResizeEdge::{Top, TopRight, Right, BottomRight, Bottom, BottomLeft, Left, TopLeft}
```

`animation_state()` returns a typed `AnimationState` (`phase`, `raw`,
`state: AnimationStateKind`, `running`).

## Events

Event payload fields: `type_`, `window_id`, `id`, `key`, `key_char`, `value`,
`button` (0 left, 1 middle, 2 right), `x`, `y`, `delta_x`, `delta_y`,
`hovered`, `is_held`, `click_count`, `timer_id`, `timer_kind`
(`tick|delay|animation|after`), `menu_id`, `prompt_id`, `answer`, `width`,
`height`, `focused_id`, `payload`, `request_id`, `paths`, `path`,
`cancelled`, `action_name`, `cursor`, `anchor`, `selected`, `lines`,
`mouse_event` (the `mouseWindow` sub-event), `box_w`, `box_h`, and
`clipboard`; modifiers are
`shift`, `ctrl`, `alt`, `cmd` (`cmd` is Command on macOS and Super on Linux;
use `command()` for "Command on macOS, Ctrl elsewhere").

Event accessors include `kind()`, `target()`, `window_id()`, `action_name()`,
`request_id()`, `paths()`, `path()`, `cancelled()`, `command()`,
`click_count()`, `is_held()`, `payload_json()`, `payload_text()`.

Node event names: `click`, `mouseDown`, `mouseUp`, `mouseMove`,
`mouseDownOut`, `mouseUpOut`, `mouseExit`, `auxClick`, `mouseWindow`, `hover`,
`scroll`, `keyDown`, `keyUp`, `drop`, `focus`, `blur`. Window events use an
empty id: `resize`, `moved`, `focus`, `blur`, `close`, `closeRequest`,
`timer`, `menu`, `prompt`, `keyAction`, `paths`, `newPath`, `clipboard`.

`Event.from_json(source)` parses the shim payload. `gpui.Json` is a dynamic
JSON value with `Json.parse`, `Json.stringify`, `Json.field`, `Json.as_str`,
`Json.as_f64`, `Json.as_i64`, `Json.as_bool`, `Json.is_null`, and constructors
`Json.null()`, `Json.boolean(b)`, `Json.number(f)`, `Json.string(s)`,
`Json.array(items)`, `Json.object(entries)`.

## JSON node protocol

```json
{"kind":"element","id":"0.1.2","tag":"div",
 "style":{...},"data":null,"drag":null,
 "events":["click","mouseDown"],
 "children":[...]}
{"kind":"text","value":"Hello","id":"0.1.2.0","style":{...}}
{"kind":"input","id":"0.1","value":"...","placeholder":"...",
 "style":{...},"events":["change","submit"]}
{"kind":"editor","id":"notes","value":"multi\nline","placeholder":"...",
 "style":{...},"events":["change","submit"]}
{"kind":"element","tag":"img","data":"assets/foo.png", ...}
{"kind":"element","tag":"img_request","data":"assets/foo.png", ...,
 "children":[loading, fallback]}
{"kind":"element","tag":"runs","data":[{"text":"fn ","bold":true,"color":"#..."}, ...], ...}
{"kind":"element","tag":"svg","data":"assets/logo.svg", ...}
{"kind":"element","tag":"canvas","data":[{"type":"rect"|"circle"|"line"|"text"|"path", ...}], ...}
{"kind":"element","tag":"list","data":{"key":"rows","count":10000}, ...}
{"kind":"element","tag":"anchored","data":{"x":640,"y":220,"corner":"topLeft","priority":5}, ...}
{"kind":"element","tag":"deferred","data":{"priority":2}, ...}
```

Input and editor nodes are cached as `Entity<TextInput>` in each window's Rust
root. Editor `change` payloads are `{"value","cursor","anchor","selected","lines"}`
with byte offsets.

Assets resolve against the working directory, then against the repository
root. Virtual `list` rows are requested from Blood only for the visible range;
rows are serialized with ids of the form `key@index`. `anchored` positions
children in window coordinates and snaps them inside the window; `priority`
also defers painting above later siblings. A node with `mouseWindow` receives
window-level mouse events with coordinates relative to the node and its
measured width/height, so drags keep working outside the element.

## Scope: how gpui concepts map to this package

| gpui concept | Here | Notes |
| --- | --- | --- |
| `Style` / `StyleRefinement` | `Style`, `hover_style`/`active_style`/`focus_style`/`focus_visible_style` | Full property set, one shared code path |
| `Element` / `div` / `Styled` / `InteractiveElement` | `Node<S, Msg>` builders | JSON tree, rebuilt per frame (retained-mode ids give stable state) |
| `Render`, `RenderOnce`, `IntoElement` | the `view` callback in `run` / `run_with_options` | build nodes, return one; no manual element impls |
| `Entity<T>` / `Context<T>` | your own Blood state + `update` | state lives in Blood; GPUI entities stay inside the shim |
| `RenderImage` / `EntityInputHandler` | `editor` | IME, selection, clipboard, undo are handled natively |
| `Menu`, `MenuItem`, `KeyBinding` | `menu_*`, `bind_keys` | slots for 32 menu actions / 64 bindings |
| `Prompt*` (dialog) | `prompt`, `open_paths`, `new_path` | async answers via events |
| `Animation`, `easing` | `animation*`, `Easing` | opacity-only node animation; named clocks for everything else |
| `UniformList` | `list` + `scroll_to_index` / `list_offset` | row builders run in Blood on demand |
| `WindowOptions` | `RunOptions` | frame intervals, `tabbing_identifier`, `use_display_p3` included |

What is deliberately **not** possible across a C ABI and therefore absent:
generic `Entity<T>`/`Context<T>` traits, gpui `Action`-typed callbacks,
`AssetSource` plugin loading (assets resolve as files relative to the working
directory), `AsyncApp`/background spawning (`after`/`tick`/`delay` and `open_window`
cover the common cases), `RenderOnce` custom element implementations, and
platform-specific integration hooks outside `WindowOptions`.

The binding also exposes the pure-Blood rasterizer from the MoonBit port:
`gpui.parse_hex_color`, `gpui.rounded_rect_coverage` and
`gpui.rasterize_paths(paths, width, height, bg:, supersample:, stroke_scale:)`
returning a `RasterImage { width, height, rgba }`.

## C ABI

The full contract — symbol table, memory ownership, threading, wire format
and versioning — lives in [`ABI.md`](ABI.md). Summary of the exports:

```blood
gpui_run_with_options(options : [u8], cb : (i64, i64, i64, i64, [u8], mut [u8]) -> u64) -> i32
gpui_open_window(json : [u8])
gpui_window_id() -> i64
gpui_window_tag(mut out : [u8]) -> u64
gpui_window_state(mut out : [u8]) -> u64
gpui_set_title(title : [u8])
gpui_minimize(), gpui_toggle_fullscreen(), gpui_set_fullscreen(v : i32),
gpui_set_minimized(v : i32), gpui_set_maximized(v : i32),
gpui_resize(w : f64, h : f64), gpui_set_bounds(x, y, w, h)
gpui_close_window(), gpui_close_window_id(id : i64), gpui_quit()
gpui_activate(), gpui_zoom_window(), gpui_set_close_veto(v : i32),
gpui_start_window_move(), gpui_start_window_resize(edge : i32),
gpui_set_window_edited(v : i32)
gpui_abi_version() -> i32
gpui_gpui_version(mut out : [u8]) -> u64
gpui_after(ms : u64, timer_id : i64), gpui_tick(id : i64, ms : f64),
gpui_tick_stop(id), gpui_delay(id, ms), gpui_delay_cancel(id),
gpui_animation(id : i64, ms : f64, easing : [u8]),
gpui_animation_pause/resume/stop(id : i64),
gpui_animation_phase(id : i64) -> f64,
gpui_animation_state(id : i64, mut out : [u8]) -> u64,
gpui_easing_at(easing : [u8], t : f64) -> f64
gpui_set_menus(json : [u8]), gpui_bind_keys(spec : [u8]),
gpui_bind_keys_scoped(spec : [u8], context : [u8])
gpui_prompt(json : [u8]), gpui_prompt_for_paths(json : [u8]),
gpui_prompt_for_new_path(json : [u8])
gpui_focus(id : [u8]), gpui_focus_next(), gpui_focus_previous(), gpui_blur(),
gpui_focused_id(mut out : [u8]) -> u64
gpui_scroll_to(id : [u8], x : f64, y : f64),
gpui_scroll_index(id : [u8], index : i32),
gpui_scroll_offset(id : [u8], mut out : [u8]) -> u64,
gpui_scroll_extent(id : [u8], mut out : [u8]) -> u64,
gpui_node_bounds(id : [u8], mut out : [u8]) -> u64,
gpui_list_offset(id : [u8], mut out : [u8]) -> u64
gpui_editor_undo(id : [u8]), gpui_editor_redo(id : [u8])
gpui_read_clipboard(mut out : [u8]) -> u64, gpui_request_clipboard(),
gpui_write_clipboard(text : [u8]),
gpui_displays(mut out : [u8]) -> u64,
gpui_primary_display(mut out : [u8]) -> u64,
gpui_capture_window_png(path : [u8], mut out : [u8]) -> u64
```

## Shim behavior

- Window commands are queued and applied where a real `&mut Window`/`&mut App`
  exists. Each action carries its target window id.
- One Blood `App` state object backs all windows. Views branch on
  `window_id()` or `window_tag()`; every event repaints all windows so shared
  state stays current.
- Menus are app-global; menu and key actions dispatch to the active window.
- Timers and animation clocks run on the UI thread via `window.spawn`.
- Prompts are not re-entrant. Each window has a FIFO; only the head prompt is
  shown. Path dialogs are asynchronous and answer with `paths`/`newPath`.
- Opening a window is deferred until after the current frame.
- Focus handles are stable per `(window, node id)`; unseen ids are pruned each
  frame. GPUI element ids are namespaced by window.
- Window bounds, scale and active state are recorded at the end of a frame, so
  `window_info()` reports the previous frame until the first notify.
- `mouseWindow` listeners are registered per frame during paint. Coordinates
  are relative to the node and include its measured size; guard them before
  acting on a click.
- Style refinements support exactly the same keys as base styles. gpui still
  has no z-index, transforms, box sizing or radial gradients; use
  `deferred` (or `anchored`'s `priority`) for paint order.
- An arc path's radii are pixels, not canvas fractions.

## Demo

`examples/demo` is a seven-page application that exercises the API:

- **Overview:** counter, stat cards, stopwatch/timer, activity log, modal.
- **Widgets:** input and todos, filters, progress, styling gallery, scrolling
  list, absolute-positioned modal.
- **Canvas:** bars, dots, grid and text; a Bézier area chart with dashed guide
  and arc; grid layout; local PNG loading and missing-image fallback.
- **Timeline:** keyboard readout and stopwatch laps.
- **Settings:** themes, accents, window controls and geometry, multi-window
  inspector/palette, native dialogs and prompt queue, checkbox, slider,
  progress, anchored tooltips and popover, clipboard and displays, font scale.
- **About:** capability summary and wrapped prose.
- **Lab:** 10,000-row virtual list, drag and drop, focus order, gradient and
  tinted SVG, opacity animation, rich text, notes editor with IME/selection/
  undo, style-depth examples, clocks, measured scrollbar, virtualized data
  table, selectable tree, keyboard list navigation, scoped keys and event
  readouts.

Keyboard (`Cmd` on macOS, `Ctrl` on Linux): `Cmd/Ctrl+1`–`7` pages,
`Cmd/Ctrl+T` theme, `Cmd/Ctrl+K` palette, `Cmd/Ctrl+Shift+I` inspector,
`Cmd/Ctrl+Shift+K` active key context, `Tab` focus, `Esc` closes the modal.
The File menu carries Open… (Cmd/Ctrl+O), Save (Cmd/Ctrl+S), Save As…
(Cmd/Ctrl+Shift+S) and Quit (Cmd/Ctrl+Q).

## Limitations

- macOS and Linux (Wayland and X11) are supported; CI runs Linux headless
  (build, fast tests, native integration tests and examples).
- gpui 0.3's Linux backend has no native window prompt or menu bar: `prompt`
  renders gpui's built-in in-window dialog, and `set_menus` only installs
  accelerators. File dialogs require `xdg-desktop-portal`.
- `capture_window_png` is supported on macOS and Linux X11; Wayland and
  headless windows cannot be captured from a client.
- `set_window_edited` (unsaved-document dot), `traffic_light_position`,
  `tabbing_identifier` and `use_display_p3` are macOS-only; `start_window_move`
  and `start_window_resize` work on macOS, Linux Wayland and Linux X11.
- The whole tree is serialized to JSON every frame. This is simple and fine
  for typical desktop UI; very large retained trees would benefit from an
  imperative API.
- One state object backs all windows. Branch on `window_id()`/`window_tag()`;
  there is not a separate state object per window.
- Node event handlers are data messages (`Msg`) dispatched to `update`
  rather than arbitrary closures, because Blood closures cannot be stored in
  node trees. The full `Event` payload is always delivered to `update`.
- `set_bounds` cannot move an existing window; gpui 0.3 has no public position
  setter.
- Accessibility props are unavailable: gpui 0.3 exposes no `aria_*`, `role`
  or accessibility-node API.
- Linear gradients use two stops; per-side border colors are unsupported (only
  per-side widths). Color spaces are sRGB and OKLab.
- gpui 0.3 has no z-index, generic transform/rotate, box sizing or radial
  gradients. `deferred` (with its `priority`) and `anchored`'s `priority`
  control paint order only.
- Styled animation is opacity-only; named animation clocks expose an eased
  phase that the app can apply to any layout value.
- Image and SVG paths resolve against the working directory, then the
  repository root; a packaged app should pass absolute paths. `data:` URLs are
  not decoded.
- Clipboard reads are asynchronous: `request_clipboard()` dispatches a
  `clipboard` event; `read_clipboard()` returns the cached last value.
  Displays report id and bounds only.
- Font features are limited to disabling `calt` ligatures; arbitrary OpenType
  feature tags are not exposed.

## Layout

```
package.blood, workspace.blood   Blood package `gpui` + workspace members
ABI.md                           the C ABI contract (symbols, ownership, versioning)
json.blood                       dynamic Json value, parser and stringifier
types.blood                      typed enums (window kind, easings, cursors, ...)
style.blood                      Style properties (+ unknown-key validation)
node.blood                       Node<S, Msg>, Ui<S, Msg>, builders, canvas ops, JSON serialization
event.blood                      Event parsing and accessors
api.blood                        run/options, windows, menus, dialogs, prompts,
                                 keys, timers, focus, scrolling, clipboard, displays, raster API
shim.blood                       extern service declarations mirroring ABI.md
raster.blood                     pure-Blood 2D CanvasPath software rasterizer
version.blood                    get_version()
*_tests.blood                    headless unit tests (JSON, events, style, nodes, raster, API)
native/gpui_shim/                Rust GPUI → C ABI static library
native_tests/                    longer integration tests linked against GPUI (`@tag("slow")`)
examples/demo/                   seven-page demo
examples/hello/                  minimal counter smoke test
assets/                          mascot SVG + PNG and tintable logo SVG
build.sh, test.sh, run.sh, update.sh   build, test, launch and full-loop scripts
tools/make-app.sh                macOS .app bundler for the examples
.github/workflows/check.yml      Linux-only CI (fast + slow tests, examples)
.github/workflows/daily-tests.yml  daily schedule calling check.yml
```

Apache-2.0.
