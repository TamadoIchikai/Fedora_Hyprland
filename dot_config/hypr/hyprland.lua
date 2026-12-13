------------------
---- MONITORS ----
------------------

local laptop_output       = "eDP-1"
local external_output     = "HDMI-A-1"

local laptop_mode         = "1920x1080@60.1"
local external_mode       = "1920x1080@60.0"

local laptop_pos          = "1920x0"
local external_pos_extend = "0x0"

local laptop_scale        = 1
local external_scale      = 1

local dualMonitorMode     = "external" --laptop/external/extend

hl.monitor({
    output   = laptop_output,
    mode     = laptop_mode,
    position = laptop_pos,
    scale    = laptop_scale,
})

hl.monitor({
    output   = external_output,
    mode     = external_mode,
    position = external_pos_extend,
    scale    = external_scale,
})

-------------------------------
---- DISPLAY ENV VARIABLES ----
-------------------------------

hl.env("LAPTOP_OUTPUT", laptop_output)
hl.env("EXTERNAL_OUTPUT", external_output)
hl.env("LAPTOP_MODE", laptop_mode)
hl.env("EXTERNAL_MODE", external_mode)
hl.env("LAPTOP_POS", laptop_pos)
hl.env("EXTERNAL_POS_EXTEND", external_pos_extend)

-- hl.env requires strings, so we cast the number values using tostring()
hl.env("LAPTOP_SCALE", tostring(laptop_scale))
hl.env("EXTERNAL_SCALE", tostring(external_scale))

---------------------
---- MY PROGRAMS ----
---------------------

local terminal          = "foot"
local fileManager       = "thunar --window"
local menu              = "fuzzel-scale.sh"
local browser           = "zen"
local browser_second    = "Helium.AppImage"
local screenshot        = [[grim -g "$(slurp)" -| GTK_THEME=Adwaita:dark swappy -f -]]
local clipBoard         = "wofi-cliphist.sh"
local powermenu         = "fuzzel-powermenu.sh"
local calculator        = "qalc_floating.sh"
local colorPicker       = "$HOME/.config/hypr/scripts/hyprPicker.sh"
local displayPicker     = "fuzzel-DisplayMode.sh --fuzzel"
local appSwitcher       = "hyprAppSwitcher.sh"
local passwordManager   = "keepassxc"
local mediaPlayer       = "flatpak run io.github.mpc_qt.mpc-qt"
local emailClient       =
[[sh -c "if hyprctl clients | grep -iq betterbird; then hyprctl dispatch 'hl.dsp.focus({ window = \"class:.*[Bb]etterbird.*\" })'; else flatpak run eu.betterbird.Betterbird -mail; fi"]]
local keyboardManager   = "$HOME/.local/bin/fcitx5_changeKeyboard.sh"

-------------------
---- AUTOSTART ----
-------------------

local autostart_wrapper = "$HOME/.local/bin/autostart-wrapper.sh"

--[==[
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user start hyprland-session.target")

    local cmd = string.format([=[
bash -lc '
# 1. Give the Wayland session 1 second to settle
sleep 1

DISPLAY_SCRIPT="$HOME/.local/bin/fuzzel-DisplayMode.sh"

# 2. Check if the display script exists and is executable
if [[ -x "$DISPLAY_SCRIPT" ]]; then

    # 3. Check if external monitor is physically connected
    external_connected=$(hyprctl monitors all -j 2>/dev/null | jq -r ".[] | select(.name == \"%s\") | .name")

    if [[ -n "$external_connected" ]]; then
        # 4. If connected, execute the display script with the requested mode
        "$DISPLAY_SCRIPT" --mode "%s" >/dev/null 2>&1

        # Give the DRM subsystem 1 second to light up the pixels before loading apps
        sleep 1
    fi
fi

# 5. Execute original autostart wrapper replacing the current bash process
exec %s
'
]=],
        external_output,  -- 1: jq select physically connected
        dualMonitorMode,  -- 2: --mode argument
        autostart_wrapper -- 3: exec autostart wrapper
    )

    hl.exec_cmd(cmd)
end)
]==]
hl.on("hyprland.start", function()
    -- Hyprland does NOT load hyprpm plugins by itself: load enabled ones
    -- (hyprexpo) every session. Errors/outdated headers raise a notification.
    hl.exec_cmd("hyprpm reload")
    hl.exec_cmd("bash -lc 'exec " .. autostart_wrapper .. "'")
    -- Quickshell modules: Alt+Tab switcher (see the ALT + TAB binds) and the
    -- Wi-Fi menu (waybar network on-click), ~/.config/quickshell/quickshell_modules
    hl.exec_cmd("qs -c quickshell_modules -d")
end)
---
-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in          = 2,
        gaps_out         = 5,

        border_size      = 2,

        col              = {
            active_border   = "rgba(9198A1aa)",
            inactive_border = "rgba(2B2B2Baa)",
        },

        resize_on_border = false,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 5,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow           = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        blur             = {
            enabled  = false,
            size     = 3,
            passes   = 1,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },
})

