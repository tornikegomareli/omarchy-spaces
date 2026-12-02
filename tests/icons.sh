#!/usr/bin/env bash
# Exercise the widget's desktop-entry lookup, icon index and live revision watcher.
set -euo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
shell_dir=${OMARCHY_PATH:-/usr/share/omarchy}/shell
fixture=$(mktemp -d)
cd "$fixture"
cleanup() {
  if [[ -n ${pid:-} ]]; then
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  fi
  rm -rf -- "$fixture"
}
trap cleanup EXIT
# Quickshell watches every ancestor of its XDG application directories. Anchor
# those paths at this shell's cwd so unrelated changes in /tmp cannot trigger a scan.
export HOME="/proc/$$/cwd/home" XDG_DATA_DIRS="/proc/$$/cwd/system"
export XDG_DATA_HOME="$HOME/.local/share" XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache" XDG_STATE_HOME="$HOME/.local/state"
revision=$XDG_STATE_HOME/omarchy/current/icons.revision
system_theme=$XDG_DATA_DIRS/icons/hicolor
system_png=$system_theme/16x16/apps/spaces-test-app.png
user_icons=$XDG_DATA_HOME/icons/hicolor/scalable/apps
apps=$XDG_DATA_HOME/applications
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$apps" "$user_icons" "${revision%/*}" "${system_png%/*}" "$fixture/config"
cp /usr/share/icons/hicolor/index.theme "$system_theme/"
base64 -d > "$system_png" <<<'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAFklEQVR4nGPQmJBAEmIY1TCqYfhqAACkJBgQYZedKAAAAABJRU5ErkJggg=='
echo '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><circle cx="8" cy="8" r="7"/></svg>' > "$HOME/paper.svg"

# A hidden entry matches the window class by ID. The visible launcher has its own icon.
cat > "$apps/spaces-test-window.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Hidden helper
Exec=/usr/bin/true
Icon=spaces-test-hidden
StartupWMClass=spaces-test-window
NoDisplay=true
DESKTOP
cat > "$apps/spaces-test-launcher.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Visible launcher
Exec=/usr/bin/true
Icon=spaces-test-app
StartupWMClass=spaces-test-window
DESKTOP

ln -s "$shell_dir/Commons" "$shell_dir/Ui" "$repo"/{Spaces.qml,SpacesSettings.qml,Model.js,assets,scripts} "$fixture/config/"
cp "$repo/tests/icons.test.qml" "$fixture/config/shell.qml"
QT_QPA_PLATFORM=wayland qs -p "$fixture/config" > "$fixture/qs.log" 2>&1 &
pid=$!
query() { qs ipc --pid "$pid" call icons "$@"; }
expect() {
  local expected=$1 actual i
  shift
  for ((i=0; i<60; i++)); do
    if actual=$(query "$@" 2>/dev/null) && [[ $actual == "$expected" ]]; then return; fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.05
  done
  tail -10 "$fixture/qs.log" >&2
  echo "Expected $* to return '$expected', got '$actual'" >&2
  exit 1
}

expect "$system_png" indexed spaces-test-app
expect 'image://icon/spaces-test-app' source
# Let the startup desktop-entry notification finish its debounced scan.
sleep 2
ln -s "$HOME/paper.svg" "$user_icons/spaces-test-app.svg"
echo '10 10' > "$revision"
expect "file://$user_icons/spaces-test-app.svg?theme=10" source

scans=$(query scans)
echo '11 10' > "$revision"
expect "file://$user_icons/spaces-test-app.svg?theme=11" source
expect "$scans" scans

ln -s "$HOME/paper.svg" "$user_icons/spaces-test-new.svg"
echo '12 12' > "$revision"
expect "$user_icons/spaces-test-new.svg" indexed spaces-test-new
expect "$((scans + 1))" scans
rm "$user_icons/spaces-test-app.svg"
echo '13 13' > "$revision"
expect "file://$system_png" source
echo 'Spaces icon tests passed'
