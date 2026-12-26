// A one-pixel contour round what is alive, so that it stands out from the floor.
shader_type canvas_item;

uniform vec4 rim : source_color;
// Size of one frame on the sheet, in its pixels: the contour never takes from a neighbour.
uniform vec2 cell = vec2(24.0);
// Pixels of art to one pixel of the world: the contour stays one world pixel wide.
uniform float thick = 1.0;
// The hero's contour is not a line but a fire: it flows upwards and breathes.
uniform bool living = false;
// A dye over the body; alpha is its strength, zero leaves the body as drawn.
uniform vec4 dye : source_color = vec4(0.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// Solid pixel at an offset in frame pixels, never taken from the next frame of the strip.
float solid(sampler2D tex, vec2 uv, vec2 p, float dx, float dy) {
	vec2 at = uv + vec2(dx, dy) * p;
	vec2 pixel = 1.0 / vec2(textureSize(tex, 0));
	if (floor(at / pixel / cell) != floor(uv / pixel / cell))
		return 0.0;
	return step(0.9, texture(tex, at).a);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = TEXTURE_PIXEL_SIZE * thick;
	if (dye.a > 0.0 && c.a >= 0.5) {
		// The outline stays dark: only what carries light takes the colour.
		float light = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		c.rgb = mix(c.rgb, dye.rgb * (0.2 + 1.15 * light), dye.a * smoothstep(0.08, 0.3, light));
	}
	float near = max(max(solid(TEXTURE, UV, p, 1.0, 0.0), solid(TEXTURE, UV, p, -1.0, 0.0)),
		max(solid(TEXTURE, UV, p, 0.0, 1.0), solid(TEXTURE, UV, p, 0.0, -1.0)));
	if (!living) {
		if (c.a < 0.5 && near > 0.0)
			c = rim;
	} else {
		vec2 at = mod(floor(UV / p), floor(cell / thick));
		float flow = sin(at.y * 0.8 + TIME * 7.0 + 1.7 * sin(at.x * 0.9 + TIME * 2.3));
		float breath = 0.5 + 0.5 * sin(TIME * 2.6);
		if (c.a < 0.5) {
			float far = max(max(solid(TEXTURE, UV, p, 2.0, 0.0), solid(TEXTURE, UV, p, -2.0, 0.0)),
				max(solid(TEXTURE, UV, p, 0.0, 2.0), max(solid(TEXTURE, UV, p, 1.0, 1.0), solid(TEXTURE, UV, p, -1.0, 1.0))));
			// Tongues that rise over the head and the shoulders.
			float below = max(solid(TEXTURE, UV, p, 0.0, 3.0), max(solid(TEXTURE, UV, p, 0.0, 4.0), solid(TEXTURE, UV, p, 0.0, 6.0)));
			float alpha = 0.0;
			if (near > 0.0)
				alpha = 0.6 + 0.3 * flow;
			else if (far > 0.0)
				alpha = 0.18 + 0.3 * max(flow, 0.0) + 0.1 * breath;
			else if (below > 0.0 && flow > 0.55)
				alpha = 0.35;
			if (alpha > 0.0)
				c = vec4(mix(rim.rgb, vec3(1.0), near * max(flow, 0.0) * 0.6), alpha);
		}
		// The same light catches the edges of the body itself.
		if (c.a >= 0.9 && (solid(TEXTURE, UV, p, 1.0, 0.0) * solid(TEXTURE, UV, p, -1.0, 0.0)
				* solid(TEXTURE, UV, p, 0.0, 1.0) * solid(TEXTURE, UV, p, 0.0, -1.0)) < 0.5)
			c.rgb = mix(c.rgb, rim.rgb, 0.2 + 0.25 * breath);
	}
	COLOR = c * tint;
}