--------------------
---- ANIMATIONS ----
--------------------

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1.0 } } })
hl.curve("quick", { type = "bezier", points = { { 0.2, 0.8 }, { 0.2, 1 } } })
hl.curve("ultraSlow", { type = "bezier", points = { { 0.5, 0.5 }, { 0.5, 0.5 } } })

-- Original config had animations:enabled = false. These definitions are preserved
-- so they are ready if you later switch animations.enabled back to true.
hl.animation({ leaf = "global", enabled = true, speed = 1.5, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 1.5, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 2.0, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 2.0, bezier = "easeOutQuint", style = "popin 100%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.0, bezier = "linear", style = "popin 100%" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.4, bezier = "easeInOutCubic" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.2, bezier = "easeOutQuint" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.0, bezier = "easeInOutCubic" })
hl.animation({ leaf = "layers", enabled = true, speed = 0.05, bezier = "linear" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 0.05, bezier = "linear" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 0.05, bezier = "linear" })
hl.animation({ leaf = "workspaces", enabled = false, speed = 1.5, style = "fade", bezier = "easeInOutCubic" })
hl.animation({ leaf = "workspacesIn", enabled = false, speed = 1.0, style = "fade", bezier = "easeOutQuint" })
hl.animation({ leaf = "workspacesOut", enabled = false, speed = 2.5, style = "fade", bezier = "easeInOutCubic" })

---------------
---- LAYOUT ----
---------------

hl.config({
    dwindle = {
        preserve_split        = true,
        force_split           = 2,     -- new window goes to the right (or bottom)
        use_active_for_splits = true,  -- split the focused window, not the one under the cursor
        smart_resizing        = true,
    },
})

hl.config({
    master = {
        new_status = "slave",
        mfact = 0.60,
    },
})
----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
})

---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout          = "us",
        kb_variant         = "",
        kb_model           = "",
        kb_options         = "", -- Esc<->CapsLock is swapped in the kernel (udev hwdb, installSH/core.sh)
        kb_rules           = "",

        follow_mouse       = 1,
        numlock_by_default = true,
        accel_profile      = "flat",

        touchpad           = {
            natural_scroll = true,
            scroll_factor  = 0.2,
        },
    },
})

-- Old commented line kept as a reminder:
-- hl.on("hyprland.start", function() hl.exec_cmd("~/.config/hypr/scripts/setxkmap.sh") end)

hl.device({
    name        = "instant-usb-gaming-mouse-",
    sensitivity = -0.4,
})

hl.device({
    name        = "elan1200:00-04f3:3090-touchpad",
    sensitivity = 0.35,
})

hl.device({
    name        = "compx-2.4g-receiver-mouse",
    sensitivity = -0.15,
})

---------------------
---- KEYBINDINGS ----
---------------------

local mainMod   = "SUPER"
local secondMod = "ALT"
local mainAlt   = mainMod .. " + " .. secondMod

