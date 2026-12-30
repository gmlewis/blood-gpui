# The gpui ↔ Blood ABI

This document is the contract between the Blood package (`gpui`) and the
native Rust shim (`native/gpui_shim`). Read it before changing either side.

Two layers are involved:

| Layer | What it is | Stability |
| --- | --- | --- |
| **ABI** (this file) | The C symbols exported by the shim and the memory/callback/threading contract around them. | Versioned with `gpui_abi_version()`. Bump on any incompatible change. |
| **Wire format** | The JSON documents exchanged over that C ABI (element tree, style, events, options). | Documented in README; additive changes only within an ABI version. |
| **API** | The Blood functions you actually call (`gpui.div()`, `gpui.RunOptions`, ...). | Semver on the Blood package. Refine freely as long as the ABI and wire format hold. |

Build matrix pinned by this repository:

| Component | Version | Where pinned |
| --- | --- | --- |
| `gpui` crate | 0.3.0 | `native/gpui_shim/Cargo.toml` (exact) |
| Rust toolchain | 1.100+ | `native/gpui_shim/rust-toolchain.toml` |
| Blood toolchain | 0.0.26 | CI / README |
| ABI revision | 1 | `gpui_abi_version()` |

`gpui_gpui_version()` returns the `gpui` release the shim is built against
("0.3.0"). `gpui_abi_version()` returns 1.

## String and buffer convention

MoonBit's heap `Bytes` objects do not exist in Blood. Every string crosses the
boundary as UTF-8 bytes:

- **Blood → shim:** a slice parameter `s: [u8]` in an `extern service` lowers
  to `(const uint8_t *ptr, size_t len)`. The shim borrows the bytes only for
  the duration of the call; it never retains the pointer. Empty slices may
  pass a null pointer with length 0.
- **Shim → Blood:** a `mut out: [u8]` parameter lowers to
  `(uint8_t *ptr, size_t cap)`. The shim writes at most `cap` bytes into the
  buffer and returns the **full required byte length** as `size_t` (64-bit
  `u64` in Blood). If the return is larger than `cap`, grow the buffer and
  call again. The Blood helper `with_out` does one retry with the reported
  length.
- Strings written to the output buffer are UTF-8, not NUL-terminated.

Booleans are passed as `i32` (`0` false, `1` true). `i64`, `i32`, `u64` and
`f64` map directly to the corresponding C types (`int64_t`, `int32_t`,
`uint64_t`, `double`).

## Unified callback

Blood passes one capturing closure to `gpui_run_with_options`:

```blood
extern service Shim {
    fn gpui_run_with_options(
        options: [u8],
        cb: (i64, i64, i64, i64, [u8], mut [u8]) -> u64,
    ) -> i32 = "gpui_run_with_options"
}
```

In C:

```c
typedef uint64_t (*BloodCb)(int64_t kind, int64_t a, int64_t b, int64_t c,
                            const uint8_t *arg, size_t arg_len,
                            uint8_t *out, size_t out_cap);
```

