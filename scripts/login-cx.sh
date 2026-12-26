#!/bin/bash
# Manage only the per-user ScreenSalvage CX job. Run as the logged-in user.
set -euo pipefail
umask 077
id=org.praxstack.ScreenSalvageCX
domain="gui/$(id -u)"
job="$domain/$id"
agents="$HOME/Library/LaunchAgents"
plist="$agents/$id.plist"
home="$HOME/Library/Application Support/ScreenSalvage CX"
bundle="$HOME/Applications/ScreenSalvage CX.app"
bin="$bundle/Contents/MacOS/Rescue"
if [[ $EUID == 0 ]]; then echo "Run without sudo." >&2; exit 1; fi
if [[ -e "$plist" ]] && [[ "$(plutil -extract Label raw "$plist")" != "$id" ]]; then
  echo "Unexpected LaunchAgent. Refusing to replace it." >&2; exit 1
fi
loaded() { launchctl print "$job" >/dev/null 2>&1; }
case "${1:-status}" in
  status)
    launchctl print "$job" | grep -E '^\s*(state|pid|runs|last exit code|program) = '
    ;;
  disable)
    if loaded; then launchctl bootout "$job"; fi
    rm -f "$plist" "$home/resume-v1.json"
    echo "CX login startup and automatic resume disabled. Presets retained."
    ;;
  enable)
    if loaded; then echo "Already loaded. Use status or disable first."; exit 1; fi
    if [[ ! -x "$bin" ]]; then echo "Copy both apps to ~/Applications first." >&2; exit 1; fi
    [[ "$(plutil -extract CFBundleIdentifier raw "$bundle/Contents/Info.plist")" == "$id" ]]
    [[ "$(plutil -extract CFBundleVersion raw "$bundle/Contents/Info.plist")" -ge 3 ]]
    codesign --verify --strict "$bundle"
    if pgrep -f "^$bin([[:space:]]|$)" >/dev/null; then
      echo "Quit ScreenSalvage CX before enabling standby." >&2; exit 1
    fi
    mkdir -p "$agents" "$home"
    chmod 700 "$home"
    tmp="$(mktemp "$agents/.$id.XXXXXX")"
    trap 'rm -f "$tmp"' EXIT
    plutil -create xml1 "$tmp"
    plutil -insert Label -string "$id" "$tmp"
    plutil -insert ProgramArguments -array "$tmp"
    plutil -insert ProgramArguments.0 -string "$bin" "$tmp"
    plutil -insert ProgramArguments.1 -string '--cx-managed' "$tmp"
    plutil -insert RunAtLoad -bool true "$tmp"
    plutil -insert KeepAlive -dictionary "$tmp"
    plutil -insert KeepAlive.SuccessfulExit -bool false "$tmp"
    plutil -insert ThrottleInterval -integer 10 "$tmp"
    plutil -insert LimitLoadToSessionType -string Aqua "$tmp"
    plutil -lint "$tmp"
    mv "$tmp" "$plist"
    launchctl bootstrap "$domain" "$plist"
    sleep 2
    if ! launchctl print "$job" | grep 'pid = [0-9]' >/dev/null; then
      echo "Standby failed. Check login items and the CX restart budget." >&2
      exit 1
    fi
    echo "ScreenSalvage CX is running at login. Use the display icon to calibrate."
    ;;
  *) echo "Usage: $0 enable|disable|status" >&2; exit 2 ;;
esac
