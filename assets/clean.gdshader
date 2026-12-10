shader_type spatial;
render_mode cull_disabled,unshaded;
// A fish on the fish house board. Where the mask is white its scales are still on: a dull, grey-veiled coat of rows of
// overlapping scales. Scraped clean, the skin underneath is brighter and wet, with a moving sheen.
// The knife's cuts clip the fish into pieces along its length; a cut face (seen from inside) shows pale pink flesh.
uniform sampler2D coat_mask : filter_linear, repeat_disable;
uniform sampler2D body_mask : filter_linear, repeat_disable;
// Real scales: one cell per scale, white while it's on. They come off one at a time; the missed ones can glow gold.
uniform sampler2D scale_cells : filter_nearest, repeat_disable;
uniform bool real_scales = false;
uniform vec2 cell_count = vec2(26.,12.);
uniform float cell_rows = 12.;
uniform float glow = 0.;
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
	// Overlapping scales laid like roof slates from head (+x) to tail, each row half a scale off the last. Every
	// scale shows its rounded free edge towards the tail: a slightly brighter face and a soft darker line at the edge.
	float columns=real_scales ? cell_count.x : 26.;
	float rows=real_scales ? cell_rows : 26.*box_size.y/box_size.x*1.15;
	vec2 g=vec2(uv.x*columns,uv.y*rows);
	g.y+=.5*mod(floor(g.x),2.);
	vec2 cell=floor(g);
	vec2 f=fract(g);
	float body=smoothstep(.35,.75,texture(body_mask,uv).r);
	float coat=0.;
	if(scaly){
		if(real_scales) coat=texture(scale_cells,(cell+.5)/cell_count).r*body;
		else coat=texture(coat_mask,uv).r*body;
	}
	float d=length((f-vec2(1.,.5))*vec2(1.,1.05));
	float face=smoothstep(.15,.86,d);
	float edge=smoothstep(.84,.9,d)*(1.-smoothstep(.93,1.02,d));
	float hue=fract(sin(dot(cell,vec2(12.9898,78.233)))*43758.5453);
	vec3 shine=mix(vec3(1.,.985,.95),vec3(.95,.99,1.02),hue);
	vec3 scales=mix(pigment*.93,pigment*1.03+vec3(.02),face)*shine;
	scales=mix(scales,pigment*.8,edge*.45);
	scales=mix(scales,vec3(dot(scales,vec3(.33))),.1);
	float sheen=pow(max(0.,sin(surface_pos.x*7.+surface_pos.y*3.+TIME*.8)),10.);
	vec3 skin=mix(pigment,vec3(dot(pigment,vec3(.33))),.12)*1.02+vec3(.05,.06,.07)*(.5+sheen)+vec3(.16)*sheen;
	vec3 lit=mix(skin,scales,coat)*shade;
	lit=mix(lit,vec3(1.,.82,.3),coat*glow*(.6+.25*sin(TIME*7.)));
	if(!FRONT_FACING) lit=flesh*mix(.92,1.06,smoothstep(-.5,.5,surface_pos.y));
	ALBEDO=lit;
}
