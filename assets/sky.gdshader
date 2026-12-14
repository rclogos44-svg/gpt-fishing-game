shader_type sky;
#include "res://assets/air.gdshaderinc"
uniform float sun_angle = 1.0;

float hash_cell(vec2 cell){
	return fract(sin(dot(cell,vec2(127.1,311.7)))*43758.5453);
}
float noise_at(vec2 p){
	vec2 a=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash_cell(a),hash_cell(a+vec2(1.,0.)),f.x),
		mix(hash_cell(a+vec2(0.,1.)),hash_cell(a+vec2(1.)),f.x),f.y);
}
void sky(){
	vec3 ray = EYEDIR;
	float h=max(0.,ray.y);
	vec3 sun=normalize(vec3(cos(sun_angle),sin(sun_angle),-.32));
	float facing=max(0.,dot(sun,ray));
	float fade=smoothstep(0.,.23,h);
	vec3 high=mix(vec3(.075,.125,.235),vec3(.37,.71,.82),daylight);
	vec3 c=mix(horizon_color(),high,fade);
	c=mix(c,mix(vec3(.036,.062,.145),vec3(.23,.49,.70),daylight),smoothstep(.22,.99,h));
	c+=fade*dusk*vec3(.68,.23,.095)*pow(facing,5.);
	c+=vec3(.24,.18,.09)*pow(facing,48.)*daylight*fade;
	c=mix(c,vec3(1.,.965,.79), (1.-smoothstep(.042,.046,length(ray-sun)))*smoothstep(.0,.04,h));
	vec3 moon=normalize(vec3(-sun.x,-sun.y,.32));
	float md=length(ray-moon);
	c+=vec3(.13,.19,.24)*exp(-md*11.)*fade;
	vec2 star=ray.xz/(h+.52)*146.;
	float glint=step(.985,hash_cell(floor(star)))*(1.-smoothstep(.02,.18,length(fract(star)-.5)));
	c+=vec3(.77,.86,.89)*glint*(1.-daylight)*fade;
	c=mix(c,vec3(.95,.92,.79),(1.-smoothstep(.031,.034,md))*fade);
	// Long banks of clouds with stepped, sunlit edges.
	vec2 uv=ray.xz/max(.035,h)*vec2(.54,.95)+vec2(.009,.002)*TIME;
	float bank=noise_at(uv)*.62+noise_at(uv*2.7)*.27+noise_at(uv*6.2)*.11;
	float cover=smoothstep(.55,.56,bank)*smoothstep(.024,.14,h);
	vec3 shade=mix(vec3(.12,.185,.29),vec3(.82,.87,.81),daylight);
	vec3 rim=mix(vec3(.24,.31,.39),vec3(1.,.96,.84),daylight);
	vec3 cloud=mix(rim,shade,smoothstep(.604,.62,bank));
	c=mix(c,cloud+vec3(.36,.14,.04)*dusk,cover*.83);
	COLOR=c;
}
