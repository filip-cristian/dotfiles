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

-- The bar is one window that is shown again and again, so it keeps the
-- workspace where it first appeared, and pinning it means focusing it from
-- another workspace pulls that one forward. That looked like Opensky sending
-- you back to workspace 1 and pausing. Put the bar on the workspace you are
-- on every time it opens, so it always appears where you are.
hl.on("window.open", function(window)
    if not window or window.class ~= "opensky" then return end
    if window.title ~= "Opensky" then return end
    local active = hl.get_active_workspace()
    if not active then return end
    if window.workspace and window.workspace.id == active.id then return end
    hl.dispatch(hl.dsp.window.move({ workspace = active.id, window = window }))
end)
