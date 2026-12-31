class_name G_view
## Grafikstufen je Viewport; bei mehreren Spielern wird automatisch gespart.
static func apply(v: Viewport, n: int) -> void:
	var q: int = G.quality
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q] if n <= 2 else (Viewport.MSAA_2X if q == 3 else Viewport.MSAA_DISABLED)
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	v.use_hdr_2d = false
	v.mesh_lod_threshold = [4.0, 2.0, 1.0, .7][q] * (1.0 if n == 1 else 1.6)
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q < 2 else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = [.6, .8, 1.0, 1.0][q]
	v.positional_shadow_atlas_size = 2048
	v.use_debanding = true
