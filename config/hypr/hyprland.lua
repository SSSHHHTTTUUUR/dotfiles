------------------
---- MONITORS ----
------------------

-- Rendered from profiles/default.env, then profiles/host.env if it exists.
@monitors@

hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})


---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = @terminal@
local fileManager = @file_manager@
local menu        = @launcher@
local browser     = @browser@
local social      = @messenger@


-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    hl.exec_cmd("waybar")
    hl.exec_cmd("awww-daemon")

    -- Supervised user units installed by this repo, plus hyprpolkitagent's own.
    -- Their ConditionEnvironment=WAYLAND_DISPLAY is checked against the user
    -- manager's environment, which Hyprland fills asynchronously: import it
    -- first, in the same shell, or a unit can be skipped without a word.
    -- The clipboard history does not outlive a session.
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE; "
        .. "cliphist wipe; "
        .. "systemctl --user start hyprpolkitagent hypridle cliphist-text cliphist-image")

    -- Put the panel on the refresh rate that matches the current power source.
    -- A udev rule handles every later charger change; this covers starting the
    -- session on battery, when no uevent is coming. display-power-mode is
    -- installed by this repo; without it this line does nothing.
    hl.exec_cmd("display-power-mode")
end)

-- graphical-session.target is never reached here, so PartOf= does not stop
-- the units with the session; without this they would outlive it, pointing
-- at a dead WAYLAND_DISPLAY.
hl.on("hyprland.shutdown", function()
    hl.exec_cmd("systemctl --user stop hypridle cliphist-text cliphist-image hyprpolkitagent")
end)

-- A reload re-applies the internal panel's mode above, its top rate even on
-- battery; put the power-source rate back.
hl.on("config.reloaded", function()
    hl.exec_cmd("display-power-mode")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "@cursor_size@")
hl.env("HYPRCURSOR_SIZE", "@cursor_size@")
hl.env("XCURSOR_THEME", "@cursor_theme@")
hl.env("HYPRCURSOR_THEME", "@cursor_theme@")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
hl.env("QT_STYLE_OVERRIDE", "kvantum")


-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in     = 2,
        gaps_out    = 0,
        border_size = 2,

        col = {
            active_border   = "rgba(@base0D@80)",
            inactive_border = "rgba(00000000)",
        },

        resize_on_border = true,
        allow_tearing    = false,

        layout = "dwindle",
    },

    decoration = {
        rounding       = 8,
        rounding_power = 2,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        -- Blur defaults to on and is the one decoration that costs GPU time on
        -- every frame that touches a translucent surface, idle or not.  Nothing
        -- here is translucent (both opacities are 1.0), so it was buying
        -- nothing.
        blur = {
            enabled = false,
        },

        shadow = {
            enabled      = false,
            range        = 2,
            render_power = 3,
            color        = "rgba(@base00@99)",
        },
    },

    animations = {
        enabled = true,
    },
})

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1.0}  } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })

hl.config({
    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },
})


----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo   = true,

        -- 2 = adaptive sync for fullscreen windows only.  Kept as-is: this
        -- panel does not advertise adaptive sync at all (no `vrr_capable` on
        -- its DRM connector), so the setting is inert for the laptop display and only
        -- ever applies to an external monitor, which is on mains power anyway.
        vrr                     = 2,
    },

    -- VFR -- stop redrawing a screen whose contents have not changed -- is the
    -- single most valuable idle-power setting Hyprland has, and it is on by
    -- default.  It lives under `debug` since it was moved out of `misc`, whose
    -- `vfr` key no longer exists; stated here so a future config edit does not
    -- quietly resurrect the old key and assume it took effect.
    debug = {
        vfr = true,
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        -- profiles: KB_LAYOUT and KB_OPTIONS.
        kb_layout  = @kb_layout@,
        kb_options = @kb_options@,

        follow_mouse = 1,

        sensitivity = 0.1,

        touchpad = {
            natural_scroll = true,
            scroll_factor  = 0.2,
        },
    },
})

