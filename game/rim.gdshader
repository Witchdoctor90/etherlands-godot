// A one-pixel contour round what is alive, so that it stands out from the floor.
shader_type canvas_item;

uniform vec4 rim : source_color;
// Width of one animation frame in the strip: the contour never takes from the next one.
uniform float cell = 24.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		vec2 p = TEXTURE_PIXEL_SIZE;
		float column = floor(UV.x / p.x / cell);
		float near = max(texture(TEXTURE, UV + vec2(0.0, p.y)).a, texture(TEXTURE, UV - vec2(0.0, p.y)).a);
		if (floor((UV.x + p.x) / p.x / cell) == column)
			near = max(near, texture(TEXTURE, UV + vec2(p.x, 0.0)).a);
		if (floor((UV.x - p.x) / p.x / cell) == column)
			near = max(near, texture(TEXTURE, UV - vec2(p.x, 0.0)).a);
		if (near > 0.9)
			c = rim;
	}
	COLOR = c * tint;
}
