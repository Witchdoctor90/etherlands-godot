shader_type canvas_item;
render_mode unshaded;
// One figure of the story becomes another. Light fills the first from the heart outwards, the bright
// shape grows into the second one, and the light leaves it again. Every pixel is a drawn one, a white
// one or a pink one. On a ColorRect that covers the canvas of the sprites; story_change.gd drives it.

uniform sampler2D sheet_a : filter_nearest, repeat_disable;
uniform sampler2D sheet_b : filter_nearest, repeat_disable;
/// The frame on its sheet and its place on the canvas, in pixels of art: left, top, width, height.
uniform vec4 from_a;
uniform vec4 from_b;
uniform vec4 put_a;
uniform vec4 put_b;
/// The bodies, which stay the same from frame to frame.
uniform vec4 box_a;
uniform vec4 box_b;
uniform vec2 heart_a;
uniform vec2 heart_b;
uniform vec2 art = vec2(352.0, 288.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 0.0;
uniform float show : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;

const vec3 WHITE = vec3(238.0, 242.0, 251.0) / 255.0;
const vec3 PINK = vec3(255.0, 79.0, 200.0) / 255.0;

float bayer(ivec2 p) {
	int x = p.x ^ p.y;
	int y = p.y;
	int v = ((x & 1) << 5) | ((y & 1) << 4) | ((x & 2) << 2) | ((y & 2) << 1) | ((x & 4) >> 1) | ((y & 4) >> 2);
	return (float(v) + 0.5) / 64.0;
}

vec4 pick(sampler2D sheet, vec4 from, vec4 put, vec2 at) {
	vec2 inside = floor(at - put.xy);
	if (inside.x < 0.0 || inside.y < 0.0 || inside.x >= from.z || inside.y >= from.w) {
		return vec4(0.0);
	}
	return texelFetch(sheet, ivec2(from.xy + inside), 0);
}

void fragment() {
	vec2 p = floor(UV * art) + 0.5;
	float dots = bayer(ivec2(p));
	vec4 box = mix(box_a, box_b, grow);
	vec2 part = (p - box.xy) / box.zw;
	vec4 a = pick(sheet_a, from_a, put_a, box_a.xy + part * box_a.zw);
	vec4 b = pick(sheet_b, from_b, put_b, box_b.xy + part * box_b.zw);
	vec2 heart = mix(heart_a, heart_b, grow);
	float r = length(p - heart);
	float reach = length(box.zw) * 0.75;
	bool solid = mix(a.a, b.a, grow) > dots;
	vec4 paint = vec4(0.0);
	if (solid) {
		// The light runs out from the heart, and leaves the same way.
		float lit = (fill * 1.25 - r / reach) / 0.25;
		float bare = (show * 1.25 - r / reach) / 0.25;
		if (bare > dots) {
			paint = b;
			if (bare < 1.0) {
				paint.rgb = PINK;
			}
		} else if (lit > dots) {
			paint = vec4(lit < 1.0 ? PINK : WHITE, 1.0);
		} else {
			paint = a;
		}
	}
	// Dust of light round the shape while it burns.
	float heat = fill * (1.0 - show);
	if (paint.a < 0.5 && heat > 0.0) {
		float wave = 0.85 + 0.15 * sin(atan(p.y - heart.y, p.x - heart.x) * 9.0 + clock * 11.0);
		if (heat * 0.75 * (1.0 - r / (reach * wave)) > dots) {
			paint = vec4(PINK, 1.0);
		}
	}
	COLOR = vec4(paint.rgb, paint.a * COLOR.a);
}
