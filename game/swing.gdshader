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

// A blade leaves a crescent whose outer edge is the edge of the wound, a thrust a pointed
// streak, a blow on the ground a ring that runs out to the edge. Nothing is filled flat.

void fragment() {
	vec2 p = floor(local) + 0.5;
	float fade = 1.0 - smoothstep(0.7, 1.0, progress);
	float light = 0.0; // 3 the cutting edge, 2 the blade's wake, 1 its last trace
	if (shape <= 1) {
		float r = length(p);
		float a = atan(p.y, p.x) * turn;
		float d = reach - r;
		bool whole = half_angle > 3.13;
		float along = (a + half_angle) / (2.0 * half_angle);
		float age = progress * 2.4 - along;
		if (d >= 0.0 && along >= 0.0 && along <= 1.0 && age >= 0.0) {
			float trail = clamp(1.0 - age * 0.75, 0.0, 1.0);
			float taper = whole ? 1.0 : clamp(min(along * 3.0, (1.0 - along) * 4.0 + 0.05), 0.0, 1.0);
			float thick = (shape == 1 ? size * 0.9 : reach * 0.45) * trail * taper;
			if (d < thick)
				light = d < 2.0 ? 3.0 : (d < thick * 0.45 ? 2.0 : 1.0);
		}
	} else if (shape == 2) {
		float t = p.x / reach;
		float wide = size * clamp((reach - p.x) / (size * 2.0), 0.0, 1.0) * mix(0.25, 1.0, clamp(t, 0.0, 1.0));
		float y = abs(p.y);
		float age = progress * 2.6 - t;
		if (p.x >= 0.0 && t <= 1.0 && age >= 0.0) {
			wide *= clamp(1.3 - age * 0.5, 0.0, 1.0);
			if (y < wide)
				light = y < wide * 0.35 ? 3.0 : (y < wide * 0.7 ? 2.0 : 1.0);
		}
	} else {
		vec2 q = p - vec2(reach - size, 0.0);
		float d = length(q);
		float out_to = size * min(1.0, 0.35 + progress * 2.2);
		float in_from = out_to - d;
		float thick = max(2.0, size * 0.5 * (1.0 - progress));
		if (in_from >= 0.0) {
			float spoke = abs(fract(atan(q.y, q.x) * 7.0 / 6.28318) - 0.5);
			if (in_from < thick)
				light = in_from < 2.0 ? 3.0 : (in_from < thick * 0.5 ? 2.0 : 1.0);
			else if (spoke < 0.07 && d > out_to * 0.3 && progress < 0.7)
				light = 1.0;
			if (progress < 0.2 && d < size * 0.3)
				light = 3.0;
		}
	}
	if (light < 0.5)
		discard;
	vec3 tone = mix(color.rgb, vec3(1.0), light > 2.5 ? 0.8 : (light > 1.5 ? 0.25 : 0.0));
	float alpha = light > 2.5 ? 1.0 : (light > 1.5 ? 0.7 : 0.32);
	COLOR = vec4(tone, alpha * fade);
}
