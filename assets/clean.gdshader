shader_type spatial;
render_mode cull_disabled,unshaded;
// A fish on the fish house board. Where the mask is white its scales are still on: a dull, grey-veiled coat of rows of
// overlapping scales. Scraped clean, the skin underneath is brighter and wet, with a moving sheen.
// The knife's cuts clip the fish into pieces along its length; a cut face (seen from inside) shows pale pink flesh.
uniform sampler2D coat_mask : filter_linear, repeat_disable;
uniform vec2 box_min = vec2(-1.,-.5);
uniform vec2 box_size = vec2(2.,1.);
uniform bool scaly = true;
uniform float clip_lo = -100.;
uniform float clip_hi = 100.;
uniform vec3 flesh = vec3(.95,.80,.72);
varying vec3 surface_pos;
varying vec3 world_normal;
#include "res://assets/air.gdshaderinc"
void vertex(){
	surface_pos=VERTEX;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	if(surface_pos.x<clip_lo || surface_pos.x>clip_hi) discard;
	vec3 n=normalize(world_normal);
	vec3 pigment=1.055*pow(max(COLOR.rgb,vec3(.0)),vec3(1./2.4))-.055;
	float sun=dot(n,normalize(vec3(-.65,.95,.64)));
	vec3 shade=mix(vec3(.72,.75,.81),vec3(1.04,1.01,.93),smoothstep(-.33,.89,sun));
	vec2 uv=(surface_pos.xy-box_min)/box_size;
	float coat=scaly ? texture(coat_mask,uv).r : 0.;
	// Rows of scales, each row offset by half a scale, every scale a pale rim and a darker heart.
	vec2 g=vec2(surface_pos.x*34.,surface_pos.y*40.);
	g.y+=.5*mod(floor(g.x),2.);
	vec2 f=fract(g)-vec2(.62,.5);
	float rim=smoothstep(.30,.42,length(f*vec2(1.25,1.)));
	vec3 scales=mix(pigment*.80,pigment*1.04+.045,rim);
	scales=mix(scales,vec3(dot(scales,vec3(.33))),.28)*vec3(.95,.97,1.);
	float sheen=pow(max(0.,sin(surface_pos.x*7.+surface_pos.y*3.+TIME*.8)),10.);
	vec3 skin=mix(pigment,vec3(dot(pigment,vec3(.33))),.12)*1.02+vec3(.05,.06,.07)*(.5+sheen)+vec3(.16)*sheen;
	vec3 lit=mix(skin,scales,coat)*shade;
	if(!FRONT_FACING) lit=flesh*mix(.92,1.06,smoothstep(-.5,.5,surface_pos.y));
	ALBEDO=lit;
}
