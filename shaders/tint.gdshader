shader_type canvas_item;
// Repaints an effect in an element's colour, keeping its light and dark.
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float light = dot(pixel.rgb, vec3(0.3, 0.59, 0.11));
	vec3 painted = light < 0.65 ? mix(tint.rgb * 0.25, tint.rgb, light / 0.65) : mix(tint.rgb, vec3(1.0), (light - 0.65) / 0.35);
	COLOR = vec4(painted, pixel.a) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
