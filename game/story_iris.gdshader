shader_type canvas_item;
render_mode unshaded;
// The dark that closes over the end of the story and opens in the game: a round window
// with a dotted rim of ether. On a ColorRect that covers the screen.

/// Size of the rectangle, the middle of the window and its radius, in units of the screen.
uniform vec2 area = vec2(480.0, 270.0);
uniform vec2 middle = vec2(240.0, 135.0);
uniform float radius = 0.0;
uniform vec4 dark : source_color = vec4(0.043, 0.031, 0.086, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.36, 0.8, 1.0);

float bayer(ivec2 p) {
	int x = p.x ^ p.y;
	int y = p.y;
	int v = ((x & 1) << 5) | ((y & 1) << 4) | ((x & 2) << 2) | ((y & 2) << 1) | ((x & 4) >> 1) | ((y & 4) >> 2);
	return (float(v) + 0.5) / 64.0;
}

void fragment() {
	vec2 p = floor(UV * area);
	float dots = bayer(ivec2(p));
	float out_by = distance(p, middle) - radius;
	if (out_by / 16.0 > dots) {
		COLOR = dark;
	} else if (radius > 1.0 && (out_by + 22.0) / 26.0 > dots) {
		COLOR = rim;
	} else {
		COLOR = vec4(0.0);
	}
}
