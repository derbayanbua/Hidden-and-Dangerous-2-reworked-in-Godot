// Castle: Hofboden mit weichen Übergängen. Vertexfarbe = Anteile (r Gras, g Fels, b Grabensohle, a Kiesel, Rest Hang).
// Ground blend by vertex colour; replaces one material per 2 m cell (saw-tooth borders).
shader_type spatial;

uniform sampler2D grass_alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D grass_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D rock_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ditch_alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D ditch_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pebble_alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D pebble_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 grass_col : source_color = vec4(1.0);
uniform vec4 slope_col : source_color = vec4(1.0);
uniform vec4 rock_col : source_color = vec4(1.0);
uniform vec4 ditch_col : source_color = vec4(1.0);
uniform vec4 pebble_col : source_color = vec4(1.0);
uniform vec4 scales = vec4(0.2, 0.18, 0.2, 0.83);   // Kacheln je Meter: Gras, Fels, Graben, Kiesel

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.6, 0.1));
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 ug = wp.xz * scales.x;
	vec2 ud = wp.xz * scales.z;
	vec2 up = wp.xz * scales.w;
	vec3 grass = texture(grass_alb, ug).rgb;
	vec3 ditch = texture(ditch_alb, ud).rgb * ditch_col.rgb;
	vec3 pebble = texture(pebble_alb, up).rgb * pebble_col.rgb;
	vec3 tw = pow(abs(n), vec3(4.0));
	tw /= tw.x + tw.y + tw.z;
	vec3 rp = wp * scales.y;
	vec3 rock = (texture(rock_alb, rp.zy).rgb * tw.x + texture(rock_alb, rp.xz).rgb * tw.y + texture(rock_alb, rp.xy).rgb * tw.z) * rock_col.rgb;

	// Rand zusätzlich mit grobem Texturrauschen verschieben, Steine ragen aus dem Gras (Helligkeit als Höhe)
	float wob = texture(grass_alb, wp.xz * 0.043).g - texture(grass_alb, wp.zx * 0.031 + 0.37).g;
	vec4 w = COLOR;
	float ws = max(0.0, 1.0 - w.r - w.g - w.b - w.a);
	w += w * (1.0 - w) * wob * 2.5;
	w.r *= 0.6 + lum(grass);
	ws *= 0.6 + lum(grass) * 0.9;
	w.g *= 0.6 + lum(rock);
	w.b *= 0.6 + lum(ditch);
	w.a *= 0.6 + lum(pebble);
	w = pow(max(w, vec4(0.0)), vec4(3.0));
	ws = pow(ws, 3.0);
	float sum = w.r + w.g + w.b + w.a + ws + 1e-5;
	w /= sum;
	ws /= sum;

	ALBEDO = grass * (grass_col.rgb * w.r + slope_col.rgb * ws) + rock * w.g + ditch * w.b + pebble * w.a;
	vec2 flat_n = (texture(grass_nrm, ug).xy * 2.0 - 1.0) * (w.r + ws) + (texture(ditch_nrm, ud).xy * 2.0 - 1.0) * w.b
		+ (texture(pebble_nrm, up).xy * 2.0 - 1.0) * w.a + (texture(rock_nrm, rp.xz).xy * 2.0 - 1.0) * w.g * tw.y;
	vec2 rx = (texture(rock_nrm, rp.zy).xy * 2.0 - 1.0) * w.g * tw.x;
	vec2 rz = (texture(rock_nrm, rp.xy).xy * 2.0 - 1.0) * w.g * tw.z;
	n = normalize(n + 0.6 * vec3(flat_n.x + rz.x, rx.y + rz.y, -flat_n.y + rx.x));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.3;
}
