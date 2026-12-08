// The sky's colour at eye level, with its sunset and nighttime tint. Far water fades into it so the sea meets the sky without a line.
uniform float daylight = 1.;
uniform float dusk = 0.;
vec3 horizon_color(){
	vec3 day=mix(vec3(.91,.88,.74),vec3(.50,.77,.84),smoothstep(-.04,.28,0.));
	return mix(vec3(.125,.195,.29),day,daylight)+vec3(.23,.074,.012)*dusk;
}
float horizon_haze(float surface_distance){
	return smoothstep(32.,91.,surface_distance);
}
