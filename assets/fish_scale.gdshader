shader_type spatial;
render_mode cull_disabled,unshaded;
// One scale on a fish at the fish house bench, in the game's flat painted look: the fish's own colour, a pearly face
// that brightens towards the rounded free edge, and a fine dark line right at that edge where it lies over the next.
// Scales still left when you're nearly done pulse gold (INSTANCE_CUSTOM.r), so the missed spots are easy to find.
varying vec3 world_normal;
varying float edge;
varying float glow;
varying float seed;
void vertex(){
	world_normal=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
	edge=UV.x;
	glow=INSTANCE_CUSTOM.r;
	seed=INSTANCE_CUSTOM.g;
}
void fragment(){
	vec3 pigment=1.055*pow(max(COLOR.rgb,vec3(.0)),vec3(1./2.4))-.055;
	vec3 n=normalize(world_normal);
	if(!FRONT_FACING) n=-n;
	float sun=dot(n,normalize(vec3(-.65,.95,.64)));
	vec3 shade=mix(vec3(.74,.77,.83),vec3(1.05,1.02,.95),smoothstep(-.33,.89,sun));
	vec3 pearl=mix(vec3(1.,.99,.96),vec3(.96,.99,1.02),seed);
	vec3 face=mix(pigment*.94,pigment*1.03+vec3(.025),smoothstep(.1,.85,edge))*pearl;
	face=mix(face,pigment*.8,smoothstep(.88,.98,edge));
	// A glint that runs over the scales as the light catches them.
	float glint=pow(max(0.,sin(seed*40.+TIME*1.3)),18.)*smoothstep(.3,.8,edge);
	vec3 lit=(face+vec3(.07)*glint)*shade;
	lit=mix(lit,vec3(1.,.82,.3),glow*(.8+.2*sin(TIME*7.)));
	ALBEDO=lit;
}
