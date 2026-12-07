#!/bin/bash
# Build dan pasang Claude Gateway Menu Bar ke ~/Applications.
# Perlu Xcode Command Line Tools (swiftc). Tidak mengubah ~/.claude/settings.json.
set -euo pipefail
cd "$(dirname "$0")"

APP="${APP_DIR:-$HOME/Applications}/ClaudeGatewayTray.app"
BIN="$APP/Contents/MacOS/ClaudeGatewayTray"

pkill -x ClaudeGatewayTray 2>/dev/null || true

mkdir -p "$APP/Contents/MacOS"
swiftc -O -swift-version 5 main.swift -o "$BIN"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.syafwan.claude-gateway-tray</string>
  <key>CFBundleName</key><string>Claude Gateway Tray</string>
  <key>CFBundleExecutable</key><string>ClaudeGatewayTray</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"

# Perintah terminal, setara claude-switch-kantor / claude-switch-personal di Windows.
mkdir -p "$HOME/.local/bin"
for p in kantor personal; do
  printf '#!/bin/bash\nexec "%s" switch %s\n' "$BIN" "$p" > "$HOME/.local/bin/claude-switch-$p"
  chmod +x "$HOME/.local/bin/claude-switch-$p"
done

# Template profil: dibuat hanya jika belum ada, izin 0600.
PROFILES="$HOME/.claude/env-profiles.json"
if [ ! -e "$PROFILES" ]; then
  mkdir -p "$HOME/.claude"
  cat > "$PROFILES" <<'JSON'
{
  "kantor": {
    "ANTHROPIC_BASE_URL": "https://ai.geoms.space",
    "ANTHROPIC_AUTH_TOKEN": "GANTI_DENGAN_API_KEY_ANDA",
    "CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY": "1"
  },
  "personal": {}
}
JSON
  chmod 600 "$PROFILES"
  echo "Dibuat: $PROFILES (isi ANTHROPIC_AUTH_TOKEN dulu)"
fi

echo "Terpasang: $APP"
