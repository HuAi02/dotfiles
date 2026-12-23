-- Monitors (migrated from main.conf)
-- See https://wiki.hypr.land/configuring/core/monitors/

-- Both
hl.monitor({
	output = "eDP-1",
	mode = "1920x1080@144",
	position = "1920x0",
	scale = 1,
})
hl.monitor({
	output = "HDMI-A-2",
	mode = "1920x1080@200",
	position = "0x0",
	scale = 1,
})

-- Workspace-to-monitor assignments (Both mode)
-- Monitor 1 (HDMI-A-2): workspaces 1-5
-- Monitor 2 (eDP-1):   workspaces 6-10
for _, ws in ipairs({ 1, 2, 3, 4, 5 }) do
	hl.workspace_rule({ workspace = tostring(ws), monitor = "HDMI-A-2" })
end
for _, ws in ipairs({ 6, 7, 8, 9, 10 }) do
	hl.workspace_rule({ workspace = tostring(ws), monitor = "eDP-1" })
end
hl.workspace_rule({ workspace = "1", monitor = "HDMI-A-2", default = true })
hl.workspace_rule({ workspace = "6", monitor = "eDP-1", default = true })

-- Laptop monitor only
-- hl.monitor({ output = "HDMI-A-2", disabled = true })
-- hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1.33 })

-- External monitor only
-- hl.monitor({ output = "HDMI-A-2", mode = "1920x1080@200", position = "0x0", scale = 1 })
-- hl.monitor({ output = "eDP-1", disabled = true })

hl.config({
	xwayland = {
		force_zero_scaling = true,
	},
})
