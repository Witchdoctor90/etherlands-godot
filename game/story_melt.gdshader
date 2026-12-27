shader_type canvas_item;
render_mode unshaded;
// ETHERLANDS, pages with "blend": one drawn frame melts into the next in dots of the art's own
// pixels. Each pixel is wholly A or wholly B, so nothing is half transparent and no colour is new.
// Put it on a ColorRect that covers the picture (its UV must run 0..1); never on a HiTexture or
// AtlasTexture, whose UV is that of the sheet.
//   place    = seconds * fps
//   a, b     = the frame int(place) and the one after it (after the last: the first, if it loops)
//   progress = fract(place)

/// The packed sheets of the two frames (HiTexture.sheet). Usually the same one twice.
uniform sampler2D sheet_a : filter_nearest, repeat_disable;
uniform sampler2D sheet_b : filter_nearest, repeat_disable;
/// Left top corner of each frame on its sheet, in pixels (HiTexture.source.position).
uniform vec2 from_a = vec2(0.0);
uniform vec2 from_b = vec2(0.0);
/// Size of a frame in pixels of art (HiTexture.source.size): 960x540 or 480x270.
uniform vec2 art = vec2(960.0, 540.0);
/// 0 = all A, 1 = all B.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
/// Part of the time a frame rests before it starts to melt, 0 = never rests.
uniform float rest : hint_range(0.0, 0.9) = 0.0;

float bayer(ivec2 p) {
	int x = p.x ^ p.y;
	int y = p.y;
	int v = ((x & 1) << 5) | ((y & 1) << 4) | ((x & 2) << 2) | ((y & 2) << 1) | ((x & 4) >> 1) | ((y & 4) >> 2);
	return (float(v) + 0.5) / 64.0;
}

void fragment() {
	ivec2 p = clamp(ivec2(floor(UV * art)), ivec2(0), ivec2(art) - 1);
	bool second = (progress - rest) / (1.0 - rest) > bayer(p);
	vec4 paint = second ? texelFetch(sheet_b, ivec2(from_b) + p, 0) : texelFetch(sheet_a, ivec2(from_a) + p, 0);
	COLOR = vec4(paint.rgb, paint.a * COLOR.a);
}