-- Touchpad: the built-in swipe, which slides the workspaces with the fingers.
-- use_r makes it page by number, creating the next one (3 -> 4 -> 5) instead
-- of jumping between occupied workspaces. It cannot wrap from the first
-- workspace to the last: UnifiedWorkspaceSwipeGesture refuses a left
-- neighbour with a higher id. A Lua-function gesture could wrap, but it only
-- fires when the fingers lift, with no slide.
hl.config({
    gestures = {
        workspace_swipe_use_r = true,
    },
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Waybar's wheel over the workspaces (`hyprctl dispatch 'workspace_step(1)'`,
-- a global on purpose): the same numbering, and back from the first workspace
-- of this monitor wraps to its last occupied one.
local function workspace_target(step)
    local current = hl.get_active_workspace()
    if not current then
        return step > 0 and "r+1" or "r-1"
    end
    if step > 0 then
        return "r+1"
    end

    local monitor = current.monitor and current.monitor.name
    local taken = {} -- ids living on other monitors; `r` skips them
    local highest = current.id
    for _, ws in ipairs(hl.get_workspaces()) do
        local here = ws.monitor and ws.monitor.name == monitor
        if ws.id > 0 and not here then
            taken[ws.id] = true
        elseif ws.id > highest and not ws.is_empty then
            highest = ws.id
        end
    end

    for id = current.id - 1, 1, -1 do
        if not taken[id] then
            return "r-1"
        end
    end
    return highest
end

function workspace_step(step)
    return hl.dsp.focus({ workspace = workspace_target(step) })
end


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER"

hl.bind(mainMod .. " + Q",         hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + B",         hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + T",         hl.dsp.exec_cmd(social))
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + C",         hl.dsp.window.close())
hl.bind(mainMod .. " + E",         hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R",         hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd("wlogout"))
hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J",         hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + K",         hl.dsp.layout("swapsplit"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("hyprshot --freeze --clipboard-only -m region"))
hl.bind(mainMod .. " + CTRL + SHIFT + S", hl.dsp.exec_cmd("hyprshot --freeze --raw -m region | satty --filename - --fullscreen current-screen"))
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("hyprpicker -a"))

-- Hyprlang `fullscreen, 1` is the maximized/non-covering mode, `fullscreen, 0`
-- the real one. Keep that mapping rather than the more obvious key/name pairing.
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ mode = "maximized",  action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))

hl.bind(mainMod .. " + V", hl.dsp.exec_cmd('"$HOME/.local/bin/cliphist-wofi"'))

hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- SUPER + 1..9,0 -> workspaces 1..10, with SHIFT to move the active window there.
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0

    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + D",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.window.move({ workspace = "special:magic" }))

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"))
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 10%-"))
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl s +10%"))

-- `locked` (Hyprlang's `bindl`): media keys keep working on the lock screen.
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Lid switch binds, rendered from LID_SWITCH_BINDS.
@lid_switch_binds@


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({ match = { class = "^(pavucontrol)$" },           float = true })
hl.window_rule({ match = { class = "^(nm-connection-editor)$" },  float = true })
hl.window_rule({ match = { class = "^(blueman-manager)$" },       float = true })
-- Thunar's class is `Thunar`; matching is case-sensitive.
hl.window_rule({ match = { class = "^([Tt]hunar|org.xfce.thunar)$" }, float = true })

-- Thunar never tiles: the rule above only sets the initial state, so any later
-- switch to tiled (toggle bind, hyprctl, the app itself) is floated straight back.
hl.on("window.update_rules", function(w)
    if w and not w.floating and (w.class == "Thunar" or w.class == "thunar" or w.class == "org.xfce.thunar") then
        hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
    end
end)
hl.window_rule({ match = { class = "^(firefox)$", title = "^(.*Opening.*)$" }, no_initial_focus = true })


-- EXTRA_CONFIG from the host profile.
@extra_config@
