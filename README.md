<h1 align="center">Spaces</h1>

<h3 align="center">See what runs on every workspace.</h3>

<p align="center">
  <img src=".github/assets/film-apps.png" width="100%" alt="The Omarchy bar with Spaces: five workspaces, each showing the app icons open on it" />
</p>

Spaces is a workspace switcher for the [Omarchy](https://omarchy.org) bar. Each workspace shows the icons of the apps open on it. The active one slides open, and the focused window is highlighted.

## Peek before you jump

Hover another workspace to see it live, laid out the way it is on screen. Click a window in the preview to jump to it. Hovering an app icon highlights its windows and brings its floating thumbnail to the front, where it stays as you move into the preview. Clicking an app icon closes the preview.

**Previews → Preview current workspace**, off by default, previews the workspace you are on too:

```sh
omarchy bar set tornikegomareli.spaces previewActive true --json
```

**Previews → Preview style → Windows** shows one card per window with its title instead of the miniature. Click a card to jump to that window. Hovering an app icon shows only that app's windows, and hovering the workspace number shows them all again. The default stays **Workspace**:

```sh
omarchy bar set tornikegomareli.spaces previewStyle windows
```

Minimized floating windows keep their icons on their original workspace and
remain in the preview at their previous position and size. Their icons and
thumbnails are dimmed. Click either one to restore the window on that
workspace. Minimize needs Omarchy 4.5 and a floating workspace.

Previews follow the monitor's orientation, including portrait displays, and shrink to fit the available screen space while keeping the full workspace visible. The size setting controls the longest side, so portrait and landscape previews have a comparable size.

<p align="center">
  <img src=".github/assets/film-preview.png" width="100%" alt="Hovering workspace 2 opens a live preview with omarchy.org and Neovim side by side" />
</p>

## Know when your agent needs you

Terminals running Claude Code get a badge: a spinner while the agent works, a pulsing `!` when it needs your input, and a check mark when it is done. A workspace with an agent waiting on you pulses too. If a reporting process dies without sending `end`, the bar clears its live badge after the next process check, normally within a minute.

<p align="center">
  <img src=".github/assets/film-agent.png" width="100%" alt="A terminal icon on workspace 4 with an orange exclamation badge: the agent needs input" />
</p>

To turn it on, add these hooks to `~/.claude/settings.json`:

```json
{
  "hooks": {
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/claude-hook working", "async": true }] }],
    "PostToolUse": [{ "hooks": [{ "type": "command", "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/claude-hook working", "async": true }] }],
    "Notification": [{ "hooks": [{ "type": "command", "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/claude-hook waiting", "async": true }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/claude-hook done", "async": true }] }],
    "SessionEnd": [{ "hooks": [{ "type": "command", "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/claude-hook end", "async": true }] }]
  }
}
```

Other agents can report the same way: `omarchy-shell tornikegomareli.spaces agent <session> <working|waiting|done|end> <pids>`, where `<pids>` lists the agent's process and its parents, comma-separated.

### OpenCode

`hooks/opencode-plugin.js` is an OpenCode plugin that reports for you, so a terminal running OpenCode gets the same badge a Claude Code terminal gets. It reports through the `omarchy-shell` command above, so nothing else is needed.

To turn it on, link it into OpenCode's plugins folder (OpenCode 1.4 or newer):

```sh
mkdir -p ~/.config/opencode/plugins
ln -sfn ~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/opencode-plugin.js \
        ~/.config/opencode/plugins/spaces.js
```

The link points into the installed plugin, so `omarchy plugin update tornikegomareli.spaces` updates the reporter too. Restart OpenCode, run a prompt, and the terminal icon spins in the bar while it works and gets a check mark when it stops.

On OpenCode 2.x, server plugins run in a background service outside your terminal, so the badge comes from a TUI plugin instead. Link it as well, and add its directory to `~/.config/opencode/cli.json`:

```sh
mkdir -p ~/.config/opencode/plugins/spaces-tui
ln -sfn ~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/opencode-tui.js \
        ~/.config/opencode/plugins/spaces-tui/tui.js
```

```json
{
  "plugins": ["~/.config/opencode/plugins/spaces-tui"]
}
```

`working` and `done` are reported as OpenCode works. `waiting` needs a permission prompt, so with `--auto` it rarely appears: OpenCode answers its own permission requests in milliseconds, and the plugin waits 1.5s before showing a `!` so a prompt answered instantly never flashes. To see it, run `opencode` without `--auto` and ask it to do something that needs approval.

### omp

`hooks/omp-extension.js` is an [oh-my-pi](https://github.com/can1357/oh-my-pi) extension that reports for you, so a terminal running `omp` gets the same badge a Claude Code terminal gets. It reports through the `omarchy-shell` command above, so nothing else is needed.

To turn it on, add it to your omp config:

```yaml
# ~/.omp/agent/config.yml
extensions:
  - ~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/omp-extension.js
```

Restart `omp`, run a prompt, and the terminal icon spins in the bar while it works and gets a check mark when it stops.

`working` and `done` are reported as omp works. `waiting` appears when a tool needs approval — in non-yolo mode (`tools.approvalMode: write` or `always-ask`) or when the agent calls the `ask` tool — and waits 1.5s before showing a `!` so a prompt answered instantly never flashes. Two limits are worth knowing: dialogs opened by *other* extensions through `ctx.ui.confirm` or `ctx.ui.select` cannot be observed and never show a badge, and only the main session reports, because subagents share the parent process.

### Cursor

`hooks/cursor-reporter.js` is a [Cursor](https://cursor.com) hook that reports for you, so a Cursor window (or a terminal running `cursor-agent`) gets the same badge a Claude Code terminal gets. It reports through the `omarchy-shell` command above, so nothing else is needed.

To turn it on, register it in `~/.cursor/hooks.json`:

```json
{
  "version": 1,
  "hooks": {
    "beforeSubmitPrompt":   [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "preToolUse":           [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "beforeShellExecution": [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "afterShellExecution":  [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "afterFileEdit":        [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "postToolUse":          [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "afterAgentThought":    [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }],
    "stop":                 [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10, "loop_limit": null }],
    "sessionEnd":           [{ "command": "~/.config/omarchy/plugins/tornikegomareli.spaces/hooks/cursor-reporter.js", "timeout": 10 }]
  }
}
```

The path lives inside the installed plugin, so `omarchy plugin update tornikegomareli.spaces` keeps the reporter current; there is no npm package. Restart Cursor, run a prompt, and the Cursor window spins in the bar while it works and gets a check mark when it stops.

The `stop` entry needs `"loop_limit": null`: Cursor disables `stop` hooks after 5 runs by default, which would silently kill the reporter mid-session.

`waiting` is not reported: Cursor exposes no hook for "the agent asked the user a question", so a `!` badge would be a guess. `sessionStart` is ignored (an idle agent is not working). `cursor-agent` in a terminal fires only a subset of hooks (shell hooks, `postToolUse`, `stop`), so its badge follows the same transitions with coarser steps. A `stop` with an aborted or errored turn still reports `done`; the next prompt flips back to `working`.

## Install

```sh
omarchy plugin add https://github.com/tornikegomareli/omarchy-spaces.git --enable
omarchy plugin disable omarchy.workspaces   # optional: replace the built-in switcher
```

Requirements:

- Omarchy 4 with the Quickshell bar (Hyprland 0.56 or newer)
- `jq` for the agent hook (installed with Omarchy)
- Claude Code, OpenCode, omp, or Cursor, only for agent status (the Cursor reporter also needs Node.js)

Works with the bar on any edge of the screen. Tested on a single monitor.

To update, then load the new code:

```sh
omarchy plugin update tornikegomareli.spaces
omarchy restart shell
```

## Remove

```sh
omarchy plugin remove tornikegomareli.spaces
omarchy plugin enable omarchy.workspaces   # bring back the built-in switcher
```

If you added the agent hooks or the settings key below, delete those lines from `~/.claude/settings.json` and `~/.config/hypr/bindings.lua` (including the Super number bindings, if you added them). If you linked the OpenCode plugin, remove the link:

```sh
rm ~/.config/opencode/plugins/spaces.js
```

On 2.x, also remove `~/.config/opencode/plugins/spaces-tui` and its entry in `~/.config/opencode/cli.json`.

If you added the omp extension line, delete it from `~/.omp/agent/config.yml`, or omp will keep loading a path that no longer exists.

If you added the Cursor hook, remove those entries from `~/.cursor/hooks.json`.

## Using it

- Click a workspace to go there. Click an icon to focus that window.
- Scroll over the widget to move between workspaces.
- Hover an icon to see the window title.
- Hover another workspace to preview it. Click a window in the preview to focus it.
- Right-click the widget to open settings. An optional gear can be enabled under Appearance → Settings button; it stays in a fixed slot before the workspaces.

## Settings

<img src=".github/assets/settings.png" width="330" align="right" alt="Spaces settings panel" />

Settings are organised into App icons, Windows, Appearance, Workspaces, Previews, and Behaviour. Each section fits its controls without an internal scroll area, and changes apply automatically and are saved to `~/.config/omarchy/shell.json`.

With **Custom** selected under Appearance → Workspace label, the icon fields live in two collapsible groups: **Active workspace icon** for the focused workspace and **Workspaces 1-10** for a grid of ten, one open at a time and both closed by default, so the panel stays short.

Under Appearance, **Pill height** and **Pill padding** size the pills by hand. Both are 0 by default, which keeps the automatic pill height (bar height minus the usual inset) and the padding that comes from the density. Set Pill height to 8 px or more for a thinner pill with bar background above and below it; it is capped to the bar height. Set Pill padding to 1–24 for the space inside each pill, the same on the left and on the right. Radius, icon size and centring follow the height. **Pill shape → Oval** gives the pills round ends whatever your window rounding, with a little more padding so icons clear the ends. **Focused app → Dot** drops the tiles behind app icons and marks the focused app with a small dot under it, like a dock.

On Omarchy 4.5 and later, enabling **Only this monitor's workspaces** reads
Omarchy's monitor state file (`~/.local/state/omarchy/monitors/workspaces` on
4.6, `monitor-workspaces` on 4.5) to display monitor-local numbers. Workspaces
11–15 appear as 1–5 on the second monitor, and **Always show workspaces**
keeps that monitor's own empty slots visible. Clicking a local slot uses
Omarchy's monitor-aware workspace action. Workspaces visiting from another
monitor keep their global labels. Without a matching monitor entry in the
state file, or with per-monitor filtering disabled, global numbering remains.

Use Tab / Shift+Tab to move through controls and Enter / Space to activate them. On sliders, use Left / Right to adjust by one, or Home / End for the minimum or maximum. Reset to defaults asks for confirmation before resetting all sections.

To open settings with a key, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + ALT + S", "Spaces settings", "omarchy-shell tornikegomareli.spaces toggle")
```

To preview a workspace from a key or script, without hovering:

```sh
omarchy-shell tornikegomareli.spaces peek 3
```

Settings can also be set from a script:

```sh
omarchy bar set tornikegomareli.spaces showApps all
```

### Custom agent icons

Terminals running Claude Code, Codex or Grok get their logos through **Agent icons**. Other tools can join through the `customAgents` key, which is set from a script:

```sh
omarchy bar set tornikegomareli.spaces customAgents '[{"name": "Herdr", "icon": "herdr-app", "title": "^herdr"}]' --json
```

Each entry takes three fields:

- `title`: a regular expression tested against the window title. Only known terminal apps (Alacritty, Ghostty, Kitty, and the rest of the list) are considered, and the built-in agent rules win over custom ones.
- `icon`: an icon-theme name like `herdr-app`, an absolute path, or a `file://` URL — resolved the same way as desktop-entry icons.
- `name`: shown in the icon's tooltip.

The first matching rule wins, up to 20 rules are kept, and entries with missing fields or an uncompilable regex are ignored. The rules follow the same **Agent icons** switch as the built-ins. There is no settings-panel control for this key yet; note that **Reset to defaults** clears it along with everything else.

### Pill border

Off by default. Turn on Appearance → Pill border to draw an outline around a workspace's number and icons, so they read as one box. It follows the icons: only pills that currently show icons get it, so with the default Show icons on setting (active or hovered) that is the active workspace, and with `all` it is every occupied workspace.

### Chromium tab favicons

Off by default. Opt in under Windows → Chromium tab favicons to show a plain Chromium window's active tab favicon instead of the generic Chromium icon. Web apps already use their launcher's icon; this is for ordinary browser windows.

When enabled, it reads Chromium's own `History` and `Favicons` files in the profile Chromium used last (`~/.config/chromium/<profile>`, from `Local State`; set `CHROMIUM_PROFILE` to a profile folder to override). They are copied first because Chromium locks them, only the matching icon is cached under `~/.cache/spaces-favicons`, and nothing leaves your machine. Leave the setting off if you would rather Spaces never read those files. Chromium only: other browsers are not covered. See `scripts/chromium-favicon`.

### Return to the previous window

Under **Behaviour → Clicking the focused app icon**, choose **Previous window**
to switch back when clicking the icon of the window you are already using.
For example, focus a browser from your terminal, then click the browser icon
again to return to that terminal. This works across workspaces too.
The destination workspace's temporary focus while switching is ignored, so
the next click returns to the window you came from.
Scratchpads and other special workspaces are excluded from this history.

Clicking a window while a scratchpad is open closes the scratchpad, like
switching workspaces does. Turn on **Behaviour → Keep an open scratchpad** to
switch the workspace under it instead, with the scratchpad kept open and
focused.

```sh
omarchy bar set tornikegomareli.spaces activeIconClick previous
```

The default, **Cycles windows** (`activeIconClick cycle`), keeps the existing
behavior for grouped apps. Grouped apps with multiple windows cycle through
their windows in either mode; **Previous window** applies to single-window icons.
Closed windows are skipped; if there is no previous window, focus stays put.
Focus history starts when Spaces loads.

Hyprland moves the pointer onto a window it focuses, so clicking an app icon
moves it off the bar. Turn off **Behaviour → Move pointer to clicked window**
to keep it where you clicked.

### Show numbers while holding Super

Off by default. When on, the workspace numbers appear while you hold Super, so you can see which workspace an app is on even if labels are set to None or Glyph. They hide again when you release Super or switch workspace.

1. Turn it on under Settings → Workspaces → Show numbers while holding Super, or from a script:

   ```sh
   omarchy bar set tornikegomareli.spaces holdSuperNumbers true
   ```

2. Spaces cannot see a held key by itself, so add these lines to `~/.config/hypr/bindings.lua`:

   ```lua
   -- Spaces: show workspace numbers while Super is held
   hl.unbind("SUPER_L")
   o.bind("SUPER_L", "Show workspace numbers",
     hl.dsp.exec_cmd("omarchy-shell tornikegomareli.spaces showNumbers"),
     { non_consuming = true })
   hl.unbind("SUPER + SUPER_L")
   o.bind("SUPER + SUPER_L", "Hide workspace numbers",
     hl.dsp.exec_cmd("omarchy-shell tornikegomareli.spaces hideNumbers"),
     { release = true })

   hl.unbind("SUPER_R")
   o.bind("SUPER_R", "Show workspace numbers",
     hl.dsp.exec_cmd("omarchy-shell tornikegomareli.spaces showNumbers"),
     { non_consuming = true })
   hl.unbind("SUPER + SUPER_R")
   o.bind("SUPER + SUPER_R", "Hide workspace numbers",
     hl.dsp.exec_cmd("omarchy-shell tornikegomareli.spaces hideNumbers"),
     { release = true })
   ```

3. Reload Hyprland (`hyprctl reload`).

The bindings are non-consuming, so Super + number, Super + Space, a quick Super tap, and every other Super shortcut work as before. With the setting off, the bindings do nothing.

To remove it, turn the setting off, delete those lines from `~/.config/hypr/bindings.lua`, and run `hyprctl reload`.

<br clear="right" />

## Development

From a clone of this repository, link it into Omarchy and run the tests:

```sh
ln -sfn "$PWD" ~/.config/omarchy/plugins/tornikegomareli.spaces
omarchy plugin enable tornikegomareli.spaces
node tests/model.test.js
node tests/opencode-plugin.test.js
node tests/omp-extension.test.js
node tests/cursor-reporter.test.js
bash tests/settings.sh
# Optional: opens a temporary Wayland window to test the settings gear and full-bar workspace targets
bash tests/gear.sh
# Optional: needs Omarchy 4.5 and a floating workspace; checks minimizing and restoring a disposable window
bash tests/minimized.sh
```

After code changes, run `omarchy restart shell`.

## License

[MIT License](LICENSE).
