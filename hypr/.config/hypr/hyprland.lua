local mod      = "SUPER"
local terminal = "ghostty"
local menu     = "wofi --show drun"

-- Per-machine settings live in ~/.config/hypr/host.lua (stow package hostcfg/<host>, not shared).
-- It returns a table; every key is optional:
--   scale          monitor scale for all outputs (default 1)
--   laptop_output  internal panel name, e.g. "eDP-1"; enables the lid-switch logic (default: off)
--   lid_state      path of the ACPI lid state file (default /proc/acpi/button/lid/LID0/state)
--   brightness     panel brightness to set at login, e.g. "30%" (default: leave alone)
--   setup          function() run at the end for host-only binds / env / exec_cmd
local host = {}
do
  local path = os.getenv("HOME") .. "/.config/hypr/host.lua"
  local f = io.open(path, "r")
  if f then
    f:close()
    local ok, res = pcall(dofile, path)
    if ok and type(res) == "table" then
      host = res
    else
      hl.exec_cmd("notify-send -u critical 'Hyprland host.lua' " .. string.format("%q", tostring(res)))
    end
  end
end
local scale = host.scale or 1

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = scale })

-- Lid closed -> turn the laptop panel off so everything moves to the
-- external screen; lid open -> bring it back. Only disables eDP-1 when
-- another monitor is connected (logind ignores the lid while docked, so
-- the machine stays awake). Also applied at config load, so a reload or
-- login with the lid already shut doesn't re-light the panel.
local laptop = host.laptop_output
local function lid_closed()
  local f = io.open(host.lid_state or "/proc/acpi/button/lid/LID0/state", "r")
  if not f then return false end
  local s = f:read("*a"); f:close()
  return s:find("closed") ~= nil
end
local function has_external()
  for _, m in ipairs(hl.get_monitors() or {}) do
    if m.name ~= laptop then return true end
  end
  return false
end
-- Only re-enable the panel if we disabled it. Re-issuing the monitor rule on
-- every lid open forces a modeset (even with no external screen) and once left
-- the panel dark behind hyprlock.
local laptop_disabled = false
local function laptop_off()
  if has_external() then
    hl.monitor({ output = laptop, disabled = true })
    laptop_disabled = true
  end
end
local function laptop_on()
  if not laptop_disabled then return end
  laptop_disabled = false
  hl.monitor({ output = laptop, mode = "preferred", position = "auto", scale = scale })
end
if laptop then
  hl.bind("switch:on:Lid Switch",  laptop_off, { locked = true })
  hl.bind("switch:off:Lid Switch", laptop_on,  { locked = true })
  if lid_closed() then laptop_off() end
end

hl.config({
  input = {
    kb_layout    = "us,gr",
    kb_options   = "grp:alt_shift_toggle,grp:win_space_toggle",
    follow_mouse = 1,
    touchpad = {
      natural_scroll = true,
      tap_to_click   = true,
    },
  },

  general = {
    gaps_in     = 5,
    gaps_out    = 10,
    border_size = 2,
    col = {
      -- solid orange for the focused window (transopt.io brand accent), dim for the rest
      active_border   = "rgba(ff7a3dcc)", -- theme:orange
      inactive_border = "rgba(23485280)", -- theme:surface1
    },
    layout = "dwindle",
  },

  decoration = {
    rounding = 10,
    rounding_power = 2,
    blur = { enabled = true, size = 6, passes = 2, vibrancy = 0.17 },
    shadow = {
      enabled      = true,
      range        = 18,
      render_power = 3,
      color        = "rgba(11111bee)",
    },
  },

  -- force_split = 2: new windows always land to the right of (or below) the focused one,
  -- instead of depending on which side of it the cursor is on.
  dwindle = { force_split = 2, preserve_split = true },

  -- a lone window is shrunk to this aspect ratio and centered (moved from dwindle in 0.57)
  layout = { single_window_aspect_ratio = { 16, 9 } },

  animations = { enabled = true },

  misc = { disable_hyprland_logo = true },

  -- XWayland apps (Steam, VLC) render at 1x instead of being upscaled to 1.25 (blurry).
  -- Steam scales its own UI instead via STEAM_FORCE_DESKTOPUI_SCALING (modules/extras.nix).
  xwayland = { force_zero_scaling = true },
})

-- smooth, short animations
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},   {0.32, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0},   {0.1, 1}  } })
hl.animation({ leaf = "windows",       enabled = true, speed = 2,   bezier = "easeOutQuint", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.5, bezier = "quick",        style = "popin 90%" })
hl.animation({ leaf = "fade",          enabled = true, speed = 1.5, bezier = "quick" })
hl.animation({ leaf = "border",        enabled = true, speed = 3,   bezier = "easeOutQuint" })
hl.animation({ leaf = "layers",        enabled = true, speed = 2,   bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2,   bezier = "easeOutQuint", style = "slide" })

-- frosted glass behind the (translucent) top bar
hl.layer_rule({
  name  = "waybar-blur",
  match = { namespace = "^waybar$" },
  blur  = true,
  ignore_alpha = 0.2,
})

