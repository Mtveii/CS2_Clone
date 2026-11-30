shader_type spatial;
render_mode cull_back;

// Gutter protects sampling inside one mip level. Mips are built per-cell,
// so high levels never mix colours of neighbouring palette cells.
uniform sampler2D atlas : source_color, repeat_disable, filter_nearest_mipmap_anisotropic;
uniform float tile_size_m = 0.8;
uniform float atlas_size = 288.0;
uniform float cell_span = 0.05555556;
uniform float blend_power = 6.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_color;
varying vec2 v_cell;

vec2 cell_uv(vec2 projected, vec2 cell_origin, float rotation) {
	vec2 f = fract(projected);
	if (rotation > 2.5) {
		f = vec2(1.0 - f.y, f.x);
	} else if (rotation > 1.5) {
		f = 1.0 - f;
	} else if (rotation > 0.5) {
		f = vec2(f.y, 1.0 - f.x);
	}
	vec2 inset = vec2(0.5 / atlas_size);
	return cell_origin + inset + f * (cell_span - 2.0 * inset);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
	v_cell = UV2;
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 w = pow(abs(n), vec3(blend_power));
	w /= max(w.x + w.y + w.z, 0.0001);

	vec3 tile = floor(v_world_pos / tile_size_m);
	float h = fract(sin(dot(tile, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float rot = floor(h * 4.0);

	vec2 px = vec2(v_world_pos.z, v_world_pos.y) / tile_size_m;
	vec2 py = vec2(v_world_pos.x, v_world_pos.z) / tile_size_m;
	vec2 pz = vec2(v_world_pos.x, v_world_pos.y) / tile_size_m;

	vec3 c = vec3(0.0);
	if (w.x > 0.001) c += texture(atlas, cell_uv(px, v_cell, rot)).rgb * w.x;
	if (w.y > 0.001) c += texture(atlas, cell_uv(py, v_cell, rot)).rgb * w.y;
	if (w.z > 0.001) c += texture(atlas, cell_uv(pz, v_cell, rot)).rgb * w.z;

	ALBEDO = c * v_color.rgb;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	ALPHA = 1.0;
}
