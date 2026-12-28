-- Opensky: shortcuts and window rules.
-- Copied from the app's packaging/omarchy/opensky.lua, in this config's style.
-- SUPER + B opens the bar. It also starts the app when it is not running.
hl.bind("SUPER + B", hl.dsp.exec_cmd("opensky"))
hl.bind("SUPER + ALT + ESCAPE", hl.dsp.exec_cmd("opensky --stop"))

hl.window_rule({
    name = "opensky-bar",
    match = { title = "^Opensky$" },
    float = true,
    pin = true,
    move = { "monitor_w * 0.5 - window_w * 0.5", 40 },
})
hl.window_rule({
    name = "opensky-annotations",
    match = { title = "^Opensky Overlay$" },
    float = true,
    no_focus = true,
    no_initial_focus = true,
    move = { 0, 0 },
    size = { "monitor_w", "monitor_h" },
})
-- They have a round edge of their own, and blur would cover the whole screen.
hl.window_rule({
    name = "opensky-plain",
    match = { title = "^Opensky( Overlay)?$" },
    border_size = 0,
    no_shadow = true,
    no_blur = true,
})