-- Applications
hl.bind("SUPER + A", function()
    -- Guard: if the plugin isn't loaded (yet), retry loading it instead of
    -- erroring with "attempt to call a nil value".
    local expo = hl.plugin and hl.plugin.hyprexpo
    if expo then
        -- Always show workspaces 1-9 as a fixed 3x3 grid. Set here (not in the
        -- top-level config) because the plugin is loaded async by hyprpm.
        hl.config({ plugin = { hyprexpo = {
            overview_mode    = "grid",
            dynamic_grid     = 0,
            columns          = 3,
            rows             = 3,
            workspace_method = "first 1",
            max_workspace    = 9,
        } } })
        expo.expo("toggle")
    else
        -- Not loaded: retry, then check it REALLY loaded. hyprpm says "Loaded"
        -- even when Hyprland rejects the .so (e.g. built against an old lib).
        hl.exec_cmd("hyprpm reload; hyprctl plugin list | grep -q 'Plugin hyprexpo' "
            .. "|| notify-send -u critical 'hyprexpo unable to load' "
            .. "'Rebuild: ~/.config/installSH/optional/hypr_plugins.sh --install --force'")
    end
end)
hl.bind("SHIFT + backspace", hl.dsp.exec_cmd("wtype -k 'delete'"))

hl.bind(mainMod .. " + Z", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainAlt .. " + E", hl.dsp.exec_cmd(emailClient))
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser))
hl.bind(mainAlt .. " + B", hl.dsp.exec_cmd(browser_second))
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd(screenshot))
hl.bind(mainAlt .. " + G", hl.dsp.exec_cmd(colorPicker))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(clipBoard))
hl.bind(mainAlt .. " + P", hl.dsp.exec_cmd(powermenu))
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd(displayPicker))
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(keyboardManager))
hl.bind(mainAlt .. "+ CTRL + P", hl.dsp.exec_cmd("hyprctl reload"))
hl.bind(secondMod .. " + O", hl.dsp.exec_cmd(calculator))
-- Alt+Tab switcher (~/.config/quickshell/quickshell_modules/AltTab.qml, started by `qs -c quickshell_modules -d`).
-- Based on hypr-user.lua by ducduy9304, https://github.com/ducduy9304/hyprland-caelestia
-- Hold ALT: Tab / Shift+Tab move the selection, releasing ALT focuses it,
-- ALT + Escape cancels. The old fuzzel switcher is still in `appSwitcher`.
local alttab_open = false
local function alttab(action)
    hl.dispatch(hl.dsp.global("alttab:" .. action))
end
hl.bind(secondMod .. " + TAB", function()
    alttab_open = true
    alttab("next")
end, { repeating = true })
hl.bind(secondMod .. " + SHIFT + TAB", function()
    alttab_open = true
    alttab("prev")
end, { repeating = true })
hl.bind(secondMod .. " + ESCAPE", function()
    alttab_open = false
    alttab("cancel")
end)
-- A release bind on ALT only fires after a lone tap of ALT, never after ALT + Tab,
-- so watch the raw key events (xkb key codes: 64 = Left Alt, 108 = Right Alt).
local KEY_LEFTALT = 64
local KEY_RIGHTALT = 108
hl.on("input.keyboard.key", function(key, _time, pressed)
    if alttab_open and pressed == 0 and (key == KEY_LEFTALT or key == KEY_RIGHTALT) then
        alttab_open = false
        alttab("commit")
    end
end)
hl.bind(mainMod .. " + CTRL + X", hl.dsp.exec_cmd("chezmoi apply"))
hl.bind(mainAlt .. " + X", hl.dsp.exec_cmd("$HOME/.config/waybar/scripts/restartWaybar.sh"))
hl.bind(mainAlt .. " + C", hl.dsp.exec_cmd("hyprctl reload > /dev/null 2>&1"))
-- Window state
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainAlt .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())

-- Move focus with Vim-style keys
hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }))

-- Move active window
hl.bind(mainAlt .. " + H", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainAlt .. " + L", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainAlt .. " + K", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainAlt .. " + J", hl.dsp.window.move({ direction = "down" }))

