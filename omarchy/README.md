# Handy on Omarchy

Wires Handy into an Omarchy desktop (Hyprland + waybar): a status indicator in the
bar and F9 for dictation.

## Install

```bash
./omarchy/install.sh    # ./omarchy/uninstall.sh to reverse
```

Both scripts back up every file they touch as `<file>.bak.<timestamp>` and are safe
to run twice. Requires `jq`, `wl-clipboard` and `python3`.

That wires up the desktop. To get the live indicator you also need this fork's
binary in place of whatever Handy you have installed:

```bash
bun run build                                            # frontend into dist/
cargo build --release --manifest-path src-tauri/Cargo.toml \
            --features tauri/custom-protocol             # see note below
cp -n /usr/bin/handy ~/.cache/handy.pacman.bak          # keep the packaged one
sudo install -m755 src-tauri/target/release/handy /usr/bin/handy
sudo install -m644 src-tauri/resources/*warning*.png /usr/lib/Handy/resources/
pkill -x handy; setsid /usr/bin/handy >/dev/null 2>&1 &
```

`--features tauri/custom-protocol` is not optional. Without it `tauri-build` emits
`cargo:rustc-cfg=dev`, the frontend is not embedded, and the window loads the Vite
dev server at `localhost:1420` instead — the app starts, the backend logs look
healthy, and you get a blank "Connection refused" window. `bun run tauri build`
sets the feature for you but also runs the bundler. To check a build:
`grep rustc-cfg src-tauri/target/release/build/handy-*/output` must not list `dev`
(mind stale directories from earlier builds — compare timestamps).

The binary links against `/usr/lib/Handy` via RUNPATH, so the packaged
`libtranscribe`/`libggml` stay as they are. `pacman -Syu` will revert the binary
when the `handy` package updates; `sudo pacman -S handy` restores it deliberately.

## Keybinds

| Key         | Action                     |
| ----------- | -------------------------- |
| `F9`        | Toggle dictation           |
| `Shift+F9`  | Cancel current operation   |

`F9` is bound by default in Omarchy to `voxtype` push-to-talk; the installer adds an
`unbind = , F9` before claiming it.

## Waybar indicator

Sits last in `modules-center`. Left click toggles dictation, right click copies the
last transcription to the clipboard, middle click focuses the Handy window. It is
dimmed when idle, pulses red while recording, and turns amber while transcribing.

The indicator reads `$XDG_RUNTIME_DIR/handy/status.json`, which is written by this
fork's Rust code (which then signals waybar with `pkill -RTMIN+12 waybar`). With
upstream Handy installed the file never appears and the module falls back to a
static, dimmed mic glyph — the keybinds and clicks still work.
