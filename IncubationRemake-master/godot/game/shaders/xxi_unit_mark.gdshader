// `--xxi-units` (XxiUnits, sprint 26): a 1997 body's overlay. It draws
// nothing (adds black at zero alpha) and marks the body's pixels in the
// stencil buffer with XxiUnits.STENCIL_MARK, so the hall's ambient occlusion
// pass and the contact shadows leave the figure alone. Drawn first of the
// transparent pass (XxiUnits.PRIORITY_MARK), before both.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 64;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