-- Switch to a submap called `resize`.
hl.bind(mainMod .. "+ R", hl.dsp.submap("resize"))

-- Start a submap called "resize".
hl.define_submap("resize", function()
    -- Set repeating binds for resizing the active window.
    hl.bind("l", hl.dsp.window.resize({ x = 40, y = 0, relative = true }), { repeating = true })
    hl.bind("h", hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
    hl.bind("j", hl.dsp.window.resize({ x = 0, y = 40, relative = true }), { repeating = true })
    hl.bind("k", hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })

    -- Use `reset` to go back to the global submap
    hl.bind("escape", hl.dsp.submap("reset"))
end)

-- Cycle through tiling layouts with SUPER + R
local layouts = { "dwindle", "scrolling" }

hl.bind(mainMod .. " + C", function()
    local current = hl.get_config("general.layout")

    for i, layout in ipairs(layouts) do
        if current == layout then
            local nextLayout = layouts[(i % #layouts) + 1]
            hl.config({ general = { layout = nextLayout } })
            return
        end
    end

    -- Fallback if the current layout isn't in the list
    hl.config({ general = { layout = layouts[1] } })
end)

-- Groups
hl.bind(mainMod .. " + N", hl.dsp.group.toggle())
hl.bind(mainAlt .. " + N", hl.dsp.window.move({ out_of_group = true }))
hl.bind(secondMod .. " + S", hl.dsp.group.next())
hl.bind(secondMod .. " + D", hl.dsp.group.prev())

-- Workspace navigation
-- Apps / windows
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))
hl.bind(mainMod .. " + D", hl.dsp.focus({ workspace = "+1" }))
hl.bind(mainMod .. " + S", hl.dsp.focus({ workspace = "-1" }))

