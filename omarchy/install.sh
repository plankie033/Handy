#!/bin/bash
set -e

# Handy → Omarchy installer
# Adds a Handy waybar indicator + F9 dictation keybinds

WAYBAR_CONFIG="$HOME/.config/waybar/config.jsonc"
WAYBAR_STYLE="$HOME/.config/waybar/style.css"
BINDINGS="$HOME/.config/hypr/bindings.conf"
TS=$(date +%Y%m%d-%H%M%S)

echo ""
echo "  󰍬  Handy for Omarchy"
echo "  ───────────────────"
echo ""

missing=()
for c in jq wl-copy python3; do command -v $c &>/dev/null || missing+=("$c"); done
if [ ${#missing[@]} -gt 0 ]; then
    echo "  ✗ Missing: ${missing[*]} (install jq / wl-clipboard / python)"
    exit 1
fi

# ── Waybar module ─────────────────────────────────────────────────────────────

cp "$WAYBAR_CONFIG" "$WAYBAR_CONFIG.bak.$TS"
tmp=$(mktemp)
python3 - "$WAYBAR_CONFIG" "$tmp" <<'PY'
import json, sys

src, dst = sys.argv[1], sys.argv[2]
s = open(src).read()

# strip // comments outside strings
out, i, instr, esc = [], 0, False, False
while i < len(s):
    c = s[i]
    if instr:
        out.append(c)
        if esc: esc = False
        elif c == '\\': esc = True
        elif c == '"': instr = False
    elif c == '"':
        instr = True; out.append(c)
    elif c == '/' and s[i+1:i+2] == '/':
        while i < len(s) and s[i] != '\n': i += 1
        continue
    else:
        out.append(c)
    i += 1
data = json.loads(''.join(out))

mods = [m for m in data.get('modules-center', []) if m != 'custom/handy']
mods.append('custom/handy')
data['modules-center'] = mods

data['custom/handy'] = {
    'exec': 'cat "$XDG_RUNTIME_DIR/handy/status.json" 2>/dev/null || '
            'echo \'{"text":"\U000f036c","tooltip":"Handy — F9 om te dicteren","class":"idle"}\'',
    'return-type': 'json',
    'signal': 12,
    'interval': 'once',
    'on-click': 'pkill -USR2 -x handy',
    'on-click-right': 'jq -r .tooltip "$XDG_RUNTIME_DIR/handy/status.json" | wl-copy',
    'on-click-middle': 'handy',
}

json.dump(data, open(dst, 'w'), indent=2, ensure_ascii=False)
PY
mv "$tmp" "$WAYBAR_CONFIG"
echo "  ✓ Waybar module (backup: $WAYBAR_CONFIG.bak.$TS)"

# ── CSS ───────────────────────────────────────────────────────────────────────

cp "$WAYBAR_STYLE" "$WAYBAR_STYLE.bak.$TS"
sed -i '/^\/\* ===== Handy ===== \*\//,/^\/\* ===== \/Handy ===== \*\//d' "$WAYBAR_STYLE"
cat >>"$WAYBAR_STYLE" <<'EOF'
/* ===== Handy ===== */

#custom-handy {
  min-width: 12px;
  margin-left: 5px;
  margin-right: 0;
  font-size: 10px;
  padding-bottom: 1px;
}

#custom-handy.idle {
  opacity: 0.35;
}

#custom-handy:hover {
  opacity: 1;
}

#custom-handy.recording {
  color: #a55555;
  opacity: 1;
  animation: handy-pulse 1s ease-in-out infinite alternate;
}

#custom-handy.transcribing {
  color: #a5883f;
  opacity: 1;
}

@keyframes handy-pulse {
  from { opacity: 1; }
  to { opacity: 0.3; }
}
/* ===== /Handy ===== */
EOF
echo "  ✓ Waybar CSS (backup: $WAYBAR_STYLE.bak.$TS)"

# ── Hyprland binds ────────────────────────────────────────────────────────────

cp "$BINDINGS" "$BINDINGS.bak.$TS"
# Only our own marked block, plus the pre-fork CTRL+Space bind it replaces.
# A bare /Handy/d would eat unrelated binds that happen to mention Handy.
sed -i -e '/^# ===== Handy =====$/,/^# ===== \/Handy =====$/d' \
       -e '/^# Handy global speech-to-text toggle$/d' \
       -e '\#^bindd = CTRL, Space, Handy Toggle, exec, .*/handy-toggle$#d' "$BINDINGS"
cat >>"$BINDINGS" <<'EOF'

# ===== Handy =====
# F9 toggles dictation, Shift+F9 cancels. The unbind releases F9 from the
# omarchy default voxtype push-to-talk binds. SIGUSR2 toggles a running Handy
# instantly - no second process, and it sidesteps Handy's Wayland key grabber.
unbind = , F9
bindd = , F9, Handy dictate, exec, pkill -USR2 -x handy
bindd = SHIFT, F9, Handy cancel, exec, handy --cancel
# ===== /Handy =====
EOF
echo "  ✓ Hyprland binds (backup: $BINDINGS.bak.$TS)"

# ── Apply ─────────────────────────────────────────────────────────────────────

hyprctl reload >/dev/null 2>&1 || true
pkill -RTMIN+12 waybar 2>/dev/null || true
omarchy-restart-waybar 2>/dev/null || true

echo ""
echo "  ✓ Done — F9 dictates, Shift+F9 cancels"
echo ""
