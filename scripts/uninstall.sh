#!/bin/bash
# Removes Claude Meter and everything it put on this Mac: the app, its login item, its data
# and cache, its preferences, and the statusline entry it added to ~/.claude/settings.json.
set -euo pipefail
# The running app is the bare binary; `ClaudeMeter --status` or `--render` runs carry flags
# and are left alone.
RUNNING='ClaudeMeter\.app/Contents/MacOS/ClaudeMeter$'

APP="$HOME/Applications/ClaudeMeter.app"

pkill -f "$RUNNING" || true
for _ in $(seq 50); do pgrep -f "$RUNNING" >/dev/null || break; sleep 0.1; done
# One that hangs past five seconds would recreate its data folder after it is removed.
pkill -9 -f "$RUNNING" || true
if [[ -x "$APP/Contents/MacOS/ClaudeMeter" ]]; then
  "$APP/Contents/MacOS/ClaudeMeter" --unregister-login
fi

# Only a statusline that is exactly the tap; one that also runs something else is left for
# you to edit. Written to a temp file and renamed, so Claude Code never sees half a file.
python3 - <<'EOF' || echo "statusline entry: couldn't update ~/.claude/settings.json; remove it by hand"
import json, os, stat, tempfile
# Through a symlink (a dotfiles repo, say): the real file is rewritten and the link stays a link.
# Claude Code's config folder: CLAUDE_CONFIG_DIR when it was moved, else ~/.claude.
config = os.environ.get("CLAUDE_CONFIG_DIR") or "~/.claude"
path = os.path.realpath(os.path.join(os.path.expanduser(config), "settings.json"))
if os.path.exists(path):
    with open(path, encoding="utf-8") as f:
        settings = json.load(f)
    command = str((settings.get("statusLine") or {}).get("command", "")).strip().strip('"').strip("'")
    if command.endswith("/claude-meter-tap") or command == "claude-meter-tap":
        del settings["statusLine"]
        mode = stat.S_IMODE(os.stat(path).st_mode)
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
        os.chmod(tmp, mode)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(settings, f, indent=2, ensure_ascii=False)
            f.write("\n")
        os.replace(tmp, path)
        print("statusline entry: removed")
    elif "claude-meter-tap" in command:
        print("statusline entry: runs the tap alongside something else; left for you to edit")
EOF

# The last two are macOS's own folders for the app's bundle id (made for it, not by it): only this app's.
rm -rf "$APP" \
  "$HOME/Library/Application Support/ClaudeMeter" \
  "$HOME/Library/Caches/ClaudeMeter" \
  "$HOME/Library/Caches/local.vinnie.ClaudeMeter" \
  "$HOME/Library/HTTPStorages/local.vinnie.ClaudeMeter"
defaults delete local.vinnie.ClaudeMeter 2>/dev/null || true
echo "Claude Meter removed."
# You add the Console key yourself (Help shows how), so it is yours to keep or remove.
if security find-generic-password -s "Claude Meter Console key" >/dev/null 2>&1; then
  echo "Left in your keychain: \"Claude Meter Console key\". Remove it with:"
  echo "  security delete-generic-password -s \"Claude Meter Console key\""
fi
