-- Look and feel (migrated from appearance.conf)
-- See https://wiki.hypr.land/configuring/core/config-options/

	local col = {
		active_border = { colors = { "rgb(3a3a4a)", "rgb(5a5a7a)" }, angle = 45 },
		inactive_border = "rgb(000000)",
		nogroup_border = "rgb(ffffff)",
		nogroup_border_active = "rgb(ffffff)",
	}
	local glow_color = "rgba(5a5a7a3d)"
	local glow_inactive = "rgba(00000000)"
	local ok, themed = pcall(dofile, os.getenv("HOME") .. "/.cache/wallpaper-theme/hypr-colors.lua")
	if ok and type(themed) == "table" then
		col = {
			active_border = { colors = themed.active, angle = 45 },
			inactive_border = themed.inactive,
			nogroup_border = themed.nogroup or col.nogroup_border,
			nogroup_border_active = themed.nogroup_active or col.nogroup_border_active,
		}
		glow_color = themed.glow or glow_color
		glow_inactive = themed.glow_inactive or glow_inactive
	end

hl.config({
	general = {
		gaps_in = 0,
		gaps_out = 0,

		col = col,
		border_size = 2,

		resize_on_border = true,
		allow_tearing = false,

		layout = "dwindle",
	},

	decoration = {
		rounding = 8,
		rounding_power = 2.4,
		dim_inactive = true,
		dim_strength = 0.12,

		active_opacity = 0.95,
		inactive_opacity = 0.9,
		fullscreen_opacity = 1.0,

		shadow = {
			enabled = true,
			range = 14,
			render_power = 3,
			color = "rgba(00000066)",
		},

		blur = {
			enabled = true,
			size = 5,
			passes = 2,
			noise = 0,
			contrast = 0.95,
			brightness = 1.0,
			vibrancy = 0.22,
			vibrancy_darkness = 0.25,
			ignore_opacity = true,
			popups = true,
		},

		glow = {
			enabled = true,
			range = 10,
			render_power = 4,
			color = glow_color,
			color_inactive = glow_inactive,
		},
	},
})

-- Custom animations
-- NOTE: hl.animation() only accepts known tree leaves (no custom names).
-- Layer style overrides live in the layer_rule; speed/curve come from here.
-- 100ms (speed=1) snappy pop for layer surfaces (walker, notifications, waybar).
-- hl.animation({
-- 	leaf = "layersIn",
-- 	enabled = true,
-- 	speed = 1,
-- 	type = "bezier",
-- 	style = "popin 88%",
-- })
--
-- hl.animation({
-- 	leaf = "layersOut",
-- 	enabled = true,
-- 	speed = 1,
-- 	bezier = "smooth",
-- 	style = "fade",
-- })

-- Layer rules (were top-level `layerrule` lines)
-- See https://wiki.hypr.land/configuring/core/rules/layer-rules/
hl.layer_rule({ match = { namespace = "selection" }, blur = false })
hl.layer_rule({ match = { namespace = "float" }, blur = true })
hl.layer_rule({ match = { namespace = "logout_dialog" }, blur = true })
hl.layer_rule({ match = { namespace = "notifications" }, blur = true, ignore_alpha = 0.2, animation = "slide down" })
-- The wallpaper selector gets its blur from a separate static layer
-- (namespace "wallpaper-blur") so the blur fades in instead of sliding
-- with the rofi surface.
hl.layer_rule({ match = { namespace = "rofi" }, blur = false, animation = "slide left", dim_around = true })
hl.layer_rule({ match = { namespace = "wallpaper-blur" }, blur = true, animation = "fade" })
hl.layer_rule({ match = { namespace = "walker" }, animation = "popin 88%", dim_around = true }) -- walker
hl.layer_rule({ match = { namespace = "walker-blur" }, blur = true, animation = "fade" })

hl.config({
	animations = {
		enabled = true,
	},
})

hl.curve("overshot", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.1 } } })
hl.curve("easeInOutSine", { type = "bezier", points = { { 0.37, 0 }, { 0.63, 1 } } })
hl.curve("smooth", { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1.0 } } })

hl.animation({ leaf = "windows", enabled = true, speed = 4, bezier = "smooth", style = "slidevert" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "smooth", style = "slidevert" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, bezier = "overshot", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "smooth", style = "popin 92%" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "smooth", style = "slidefadevert 15%" })
hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 3, bezier = "smooth", style = "slidefadevert 15%" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 3, bezier = "smooth", style = "slidefadevert 15%" })
hl.animation({ leaf = "border", enabled = true, speed = 8, bezier = "smooth" })
hl.animation({ leaf = "borderangle", enabled = false, speed = 20, bezier = "easeInOutSine", style = "loop" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3, bezier = "smooth", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 3, bezier = "smooth", style = "fade" })

hl.config({
	dwindle = {
		force_split = 0,
		preserve_split = true,
	},
})

hl.config({
	master = {
		new_status = "master",
	},
})

hl.config({
	misc = {
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
		animate_manual_resizes = true,
		animate_mouse_windowdragging = true,
	},
})
