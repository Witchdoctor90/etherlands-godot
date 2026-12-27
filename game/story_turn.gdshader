shader_type canvas_item;
render_mode unshaded;
// ETHERLANDS, the turn of the seraph (intro-3f-turn): one drawn frame becomes the next one
// without a step. Put it on a ColorRect that covers the picture (its UV must run 0..1);
// never on a HiTexture or AtlasTexture, whose UV is that of the sheet.
// Every pixel on screen is one whole pixel of frame A, of frame B or of the light: nothing is
// mixed, so no colour appears that the art does not have. Cost: 1 texel, 2 where a front passes.
// story_turn.gd sets all of this from the time alone.

/// The packed sheets of the two frames (HiTexture.sheet). Usually the same one twice.
uniform sampler2D sheet_a : filter_nearest, repeat_disable;
uniform sampler2D sheet_b : filter_nearest, repeat_disable;
/// Left top corner of each frame on its sheet, in pixels (HiTexture.source.position).
uniform vec2 from_a = vec2(0.0);
uniform vec2 from_b = vec2(0.0);
/// Size of a frame in pixels of art.
uniform vec2 art = vec2(960.0, 540.0);

/// 0 = all A, 1 = all B.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
/// How B comes over A inside "field": 0 everywhere at once, 1 clockwise round the heart,
/// 2 from the heart outwards, 3 from the rim inwards.
uniform int sweep = 0;
/// Angle at which the clockwise sweep starts, in turns: 0 right, 0.25 down, 0.5 left, 0.75 up.
uniform float start = 0.5;
/// Width of the dithered front, as a part of the whole way.
uniform float band : hint_range(0.01, 1.0) = 0.12;
/// Radius of the field of the sweep, in pixels; outside it the room just dissolves.
uniform float field = 235.0;
/// Gold sparks on the front, 0..1.
uniform float spark : hint_range(0.0, 1.0) = 0.0;

/// Middle of the figure on the picture, in pixels: the sweep, the light and the slide turn round it.
uniform vec2 heart = vec2(484.0, 210.0);
/// How far the figure of A and of B is moved from where it is drawn, in pixels (rounded to
/// even ones). It carries the rise on between the drawn frames and lets the last one breathe.
uniform vec2 slide_a = vec2(0.0);
uniform vec2 slide_b = vec2(0.0);
/// The slide is full up to reach.x from the heart and gone at reach.y; it also dies towards
/// the steps, between floor_y.x and floor_y.y.
uniform vec2 reach = vec2(205.0, 250.0);
uniform vec2 floor_y = vec2(330.0, 420.0);

/// Radius of the ball of light at the heart, in pixels (0 = none), and its solid part 0..1.
uniform float glow = 0.0;
uniform float core : hint_range(0.0, 1.0) = 0.35;
/// Motes of light flying into the heart, 0..1 = how many of them.
uniform float gather : hint_range(0.0, 1.0) = 0.0;
/// Seconds since the page opened; moves the motes only.
uniform float clock = 0.0;

const vec3 WHITE = vec3(238.0, 242.0, 251.0) / 255.0;
const vec3 PALE = vec3(216.0, 208.0, 245.0) / 255.0;
const vec3 GOLD = vec3(240.0, 219.0, 163.0) / 255.0;

float bayer(ivec2 p) {
	// 8x8 ordered dither, 1/128 .. 127/128
	int x = p.x ^ p.y;
	int y = p.y;
	int v = ((x & 1) << 5) | ((y & 1) << 4) | ((x & 2) << 2) | ((y & 2) << 1) | ((x & 4) >> 1) | ((y & 4) >> 2);
	return (float(v) + 0.5) / 64.0;
}

float hash(float n) {
	return fract(sin(n * 78.233) * 43758.5453);
}

void fragment() {
	ivec2 p = ivec2(floor(UV * art));
	vec2 d = vec2(p) - heart;
	float r = length(d);
	float dots = bayer(p);
	float turn = fract(atan(d.y, d.x) / TAU + 1.0);

	// Which of the two frames this pixel shows.
	float when = 0.0;
	if (sweep == 1) {
		when = fract(turn - start + 1.0);
	} else if (sweep == 2) {
		when = min(r / field, 1.0);
	} else if (sweep == 3) {
		when = 1.0 - min(r / field, 1.0);
	}
	float front = (progress * (1.0 + band) - when) / band;
	bool in_field = sweep != 0 && r < field * (0.92 + 0.16 * dots);
	float share = in_field ? front : progress;
	bool second = progress >= 1.0 || (progress > 0.0 && share > dots);

	// Slide the figure, not the room.
	float hold = (1.0 - smoothstep(reach.x, reach.y, r)) * (1.0 - smoothstep(floor_y.x, floor_y.y, float(p.y)));
	// By twos: the art is dithered in a checkerboard, and an odd step would swap its two colours.
	vec2 shift = round((second ? slide_b : slide_a) * hold * -0.5) * 2.0;
	ivec2 q = clamp(p + ivec2(shift), ivec2(0), ivec2(art) - 1);
	vec3 paint = second ? texelFetch(sheet_b, ivec2(from_b) + q, 0).rgb : texelFetch(sheet_a, ivec2(from_a) + q, 0).rgb;

	// Sparks where the front passes, only over what is lit already.
	if (spark > 0.0 && in_field && progress > 0.0 && progress < 1.0) {
		float near = 1.0 - abs(front - 0.5) * 1.4;
		if (near * spark * smoothstep(0.12, 0.4, paint.g) > hash(float(p.x / 2) + float(p.y / 2) * 480.0)) {
			paint = GOLD;
		}
	}

	// Motes: 40 rays, one mote of 3x3 pixels with a short tail on each.
	if (gather > 0.0) {
		float ray = floor(turn * 40.0);
		float seed = hash(ray + 3.0);
		float way = fract(clock * (0.7 + 0.5 * seed) + seed * 7.0);
		float far = mix(230.0, 14.0, way * way);
		float angle = (ray + 0.5) / 40.0 * TAU;
		vec2 dir = vec2(cos(angle), sin(angle));
		float along = dot(d, dir) - far;
		float side = abs(dot(d, vec2(-dir.y, dir.x)));
		if (hash(ray + 41.0) < gather && side < 1.6 && along > -1.6 && along < 3.0 + 16.0 * way) {
			if (along < 1.6) {
				paint = WHITE;
			} else if (1.0 - along / (3.0 + 16.0 * way) > dots) {
				paint = GOLD;
			}
		}
	}

	// The light: solid white, then dots of white, then of the pale violet of the feathers.
	if (glow > 0.0) {
		float ray = 0.86 + 0.14 * sin(turn * TAU * 12.0) * sin(turn * TAU * 7.0 + 1.0);
		float s = r / (glow * mix(1.0, ray, smoothstep(0.2, 1.0, r / glow)));
		if (s < core || 1.0 - (s - core) / max(0.72 - core, 0.05) > dots) {
			paint = WHITE;
		} else if (1.0 - (s - core) / (1.0 - core) > dots) {
			paint = PALE;
		}
	}
	COLOR = vec4(paint, 1.0) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