The Blood closure is invoked by the shim only on the UI thread, during the
dynamic extent of `gpui_run_with_options` (GPUI's application loop).

| kind | Purpose | `a`, `b`, `c` | `arg` | `out` |
| --- | --- | --- | --- | --- |
| `0` | Build a frame | unused | empty | JSON element tree (root object) |
| `1` | Deliver an event | unused | event JSON | ignored (return 0) |
| `2` | Uniform-list rows | `a` = window id, `b` = start index, `c` = end index (exclusive) | list key bytes | JSON array of row node objects |

For kind 0 and kind 2 the return value is the required byte length (the shim
retries with a larger buffer if it exceeds `out_cap`). View and row requests
are pure serializations from Blood's state; retrying is harmless.

The closure captures the hot-box handle of the app state (`std.hot`), the
`view` and `update` closures, and a per-window handler map. It calls back into
the shim (window commands, focus, timers, etc.) re-entrantly while running;
those calls enqueue actions in the shim's `QUEUE` and are applied after the
callback returns or at the next frame.

## Memory ownership

- The shim never allocates memory for Blood. All returned strings are written
  into caller-provided buffers.
- Blood's state lives in a `std.hot` box owned by `run_with_options` for the
  duration of the app. The box is dropped when `gpui_run_with_options`
  returns.
- Input JSON buffers passed to `gpui_run_with_options` / `gpui_open_window` /
  `gpui_set_menus` / etc. are borrowed for the call only; the shim parses or
  copies them before returning.

## Threading

Every symbol is only legal to call on the UI thread (synchronously inside a
Blood callback invoked by the shim, or from `main` before/inside
`gpui_run_with_options`). The shim stores its callback and all window state in
Rust thread-locals. Timers and animation clocks run on the UI thread via
`window.spawn`.

## Re-entrancy

Calling any `gpui_*` symbol from inside the Blood callback is supported.
Window-affecting commands are queued (`QUEUE`) and drained after the current
callback returns, so ordering is deterministic: activity happens in the order
of the calls, one frame later at the latest. The shim's `Root::render` may
call the callback (kind 0), which in turn may call `gpui_window_id()`,
`gpui_window_info()` and other getters directly.

## ABI version 1 — exported symbols

| Symbol | C signature | Purpose |
| --- | --- | --- |
| `gpui_run_with_options` | `(const uint8_t*, size_t, BloodCb) -> int32_t` | Enter the GPUI app. `options` is the JSON window options object. Returns 0. |
| `gpui_notify` | `() -> void` | No-op (kept for ABI compatibility). |
| `gpui_open_window` | `(const uint8_t*, size_t)` | Queue opening an additional window with the same view callback. |
| `gpui_window_id` | `() -> int64_t` | Id of the window whose frame is active (0 outside). |
| `gpui_window_tag` | `(uint8_t*, size_t) -> size_t` | App tag of the current window (empty if unset). |
| `gpui_window_state` | `(uint8_t*, size_t) -> size_t` | JSON `{id, tag, x, y, width, height, scale, active, fullscreen, minimized, maximized, title}`. |
| `gpui_abi_version` | `() -> int32_t` | ABI revision (currently `1`). |
| `gpui_gpui_version` | `(uint8_t*, size_t) -> size_t` | Rust crate version of gpui (e.g. `"0.3.0"`). |
| `gpui_set_title` | `(const uint8_t*, size_t)` | Set the current window's title. |
| `gpui_minimize` | `()` | Minimize the current window. |
| `gpui_toggle_fullscreen` | `()` | Toggle fullscreen. |
| `gpui_set_fullscreen` | `(int32_t)` | Set fullscreen on/off. |
| `gpui_set_minimized` | `(int32_t)` | Minimize / reactivate. |
| `gpui_set_maximized` | `(int32_t)` | Zoom (toggle) the window. |
| `gpui_activate` | `()` | Bring the window to front and focus it. |
| `gpui_zoom_window` | `()` | Perform the platform zoom action. |
| `gpui_set_close_veto` | `(int32_t)` | Refuse OS close requests for this window and dispatch `closeRequest` instead. |
| `gpui_start_window_move` | `()` | Begin a platform window-move drag. |
| `gpui_start_window_resize` | `(int32_t)` | Begin a resize drag from edge 0..7 (Top, TopRight, Right, BottomRight, Bottom, BottomLeft, Left, TopLeft). |
| `gpui_set_window_edited` | `(int32_t)` | Set/clear the document-edited state (macOS). |
| `gpui_resize` | `(double, double)` | Resize the content area. |
| `gpui_set_bounds` | `(double, double, double, double)` | Resize (x/y accepted but ignored). |
| `gpui_close_window` | `()` | Close the current window. |
| `gpui_close_window_id` | `(int64_t)` | Close a specific window. |
| `gpui_quit` | `()` | Quit the app. |
| `gpui_after` | `(uint64_t, int64_t)` | One-shot timer (`timerKind: "after"`). |
| `gpui_tick` / `gpui_tick_stop` | `(int64_t, double)` / `(int64_t)` | Repeating timer (`timerKind: "tick"`). |
| `gpui_delay` / `gpui_delay_cancel` | `(int64_t, double)` / `(int64_t)` | Cancellable one-shot timer (`timerKind: "delay"`). |
| `gpui_animation` | `(int64_t, double, const uint8_t*, size_t)` | Start an animation clock; easing name (`linear`, `easeIn`, `easeOut`, `easeInOut`). |
| `gpui_animation_pause` / `gpui_animation_resume` / `gpui_animation_stop` | `(int64_t)` | Control an animation clock. |
| `gpui_animation_phase` | `(int64_t) -> double` | Eased phase in `0..=1` (0.0 for unknown ids). |
| `gpui_animation_state` | `(int64_t, uint8_t*, size_t) -> size_t` | JSON `{phase, raw, state, running}`. |
| `gpui_easing_at` | `(const uint8_t*, size_t, double) -> double` | Evaluate an easing at `t`. |
| `gpui_set_menus` | `(const uint8_t*, size_t)` | JSON `{menus: [...]}`. Menu ids 0–31 (higher ids clamp to 31); 32 menu actions / 64 named key bindings total. |
| `gpui_bind_keys` | `(const uint8_t*, size_t)` | `stroke=name; ...` bindings. |
| `gpui_bind_keys_scoped` | `(const uint8_t*, size_t, const uint8_t*, size_t)` | Scoped bindings matched against `keyContext`. |
| `gpui_prompt` | `(const uint8_t*, size_t)` | Modal prompt JSON `{level, message, detail?, buttons[], promptId}`. |
| `gpui_prompt_for_paths` | `(const uint8_t*, size_t)` | Open-file dialog JSON. |
| `gpui_prompt_for_new_path` | `(const uint8_t*, size_t)` | Save dialog JSON. |
| `gpui_focus` | `(const uint8_t*, size_t)` | Focus a node id. |
| `gpui_focus_next` / `gpui_focus_previous` | `()` | Move focus in tab order. |
| `gpui_blur` | `()` | Clear focus. |
| `gpui_focused_id` | `(uint8_t*, size_t) -> size_t` | Focused node id, or empty. |
| `gpui_scroll_to` | `(const uint8_t*, size_t, double, double)` | Scroll a container to an offset. |
| `gpui_scroll_index` | `(const uint8_t*, size_t, int32_t)` | Scroll a `list` (by list key) to a row. |
| `gpui_scroll_offset` | `(const uint8_t*, size_t, uint8_t*, size_t) -> size_t` | JSON `{x, y}`. |
| `gpui_scroll_extent` | `(const uint8_t*, size_t, uint8_t*, size_t) -> size_t` | JSON `{x, y, contentWidth, contentHeight, viewWidth, viewHeight, maxX, maxY}`. |
| `gpui_node_bounds` | `(const uint8_t*, size_t, uint8_t*, size_t) -> size_t` | JSON `{x, y, w, h}` from `captureBounds`. |
| `gpui_list_offset` | `(const uint8_t*, size_t, uint8_t*, size_t) -> size_t` | JSON `{x, y, index}`. |
| `gpui_editor_undo` / `gpui_editor_redo` | `(const uint8_t*, size_t)` | Undo/redo in a named editor. |
| `gpui_read_clipboard` | `(uint8_t*, size_t) -> size_t` | Last clipboard text read by the shim. |
| `gpui_request_clipboard` | `()` | Request an async clipboard read (arrives as a `clipboard` event). |
| `gpui_write_clipboard` | `(const uint8_t*, size_t)` | Write text to the clipboard. |
| `gpui_displays` | `(uint8_t*, size_t) -> size_t` | JSON array `[{id, x, y, w, h}]`. |
| `gpui_primary_display` | `(uint8_t*, size_t) -> size_t` | JSON object or `null`. |
| `gpui_capture_window_png` | `(const uint8_t*, size_t, uint8_t*, size_t) -> size_t` | Capture the active window to a PNG (macOS `screencapture -l`; Linux X11 `GetImage`) written to the given path; JSON `{ok, width, height, scale, contentOriginX, contentOriginY}` or `{ok:false, error}`. |

## Wire format

See README § "JSON node protocol" and § "Style reference" for the full field
reference. Notes:

- Element nodes carry top-level `captureBounds: true` / `mouseWindow: [...]`
  flags.
- Text nodes carry `id` (when named), `style`, and `value`; they take no
  events.
- Inputs/editors are keyed by their `id`; their values are owned by the shim
  and echo back through `change`/`submit` events.
- Event JSON carries at least `type`, `id`, `windowId`. Node-scoped events:
  `click`, `mouseDown`, `mouseUp`, `mouseMove`, `mouseDownOut`, `mouseUpOut`,
  `mouseExit`, `auxClick`, `mouseWindow`, `hover`, `scroll`, `keyDown`,
  `keyUp`, `drop`, `change`, `submit`, `focus`, `blur`. Window-scoped events:
  `resize`, `moved`, `focus`, `blur`, `close`, `closeRequest`, `timer`,
  `menu`, `prompt`, `keyAction`, `paths`, `newPath`, `clipboard`.
- Shortcut strokes in `gpui_bind_keys`, `gpui_bind_keys_scoped` and menu item
  `keys` are portable: on non-macOS hosts the shim rewrites the `cmd`
  modifier token to `ctrl` (and binds `ctrl-q` as the default quit shortcut),
  so the same stroke string works on macOS and Linux.
- Window options JSON keys mirror `RunOptions`: `title`, `width`, `height`,
  `x`, `y`, `titlebar`, `trafficLightX`/`trafficLightY`, `focus`, `show`,
  `movable`, `resizable`, `minimizable`, `minWidth`, `minHeight`,
  `background`, `appId`, `decorations`, `kind`, `tag`, `displayId`,
  `tabbingIdentifier`, `appOwnsTitlebarDrag`, `useDisplayP3`,
  `inactiveFrameInterval`, `lowPowerFrameInterval`, `thermalFrameInterval`
  (JSON `null` disables the limit).

## Failure modes

- Unknown enum-like strings in JSON fall back to defaults. Blood-side enums
  prevent typos at compile time.
- Malformed JSON in a frame is treated as an empty tree; malformed event JSON
  becomes an empty `Event` (type/id `""`).
- Closing an input/editor's host window destroys its state; ids are not stable
  across windows.
- `gpui_capture_window_png` returns `{ok:false, error}` when no window is open,
  on Wayland or headless sessions, and on platforms other than macOS and Linux
  X11. On X11 the captured image is the client window itself, so
  `contentOriginX`/`contentOriginY` are `0.0` and `width`/`height` are the
  window's pixel dimensions.
