shader_type canvas_item;
render_mode unshaded;
// ETHERLANDS, intro-3-burst after the blast: the same drawn frames without the shock rings.
// A ring stands in another place on each frame, so of three neighbouring frames the middle one
// by brightness never has it: the dust, the shards and the wings stay, the rings are gone.
// The picked pixel is always a drawn one. Same rules as story_melt.gdshader (ColorRect, UV 0..1).

/// The sheet of the strip and the corners of the frames before, now and after, in pixels.
uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform vec2 from_before = vec2(0.0);
uniform vec2 from_now = vec2(0.0);
uniform vec2 from_after = vec2(0.0);
uniform vec2 art = vec2(960.0, 540.0);
/// 0 = the frame as drawn, 1 = no rings: run it 0 to 1 while the blast fades.
uniform float calm : hint_range(0.0, 1.0) = 1.0;

float bayer(ivec2 p) {
	int x = p.x ^ p.y;
	int y = p.y;
	int v = ((x & 1) << 5) | ((y & 1) << 4) | ((x & 2) << 2) | ((y & 2) << 1) | ((x & 4) >> 1) | ((y & 4) >> 2);
	return (float(v) + 0.5) / 64.0;
}

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.6, 0.1));
}

void fragment() {
	ivec2 p = clamp(ivec2(floor(UV * art)), ivec2(0), ivec2(art) - 1);
	vec3 now = texelFetch(sheet, ivec2(from_now) + p, 0).rgb;
	if (calm > bayer(p)) {
		vec3 a = texelFetch(sheet, ivec2(from_before) + p, 0).rgb;
		vec3 b = texelFetch(sheet, ivec2(from_after) + p, 0).rgb;
		float la = luma(a);
		float lb = luma(b);
		float ln = luma(now);
		if ((la - ln) * (la - lb) <= 0.0) {
			now = a;
		} else if ((lb - ln) * (lb - la) <= 0.0) {
			now = b;
		}
	}
	COLOR = vec4(now, COLOR.a);
}
