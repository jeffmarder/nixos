hl.on("hyprland.start", function()
    hl.exec_cmd("swaybg -m fill -i " .. wallpaper)
end)

hl.config({
    general = {
        layout = "dwindle", gaps_in = 4, gaps_out = 9, border_size = 2,
        resize_on_border = true,
        col = {
            active_border = { colors = { "rgb(bd93f9)", "rgb(8be9fd)" }, angle = 45 },
            inactive_border = "rgba(44475a99)",
        },
    },
    dwindle = { preserve_split = true },
    decoration = {
        rounding = 12,
        shadow = { enabled = true, range = 16, render_power = 3, color = 0x880d0d18 },
        blur = { enabled = true, size = 5, passes = 2 },
    },
    misc = { disable_hyprland_logo = true },
})

hl.curve("swift", { type = "bezier", points = { {0.16, 1}, {0.3, 1} } })
hl.animation({ leaf = "global", enabled = true, speed = 2, bezier = "swift" })
hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "swift", style = "popin 94%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "swift", style = "slide" })

local run = hl.dsp.exec_cmd
local window = hl.dsp.window
hl.bind("SUPER + Return", run(terminal))
hl.bind("SUPER + Space", run("fuzzel"))
hl.bind("SUPER + B", run(browser))
hl.bind("SUPER + E", run("dolphin"))
hl.bind("SUPER + Q", window.close())
hl.bind("SUPER + F", window.fullscreen())
hl.bind("SUPER + V", window.float({ action = "toggle" }))
hl.bind("SUPER + S", hl.dsp.workspace.toggle_special("scratch"))
hl.bind("SUPER + SHIFT + S", window.move({ workspace = "special:scratch" }))
hl.bind("SUPER + Escape", run("loginctl lock-session"))
hl.bind("SUPER + SHIFT + Escape", hl.dsp.exit())
hl.bind("Print", run([[area=$(slurp) && grim -g "$area" - | wl-copy --type image/png]]))
hl.bind("SUPER + mouse:272", window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", window.resize(), { mouse = true })

for key, direction in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    hl.bind("SUPER + " .. key, hl.dsp.focus({ direction = direction }))
    hl.bind("SUPER + SHIFT + " .. key, window.move({ direction = direction }))
end
for i = 1, 10 do
    hl.bind("SUPER + " .. i % 10, hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + SHIFT + " .. i % 10, window.move({ workspace = i }))
end

hl.bind("XF86AudioRaiseVolume", run("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true })
hl.bind("XF86AudioLowerVolume", run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true })
hl.bind("XF86AudioMute", run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
hl.bind("XF86AudioMicMute", run("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
hl.bind("XF86AudioPlay", run("playerctl play-pause"))
hl.bind("XF86AudioNext", run("playerctl next"))
hl.bind("XF86AudioPrev", run("playerctl previous"))
