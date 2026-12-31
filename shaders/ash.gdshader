shader_type canvas_item;
// A figure goes to ash, pixel by pixel, from its edges of light to nothing.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float density = 2.0;

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE / density);
	float grain = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float left = grain - gone * 1.15;
	float grey = dot(pixel.rgb, vec3(0.3, 0.59, 0.11));
	vec3 ash = mix(pixel.rgb, vec3(grey * 0.75, grey * 0.68, grey * 0.72), clamp(gone * 2.5, 0.0, 1.0));
	if (left < 0.1 && gone > 0.0) {
		ash = vec3(1.0, 0.78, 0.42);
	}
	COLOR = vec4(ash, left < 0.0 && gone > 0.0 ? 0.0 : pixel.a) * COLOR;
}
