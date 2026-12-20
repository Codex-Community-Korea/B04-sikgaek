shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, world_vertex_coords;

// Draw only the expanded backfaces. The normal skinned mesh and foreground
// terrain keep their depth, so the line cannot reveal a deer through a rock.
uniform vec4 rim_color : source_color = vec4(1.0, 0.475, 0.408, 1.0);
uniform float rim_opacity : hint_range(0.0,1.0) = 0.84;
uniform float width_m : hint_range(0.0,0.035) = 0.018;

void vertex() {
	VERTEX += normalize(NORMAL) * width_m;
}
void fragment() {
	ALBEDO = rim_color.rgb;
	ALPHA = rim_opacity;
}
