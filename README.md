# OmaDock

[Español](docs/README.es.md)

A configurable application dock for **Omarchy Quattro** by **ElMeGGa / OmaDesktop**. Launch and pin apps, switch between their open windows and choose which Hyprland layouts show the dock.

![OmaDock cover featuring its settings panel, window list and application dock](preview.png)

## Install

OmaDock is a Quickshell service plugin for Omarchy Quattro. This release was tested on Omarchy 4.6.0rc2-1 with the Hyprland Lua dispatcher API. It uses the Quickshell, Hyprland, UWSM and dock helpers shipped with Omarchy. There are no extra packages or setup scripts.

```sh
omarchy plugin add https://github.com/megga-ernesto/omadock.git --enable --yes
```

Omarchy enables OmaDock as a replacement for its built-in dock. Right-click the application grid at the end of the dock to open **Dock settings**. On a fresh setup, the dock is enabled in all three workspace layouts: **Floating**, **Tiling** (Dwindle), and **Scrolling**. To reach settings from any layout, run:

```sh
omarchy-shell omarchy.dock settings
```

Update or remove OmaDock with the standard plugin commands:

```sh
omarchy plugin update elmegga.omadock --yes
omarchy plugin remove elmegga.omadock --yes
```

To switch back while keeping OmaDock installed, run `omarchy plugin disable elmegga.omadock` followed by `omarchy plugin enable omarchy.dock`. Your position and pins are shared with Omarchy's built-in dock.

## Workspace and window controls

| Control | What it does |
| --- | --- |
| **Show the dock in** | Enable it in any combination of **Floating**, **Tiling** (Dwindle) and **Scrolling**. The same settings apply to each selected layout. |
| **Position** | Place it at the bottom, top, left or right edge. |
| **Always visible** | Reserves space for tiled and maximized windows. If a floating window overlaps the dock strip, OmaDock fits it back into the work area once movement settles. |
| **Auto-hide** | Frees the edge. Move the pointer to that edge to reveal the dock. |
| **Dynamic** | Shows the dock when the strip is clear and hides it when a window overlaps. The edge still reveals it. |
| **Open applications** | Include windows from all workspaces or only the active workspace on each monitor. Pins remain available in either mode. |
| **Window indicators** | One mark per eligible window. The theme accent highlights the focused window. |

The dock hides when a workspace enters exclusive fullscreen.

### Launch and switch

- Left-click an app to launch or switch to it. Middle-click to launch another instance when the app's launcher supports it.
- Right-click a running app to pin it. Drag icons to pin or reorder them. The app grid opens a searchable launcher.
- OmaDock reads local desktop entries and uses the active icon family. If an app lacks a direct icon match, it looks for local matches by app identifier, name or domain, then uses a generic icon.
- Assign **Ctrl**, **Shift** or **Alt** plus left-click to **New instance**, **Minimize window** or **Close window** in **Behavior**. Each shortcut starts disabled. Minimize and close target one window in the current workspace, prioritizing the focused window. A normal click or the window list can bring a minimized window back.

### Compact window list

Hover over a running app to see its windows. Click a title to focus that window. The list follows your workspace filter and scrolls when it has more rows than fit.

**Behavior → Window list** has three independent controls:

| Setting | Default |
| --- | --- |
| Show on hover | On |
| Close window button | On |
| Force quit button | Off |

**Close** asks the individual window to close. **Force quit** requires confirmation and ends the owning process, which can close multiple windows and discard unsaved work.

![Three windows with a compact list and optional close actions](docs/windows.webp)

## Appearance

Choose the icon size, spacing, zoom, inner padding, edge distance, corner radius and border thickness. Hover zoom defaults to **38%**. Set it to **0%** to disable it. Background transparency follows the **active theme** by default. Choose **Manual** to set it from 0% (opaque) to 100% (transparent). Icons retain the colors of the active icon family.

Each appearance control has a reset button. **Reset all settings** on that tab restores the defaults for Appearance.

Icon size defaults to **28**, padding to **2**, and the screen-edge gap to **1**. In Always visible mode, the smaller footprint helps preserve stacked Dwindle splits on compact displays. Existing custom values are preserved.

| Behavior | Appearance |
| --- | --- |
| ![Dock behavior settings showing the three layouts, app scope and visibility](docs/behavior.webp) | ![Appearance settings showing theme transparency, icon size, zoom and spacing](docs/appearance.webp) |

More captures: [Dock and window indicators](docs/dock.webp) · [Force quit confirmation](docs/force-confirmation.webp). The screenshots show the plugin with example windows and settings.

## Configuration and license

Settings are stored in the OmaDock entry in `~/.config/omarchy/shell.json`. Edits made through the UI save there through the Omarchy shell API. The dock uses local window metadata, desktop entries and icons, and supports English and Spanish.

[MIT license](LICENSE). Based on Omarchy's built-in dock by David Heinemeier Hansson.