for i = 1, 10 do
    local key = i % 10
    hl.bind(secondMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(secondMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
    hl.bind(secondMod .. " + CTRL + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = false }))
end

-- Move active window to adjacent workspaces
hl.bind(mainAlt .. " + D", hl.dsp.window.move({ workspace = "+1" }))
hl.bind(mainAlt .. " + S", hl.dsp.window.move({ workspace = "-1" }))

-- Example special workspace kept from original comments.
-- hl.bind(mainMod .. " + S",          hl.dsp.workspace.toggle_special("magic"))
-- hl.bind(mainAlt .. " + S",          hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mainMod .. " + mouse:274", hl.dsp.window.close())

-- Zen: Ctrl+J / Ctrl+K = next / previous tab (Ctrl+PageDown / PageUp). Zen's shortcut file can't
-- hold these (no next-tab shortcut to rebind), so Hyprland translates them, like Karabiner on the Mac.
-- Other apps get their Ctrl+J / Ctrl+K passed through unchanged; send_shortcut skips binds, so no loop.
local function zenKey(key, zenKeyName)
    hl.bind("CTRL + " .. key, function()
        local w = hl.get_active_window()
        local zen = w and w.class == "zen"
        hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL", key = zen and zenKeyName or key }))
    end, { repeating = true })
end
zenKey("J", "Page_Down")
zenKey("K", "Page_Up")

-- Thunar: Ctrl+E renames like F2 (as on the Mac). Thunar keeps one shortcut per action and F2 stays,
-- so Hyprland translates; other apps get Ctrl+E unchanged (send_shortcut skips binds, no loop).
hl.bind("CTRL + E", function()
    local w = hl.get_active_window()
    if w and w.class and w.class:lower():find("thunar", 1, true) then
        hl.dispatch(hl.dsp.send_shortcut({ mods = "", key = "F2" }))
    else
        hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL", key = "E" }))
    end
end)

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl s 10%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 10%-"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Alt+Tab switcher and Wi-Fi menu (quickshell_modules): appear and disappear instantly
hl.layer_rule({
    name    = "alttab-no-anim",
    match   = { namespace = "^alttab$" },
    no_anim = true,
})
hl.layer_rule({
    name    = "wifi-no-anim",
    match   = { namespace = "^wifi$" },
    no_anim = true,
})
-- LocalSend drop zone next to the share-icon file picker (DropZone.qml)
hl.layer_rule({
    name    = "localsend-drop-no-anim",
    match   = { namespace = "^localsend-drop$" },
    no_anim = true,
})

-- nm-connection-editor ("More settings…" in the quickshell Wi-Fi menu): float exactly
-- where the menu was (on 1920x1080: 400x525 at 1464,514; Wifi.qml menuWidth 400,
-- marginRight 56, marginBottom 8). Only the main window; edit dialogs are untouched.
hl.window_rule({
    name  = "nm-connection-editor-floating",
    match = { class = "^nm-connection-editor$", title = "^Network Connections$" },
    size  = { "monitor_w*0.2083", "monitor_h*0.4861" },
    move  = { "monitor_w*0.7625", "monitor_h*0.4759" },
    float = true,
})

-- Pavucontrol
hl.window_rule({
    name  = "pavucontrol-floating",
    match = { class = "org.pulseaudio.pavucontrol" },
    size  = { "monitor_w*0.3385", "monitor_h*0.3704" },
    move  = { "monitor_w*0.625", "monitor_h*0.5926" },
    float = true,
})

-- Blueman
hl.window_rule({
    name  = "blueman-manager-floating",
    match = { class = "blueman-manager" },
    size  = { "monitor_w*0.2755", "monitor_h*0.3194" },
    move  = { "monitor_w*0.7125", "monitor_h*0.6426" },
    float = true,
})

-- Zenity / GTK files dialog
hl.window_rule({
    name  = "gtk-files-dialog-floating",
    match = { class = "xdg-desktop-portal-gtk", title = "Files" },
    size  = { "monitor_w*0.3646", "monitor_h*0.3704" },
    move  = { "monitor_w*0.625", "monitor_h*0.5926" },
    float = true,
})

-- AB download manager
hl.window_rule({
    name  = "ab-download-manager-floating",
    match = { class = "com-abdownloadmanager-desktop-AppKt" },
    float = true,
})

-- Zenity devices dialog
-- File picker of the waybar share icon (right click, ~/.local/bin/localsend-send.sh --pick).
-- zenity 4 opens it through the portal, so the class is xdg-desktop-portal-gtk.
hl.window_rule({
    name  = "zenity-localsend-picker-floating",
    match = { class = "xdg-desktop-portal-gtk", title = "^Send with LocalSend$" },
    size  = { "monitor_w*0.4281", "monitor_h*0.5139" },
    move  = { "monitor_w*0.5682", "monitor_h*0.4509" },
    float = true,
    -- Instant, like its drop zone (DropZone.qml, layer rule localsend-drop-no-anim).
    no_anim = true,
})

hl.window_rule({
    name  = "zenity-devices-floating",
    match = { class = "zenity", title = "Devices" },
    size  = { "monitor_w*0.2604", "monitor_h*0.3704" },
    move  = { "monitor_w*0.7083", "monitor_h*0.5926" },
    float = true
})

-- Mailspring
hl.window_rule({
    name   = "mailspring-floating",
    match  = { class = "Mailspring" },
    size   = { 1884, 1026 },
    float  = true,
    center = true
})

-- LocalSend
hl.window_rule({
    name  = "localsend-main-floating",
    match = { class = "org.localsend.localsend_app", title = "LocalSend" },
    size  = { "monitor_w*0.2906", "monitor_h*0.5352" },
    move  = { "monitor_w*0.6979", "monitor_h*0.4278" },
    float = true
})

hl.window_rule({
    name  = "localsend-open-file-floating",
    match = { class = "localsend_app", title = "Open File" },
    size  = { "monitor_w*0.3807", "monitor_h*0.5352" },
    move  = { "monitor_w*0.625", "monitor_h*0.4278" },
    float = true
})

-- Zenity choose directory
hl.window_rule({
    name  = "gtk-choose-directory-floating",
    match = { class = "xdg-desktop-portal-gtk", title = "Choose Directory" },
    size  = { "monitor_w*0.3599", "monitor_h*0.4759" },
    move  = { "monitor_w*0.638", "monitor_h*0.4833" },
    float = true,
})

-- swayimg
hl.window_rule({
    name  = "swayimg-floating",
    match = { class = "swayimg" },
    float = true
})

-- Xournal++ bookmark menu
hl.window_rule({
    name  = "xournalpp bookmark - new",
    match = { class = "com.github.xournalpp.xournalpp", title = "Xournalpp - New bookmark" },
    move  = { "cursor_x-(window_w*0.5)", "cursor_y-(window_h*0.5)" },
    float = true
})

hl.window_rule({
    name  = "xournalpp bookmark - manager",
    match = { class = "com.github.xournalpp.xournalpp", title = "Xournalpp - Bookmarks Manager" },
    size  = { 477, 326 },
    move  = { "cursor_x-(window_w*0.2)", "cursor_y-(window_h*0.5)" },
    float = true
})

hl.window_rule({
    name  = "xournalpp bookmark - drawn",
    match = { class = "com.github.xournalpp.xournalpp", title = "Xournalpp - Drawn Bookmarks" },
    size  = { 760, 420 },
    move  = { "cursor_x-(window_w*0.2)", "cursor_y-(window_h*0.5)" },
    float = true
})
-- Update check fallback popup (foot, used only when notify-send fails)
hl.window_rule({
    name   = "update-check-popup-floating",
    match  = { class = "UpdateCheckPopup" },
    size   = { "monitor_w*0.50", "monitor_h*0.40" },
    float  = true,
    center = true,
})

-- Ignore maximize requests from floating windows.
hl.window_rule({
    name           = "suppress-maximize-floating",
    match          = { float = true },
    suppress_event = "maximize",
})

-- Fix some dragging issues with XWayland.
hl.window_rule({
    name     = "fix-xwayland-empty-class-title",
    match    = { xwayland = true, class = "^$", title = "^$" },
    no_focus = true,
})

-- HyprMode - Lid switch handling window
hl.window_rule({
    name    = "hyprmode-floating",
    match   = { class = "^(hyprmode)$" },
    float   = true,
    center  = true,
    size    = { 600, 530 },
    opacity = "0.95",
})

-- xdg-desktop-portal-gtk for browser download dialogs
hl.window_rule({
    name  = "gtk-portal-floating",
    match = { class = "xdg-desktop-portal-gtk" },
    float = true,
})

-- hyprland dialog
hl.window_rule({
    name  = "hyprland dialog",
    match = { class = "hyprland-dialog" },
    float = true,
    move  = { "monitor_w/2-window_w/2", "monitor_h-window_h*1.23" }
})
-- File Roller extraction popup
hl.window_rule({
    name  = "file-roller-floating",
    match = { class = "org.gnome.FileRoller" },
    float = true,
})

-- Thunar popups
hl.window_rule({
    name  = "thunar-confirm-replace-floating",
    match = { class = [[(?i)^thunar$]], title = "Confirm to replace files" },
    float = true,
})

hl.window_rule({
    name  = "thunar-file-operation-progress-floating",
    match = { class = [[(?i)^thunar$]], title = "File Operation Progress" },
    float = true,
})

hl.window_rule({
    name = "Thunar rename",
    match = {
        class = [[(?i)^thunar$]],
        title = [[^Rename ".*"$]],
    },
    float = true,
    move = {
        "cursor_x-(window_w*0.5)",
        "cursor_y-(window_h*0.5)",
    },
})

hl.window_rule({
    name = "Thunar create folder ",
    match = {
        class = [[(?i)^thunar$]],
        title = [[Create New Folder]],
    },
    float = true,
    move = {
        "cursor_x-(window_w*0.5)",
        "cursor_y-(window_h*0.5)",
    },
})

hl.window_rule({
    name = "Thunar create empty doc",
    match = {
        class = [[(?i)^thunar$]],
        title = [[New Empty File...]],
    },
    float = true,
    move = {
        "cursor_x-(window_w*0.5)",
        "cursor_y-(window_h*0.5)",
    },
})

-- Bitwarden extension popup
hl.window_rule({
    name  = "vivaldi-bitwarden-popups",
    match = { class = "vivaldi-stable", title = "Bitwarden - Vivaldi" },
    float = true,
})

-- vivaldi popup
hl.window_rule({
    name = "Vivaldi open file popup",
    match = {
        class = "vivaldi-stable",
        title = "Open File",
    },
    float = true,
    center = true
})
-- KeePassXC
hl.window_rule({
    name   = "Keepassxc",
    match  = {
        class = "org.keepassxc.KeePassXC",
        title = "negative:KeePassXC - Browser Access Request|Generate Password",
    },
    center = true,
    size   = { 1567, 929 },
    float  = true,
})

hl.window_rule({
    name  = "Keepassxc browser access request",
    match = {
        class = "org.keepassxc.KeePassXC",
        title = "KeePassXC - Browser Access Request",
    },
    float = true,
    move  = {
        "cursor_x-(window_w*0.5)",
        "cursor_y-(window_h*0.5)",
    }
})

hl.window_rule({
    name   = "Keepassxc generate password",
    match  = {
        class = "org.keepassxc.KeePassXC",
        title = "Generate Password",
    },
    float  = true,
    center = true
})

-- MPC-qt
hl.window_rule({
    name = "mpc-qt-workspace",
    match = { class = "io.github.mpc_qt.mpc-qt" },
    workspace = "10 silent",
})

-- copyq menu
hl.window_rule({
    name = "CopyQ menu",
    match = {
        class = "com.github.hluk.copyq",
        title = "CopyQ",
    },
    float = true,
    move = {
        "cursor_x-(window_w*0)",
        "cursor_y-(window_h*0)",
    },

})

-- peazip
hl.window_rule({
    name = "Peazip",
    match = {
        class = "peazip"
    },
    float = true
})

-- vscode stuffs
hl.window_rule({
    name = "VSCode - Open folder",
    match = {
        class = "code",
        title = "Open Folder"
    },
    float = true
})

hl.window_rule({
    name = "VSCode - Open file",
    match = {
        class = "code",
        title = "Open File"
    },
    float = true
})

-- Seahorse (keyring manager GUI)
hl.window_rule({
    name = "Seahorse GUI",
    match = {
        class = "org.gnome.seahorse.Application",
        title = "Passwords and Keys"
    },
    float = true,
    center = true
})

-- BetterBird
hl.window_rule({
    name = "BetterBird",
    match = { class = "eu.betterbird.Betterbird" },
    float = true,
    center = true,
    size = { 1906, 1033 }
})

-- Obsidian
hl.window_rule({
    name = "obsidian-workspace",
    match = { class = "md.obsidian.Obsidian" },
    workspace = "1 silent",
})

-- kde file picker
hl.window_rule({
    name = "kde-file-picker",
    match = {
        class = "org.freedesktop.impl.portal.desktop.kde",
    },
    float = true,
    size = { 1018, 622 },
    center = true
})

-- Zotero - New collection
hl.window_rule({
    name = "zotero-new-collection",
    match = {
        class = "Zotero",
        title = "New Collection"
    },
    size = { 430, 180 }
})

-- Ensure workspace 12 belongs to laptop monitor
hl.workspace_rule({
    workspace = "12",
    monitor = laptop_output,
})

-- MuJoCo: move to workspace 12 on the laptop monitor
hl.window_rule({
    name = "mujoco-laptop-workspace",
    match = {
        class = "Mujoco_class",
    },
    monitor = laptop_output,
    workspace = "12",
})

-- AI Limit Bar
hl.window_rule({
    name  = "ai-limit-bar-floating",
    match = {
        class = "__main__.py",
        title = "AI Limit Bar",
    },
    size  = { "monitor_w*0.2755", "monitor_h*0.5044" },
    move  = { "monitor_w*0.63", "monitor_h*0.45" },
    float = true,
})
