#!/bin/bash
set -e

# Handy → Omarchy uninstaller: reverses install.sh

WAYBAR_CONFIG="$HOME/.config/waybar/config.jsonc"
WAYBAR_STYLE="$HOME/.config/waybar/style.css"
BINDINGS="$HOME/.config/hypr/bindings.conf"
TS=$(date +%Y%m%d-%H%M%S)

echo ""
echo "  󰍬  Removing Handy from Omarchy"
echo ""

cp "$WAYBAR_CONFIG" "$WAYBAR_CONFIG.bak.$TS"
tmp=$(mktemp)
python3 - "$WAYBAR_CONFIG" "$tmp" <<'PY'
import json, sys

src, dst = sys.argv[1], sys.argv[2]
s = open(src).read()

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

data['modules-center'] = [m for m in data.get('modules-center', []) if m != 'custom/handy']
data.pop('custom/handy', None)

json.dump(data, open(dst, 'w'), indent=2, ensure_ascii=False)
PY
mv "$tmp" "$WAYBAR_CONFIG"
echo "  ✓ Waybar module removed (backup: $WAYBAR_CONFIG.bak.$TS)"

cp "$WAYBAR_STYLE" "$WAYBAR_STYLE.bak.$TS"
sed -i '/^\/\* ===== Handy ===== \*\//,/^\/\* ===== \/Handy ===== \*\//d' "$WAYBAR_STYLE"
echo "  ✓ Waybar CSS removed (backup: $WAYBAR_STYLE.bak.$TS)"

cp "$BINDINGS" "$BINDINGS.bak.$TS"
sed -i '/^# ===== Handy =====$/,/^# ===== \/Handy =====$/d' "$BINDINGS"
echo "  ✓ Hyprland binds removed (backup: $BINDINGS.bak.$TS)"

hyprctl reload >/dev/null 2>&1 || true
omarchy-restart-waybar 2>/dev/null || true

echo ""
echo "  ✓ Done"
echo ""
