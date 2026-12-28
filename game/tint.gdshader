shader_type canvas_item;
// The cold light of the sanctuary's glass, flames and signs takes the colour of its spirit; stone stays stone.
uniform vec3 deep : source_color = vec3(0.05, 0.29, 0.43);
uniform vec3 bright : source_color = vec3(0.15, 0.83, 0.96);

void fragment() {
	vec4 own = COLOR;
	float cold = min(own.g, own.b) - own.r;
	float light = max(own.g, own.b);
	vec3 low = mix(deep * 0.35, deep, smoothstep(0.1, 0.45, light));
	vec3 lit = mix(low, bright, smoothstep(0.45, 0.95, light));
	lit = mix(lit, vec3(1.0), smoothstep(0.55, 0.95, own.r));
	COLOR = vec4(mix(own.rgb, lit, smoothstep(0.08, 0.16, cold)), own.a);
}
