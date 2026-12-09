// Aerial perspective, shared by the sea and everything painted: far things pale together toward the sky's eye-level colour,
// so distant land fades at the same rate as the water it stands in and never floats on a band of haze.
uniform float daylight = 1.;
uniform float dusk = 0.;
vec3 horizon_color(){
	// sky.gdshader at zero elevation, with its sunset and nighttime tint.
	vec3 day=mix(vec3(.91,.88,.74),vec3(.50,.77,.84),smoothstep(-.04,.28,0.));
	return mix(vec3(.125,.195,.29),day,daylight)+vec3(.23,.074,.012)*dusk;
}
// Clear near the harbor, thickening with ground distance from the camera.
float air(float ground_distance){
	return 1.-exp(-max(ground_distance-75.,0.)/420.);
}
