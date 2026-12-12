extends Node
## Applies graphics, camera, and performance settings to the Godot 4 Mobile rendering pipeline.

signal settings_changed

const PRESETS := {
	0: {"shadows": 0, "anti_aliasing": 0, "render_distance": 0, "fog_quality": 0, "texture_quality": 0, "target_fps": 30}, # Low
	1: {"shadows": 1, "anti_aliasing": 1, "render_distance": 1, "fog_quality": 1, "texture_quality": 1, "target_fps": 60}, # Medium
	2: {"shadows": 2, "anti_aliasing": 1, "render_distance": 2, "fog_quality": 2, "texture_quality": 2, "target_fps": 60}, # High
	3: {"shadows": 3, "anti_aliasing": 2, "render_distance": 2, "fog_quality": 2, "texture_quality": 2, "target_fps": 60}, # Ultra
}

const SHADOW_ATLAS_SIZES := [512, 1024, 2048, 4096]
const RENDER_FAR_DISTANCES := [160.0, 240.0, 360.0]


func _ready() -> void:
	apply_all()


func apply_preset(preset_idx: int) -> void:
	var g := SaveManager.graphics_settings
	g["preset"] = clampi(preset_idx, 0, 3)
	if PRESETS.has(g["preset"]):
		var p: Dictionary = PRESETS[g["preset"]]
		for k in p.keys():
			g[k] = p[k]
	SaveManager.save_all()
	apply_all()


func apply_all() -> void:
	var g := SaveManager.graphics_settings
	var root_vp := get_viewport()

	# Target FPS
	Engine.max_fps = int(g.get("target_fps", 60))

	# MSAA 3D & 3D scale (keep native 1.0 scale on Mobile/Vulkan to avoid driver artifacts)
	var aa := int(g.get("anti_aliasing", 1))
	if root_vp:
		if OS.get_name() == "Android":
			root_vp.msaa_3d = Viewport.MSAA_DISABLED
			root_vp.scaling_3d_scale = 1.0
		else:
			match aa:
				0:
					root_vp.msaa_3d = Viewport.MSAA_DISABLED
				1:
					root_vp.msaa_3d = Viewport.MSAA_2X
				_:
					root_vp.msaa_3d = Viewport.MSAA_4X
			root_vp.scaling_3d_scale = 0.85 if int(g.get("texture_quality", 1)) == 0 else (0.95 if int(g.get("texture_quality", 1)) == 1 else 1.0)
		var tex_q := int(g.get("texture_quality", 1))
		match tex_q:
			0:
				root_vp.mesh_lod_threshold = 2.5
			1:
				root_vp.mesh_lod_threshold = 1.2
			_:
				root_vp.mesh_lod_threshold = 0.6

	# Directional Shadow Atlas & Quality
	var sh := clampi(int(g.get("shadows", 2)), 0, 3)
	var atlas_sz: int = SHADOW_ATLAS_SIZES[sh]
	RenderingServer.directional_shadow_atlas_set_size(atlas_sz, true)
	if sh <= 1:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	elif sh == 2:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	else:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)

	settings_changed.emit()


func get_render_distance() -> float:
	var idx := clampi(int(SaveManager.graphics_settings.get("render_distance", 1)), 0, 2)
	return RENDER_FAR_DISTANCES[idx]


func get_camera_sensitivity() -> float:
	return float(SaveManager.graphics_settings.get("camera_sensitivity", 1.0))


func are_motion_effects_enabled() -> bool:
	return bool(SaveManager.graphics_settings.get("motion_effects", true))


func get_shadow_level() -> int:
	return clampi(int(SaveManager.graphics_settings.get("shadows", 2)), 0, 3)


func get_fog_quality() -> int:
	return clampi(int(SaveManager.graphics_settings.get("fog_quality", 1)), 0, 2)


func is_night_mode() -> bool:
	return bool(SaveManager.gameplay_settings.get("is_night_mode", false))


func set_night_mode(enabled: bool) -> void:
	SaveManager.gameplay_settings["is_night_mode"] = enabled
	SaveManager.save_all()
	settings_changed.emit()

