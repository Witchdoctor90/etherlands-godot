shader_type canvas_item;
// The end of someone who has said farewell: the figure turns to light from the ground up and is
// carried away, pixel by pixel. "gone" runs from 0 to 1.

uniform float gone : hint_range(0.0, 1.0) = 0.0;
/// Top and bottom of the body in the sheet it is drawn from.
uniform vec2 body = vec2(0.0, 1.0);
const vec3 GLOW = vec3(1.0, 0.93, 0.7);

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// COLOR comes in with the texture and the tint already in it.
	vec4 paint = COLOR;
	float high = clamp((UV.y - body.x) / max(body.y - body.x, 0.0001), 0.0, 1.0);
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	float left = (1.0 - high) * 0.55 + grain(cell) * 0.45 - gone * 1.25 + 0.2;
	if (left <= 0.0) {
		discard;
	}
	// It warms as a whole, and what is about to leave shines.
	paint.rgb = mix(paint.rgb, GLOW, gone * 0.45);
	if (left < 0.25 && gone > 0.0) {
		paint.rgb = mix(GLOW, vec3(1.0), 0.4);
	}
	COLOR = paint;
}
