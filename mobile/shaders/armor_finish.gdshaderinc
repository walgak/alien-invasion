// Shared photographic lighting for the fleet. Geometry still owns silhouette,
// banking and damage; the finish keeps metal separate from luminous conduits.
vec3 fleet_armor(vec3 paint, vec3 normal, float energized) {
	vec3 n = normalize(normal);
	vec3 key = normalize(vec3(-0.60, 0.72, 0.85));
	vec3 half_vector = normalize(key + vec3(0.0, 0.0, 1.0));
	float diffuse = max(dot(n, key), 0.0);
	float sky = max(dot(n, normalize(vec3(0.6, -0.4, 0.5))), 0.0);
	float fresnel = pow(1.0 - abs(n.z), 3.5);
	float reflection = pow(max(dot(n, half_vector), 0.0), 54.0);
	float broad = pow(max(dot(n, half_vector), 0.0), 9.0);
	float value = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	vec3 pigment = mix(vec3(value), paint, 0.82);
	vec3 lit = pigment * (vec3(0.27, 0.32, 0.40) + vec3(0.83, 0.86, 0.90)*diffuse);
	lit += pigment * vec3(0.08, 0.13, 0.19)*sky;
	lit += vec3(0.63, 0.79, 0.92)*reflection*(0.08 + value*0.20);
	lit += vec3(0.13, 0.21, 0.28)*broad*value*0.12;
	lit += vec3(0.12, 0.28, 0.38)*fresnel*(0.16 + value*0.20);
	return mix(lit, paint, clamp(energized, 0.0, 1.0)*0.86);
}