-- the ChatGPT app (XWayland) maximizes itself on launch; ignore that request
hl.window_rule({
  name  = "chatgpt-no-maximize",
  match = { class = "^Chatgpt$" },
  suppress_event = "maximize",
})

-- launch / session
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + D",      hl.dsp.exec_cmd(menu))
hl.bind(mod .. " + E",      hl.dsp.exec_cmd("dolphin"))
hl.bind(mod .. " + Escape", hl.dsp.exec_cmd("hyprlock"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exec_cmd("uwsm stop"))

-- window management
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
-- flip the focused pair between side-by-side and stacked
hl.bind(mod .. " + J", hl.dsp.layout("togglesplit"))

-- focus with arrows
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- swap with neighbour (mod+SHIFT+arrows) / move within layout, across monitors (mod+CTRL+arrows)
for _, dir in ipairs({ "left", "right", "up", "down" }) do
  hl.bind(mod .. " + SHIFT + " .. dir, hl.dsp.window.swap({ direction = dir }))
  hl.bind(mod .. " + CTRL + "  .. dir, hl.dsp.window.move({ direction = dir }))
end

-- resize active window (mod+ALT+arrows or mod+ALT+h/j/k/l); hold to repeat
local resize_step = 40
for key, v in pairs({
  left  = { -resize_step, 0 }, h = { -resize_step, 0 },
  right = {  resize_step, 0 }, l = {  resize_step, 0 },
  up    = { 0, -resize_step }, k = { 0, -resize_step },
  down  = { 0,  resize_step }, j = { 0,  resize_step },
}) do
  hl.bind(mod .. " + ALT + " .. key,
    hl.dsp.window.resize({ x = v[1], y = v[2], relative = true }),
    { repeating = true })
end

-- screenshots (hyprshot; saves to ~/Pictures/Screenshots and copies to clipboard)
hl.bind("Print",              hl.dsp.exec_cmd("hyprshot -m region"))
hl.bind("SHIFT + Print",      hl.dsp.exec_cmd("hyprshot -m window"))
hl.bind("CTRL + Print",       hl.dsp.exec_cmd("hyprshot -m output"))
-- region -> clipboard only, no file
hl.bind(mod .. " + Print",    hl.dsp.exec_cmd("hyprshot -m region --clipboard-only"))
-- region -> swappy annotation (previous behaviour)
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("hyprshot -m region --raw | swappy -f -"))

-- clipboard history
hl.bind(mod .. " + SHIFT + V", hl.dsp.exec_cmd("cliphist list | wofi --dmenu | cliphist decode | wl-copy"))

-- mod+1..9 switch workspace, mod+SHIFT+1..9 move window there
-- mod+CTRL+N moves the window there AND follows it. 0 is workspace 10.
for i = 1, 10 do
  local key = i % 10
  hl.bind(mod .. " + " .. key,          hl.dsp.focus({ workspace = i }))
  hl.bind(mod .. " + SHIFT + " .. key,  hl.dsp.window.move({ workspace = i }))
  hl.bind(mod .. " + CTRL + " .. key,   hl.dsp.window.move({ workspace = i, follow = true }))
end

-- close the gaps: renumber non-empty workspaces to 1..n (empty ones end up last)
hl.bind(mod .. " + SHIFT + C", hl.dsp.exec_cmd("compact-workspaces"))

-- vim-style workspace nav: mod+SHIFT+H/L = previous/next existing, J = first, K = last
-- (also: mod+. / mod+, , mod+Tab, mod+SHIFT+Tab, mod+scroll for next/previous)
hl.bind(mod .. " + SHIFT + L",    hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + SHIFT + H",    hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + SHIFT + J",    hl.dsp.exec_cmd([[sh -c 'hyprctl dispatch "hl.dsp.focus({ workspace = $(hyprctl workspaces -j | jq "[.[].id | select(. > 0)] | min") })"']]))
hl.bind(mod .. " + SHIFT + K",    hl.dsp.exec_cmd([[sh -c 'hyprctl dispatch "hl.dsp.focus({ workspace = $(hyprctl workspaces -j | jq "[.[].id] | max") })"']]))
hl.bind(mod .. " + Tab",          hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + SHIFT + Tab",  hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + period",       hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + comma",        hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + mouse_down",   hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",     hl.dsp.focus({ workspace = "e-1" }))

-- volume / brightness via SwayOSD, which also shows the on-screen popup
-- (repeat while held, work on lock screen)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume raise --max-volume 100"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("swayosd-client --output-volume lower"),              { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("swayosd-client --brightness raise"),                { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("swayosd-client --brightness lower"),                { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- move / resize with mouse
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- autostart
hl.on("hyprland.start", function()
  hl.exec_cmd("wl-paste --watch cliphist store")
  if host.brightness then hl.exec_cmd("brightnessctl set " .. host.brightness) end
end)

if host.setup then host.setup() end

