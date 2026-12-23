shader_type canvas_item;
// Draws the area of a blow in whole world pixels; see shapes.gd for what the numbers mean.

uniform int shape = 0; // 0 sector, 1 band, 2 line, 3 circle
uniform float reach = 40.0;
uniform float half_angle = 1.0;
uniform float size = 8.0;
uniform float progress = 0.0;
uniform float turn = 1.0;
uniform vec4 color : source_color = vec4(1.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = floor(local) + 0.5;
	float depth; // how far inside the edge
	float along; // 0..1 in the direction the blow travels
	if (shape <= 1) {
		float r = length(p);
		float a = atan(p.y, p.x) * turn;
		depth = reach - r;
		if (shape == 1)
			depth = min(depth, r - (reach - size));
		if (half_angle < 3.13)
			depth = min(depth, (half_angle - abs(a)) * r);
		along = (a + half_angle) / (2.0 * half_angle);
	} else if (shape == 2) {
		float x = clamp(p.x, 0.0, max(reach - size, 0.0));
		depth = size - distance(p, vec2(x, 0.0));
		along = p.x / reach;
	} else {
		float d = distance(p, vec2(reach - size, 0.0));
		depth = size - d;
		along = d / size;
	}
	float head = progress * 2.6;
	if (depth < 0.0 || along > head)
		discard;
	float trail = clamp(1.0 - (head - along) * 0.7, 0.0, 1.0);
	float fade = 1.0 - smoothstep(0.55, 1.0, progress);
	bool edge = depth < 1.2;
	vec3 tone = mix(color.rgb, vec3(1.0), edge ? 0.55 : trail * 0.5);
	float alpha = edge ? 0.9 : 0.14 + 0.5 * trail * trail;
	COLOR = vec4(tone, alpha * fade);
}
