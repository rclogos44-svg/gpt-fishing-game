shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 boat_xz;
uniform vec3 cave_pool;
uniform vec2 heading;
uniform float speed;
uniform vec2 float_xz;
uniform float float_active;
uniform vec4 impulses[10];
// Two expanding crests and a trailing trough, in world coordinates.
float disturbance(vec2 pos){
	float h=0.;
	for(int i=0;i<10;i++){
		vec4 wave=impulses[i];
		if(wave.w<=0.) continue;
		vec2 delta=pos-wave.xy;
		float d2=dot(delta,delta);
		if(d2>14.) continue;
		float front=sqrt(d2)-wave.z*(1.45+.49*wave.w);
		float edge=1.-smoothstep(.015,.119,abs(front));
		float hollow=1.-smoothstep(.0,.14,abs(front+.14));
		float echo=1.-smoothstep(.0,.08,abs(front+.32));
		h+=(edge-.53*hollow+.48*echo)*wave.w*(1.-smoothstep(.0,1.65,wave.z));
	}
	return clamp(h,-.8,1.);
}
// The sea bed's depth round the island (0 at the shore, 1 at 16 deep or more), and the patch of world it covers.
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec4 depth_rect = vec4(-126.,-102.,252.,204.);
varying vec2 p;
varying float level;
float hash(vec2 a){return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 a){
	vec2 i=floor(a), f=fract(a);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
#include "res://assets/air.gdshaderinc"
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	level=VERTEX.y;
	float swell=.028*sin(p.x*.85+p.y*.76+TIME*.95)+.018*sin(p.y*1.18-TIME*1.28);
	VERTEX.y+=swell*mix(1.,.12,smoothstep(0.,.65,level));
}
void fragment(){
	float t=mod(TIME,900.);
	float far_view=distance(p,CAMERA_POSITION_WORLD.xz);
	// Far water loses its texture: glints and ripples go first, then swell, shallows and what shows through settle into one calm colour, so distant land rests on open sea.
	float calm=1.-smoothstep(30.,90.,far_view);
	// Glints shrink below a pixel first and would only shimmer, so they go sooner than the swell.
	float sparkle=1.-smoothstep(24.,66.,far_view);
	float settle=smoothstep(48.,135.,far_view);
	vec2 q=p+vec2(.35*sin(p.y*.48+t*.38),.12*sin(p.x*1.2+t*.68));
	// The stream slows into the lily pond and takes on the sea's colour at its mouth.
	float fresh=smoothstep(.0,.55,level);
	float still=smoothstep(8.6,10.73,level);
	vec2 downstream=mix(vec2(-.89,.45),vec2(-.25,.97),smoothstep(1.,3.,level));
	q-=downstream*1.2*sin(t*.38)*fresh*(1.-still);
	float swell=noise2(q*.24+vec2(.04*t,0.));
	float longwave=noise2(q*vec2(.57,3.7)-vec2(.14*t,.33*t));
	float small=noise2(q*vec2(1.6,7.4)+vec2(.22*t,.47*t));
	float depth=16.*texture(depth_map,(p-depth_rect.xy)/depth_rect.zw).r;
	// d: roughly how far out from the shore, in the old harbour's units (negative would be land).
	float d=depth*.9-.35;
	float shallows=1.-smoothstep(-.35,3.8,d+.6*swell);
	vec3 sea=mix(vec3(.075,.458,.55),vec3(.16,.67,.68),swell);
	sea=mix(sea,vec3(.42,.83,.72),shallows*.78);
	float sky=0.;
	sea=mix(sea,vec3(.54,.73,.74),sky*.67);
	float pulse=far_view<26.?disturbance(p):0.;
	vec3 below=texture(scene,clamp(SCREEN_UV+vec2(.004,.011)*pulse+vec2(longwave-.5,small-.5)*vec2(.016,.004)*calm,vec2(.001),vec2(.999))).rgb;
	float school=9.;
	sea=mix(below,sea,mix(.44,.78,smoothstep(1.5,3.4,school))+.035*small);
	vec3 pool=mix(vec3(.18,.53,.54),vec3(.32,.69,.64),swell);
	sea=mix(sea,mix(pool,below,.12)+.04*(longwave-.5),fresh);
	sparkle*=1.-.58*still;
	float crest=smoothstep(.694,.717,longwave*.79+small*.21)*(1.-smoothstep(.72,.81,longwave*.79+small*.21));
	float glint=smoothstep(.69,.82,small)*smoothstep(.42,.72,longwave);
	sea+=vec3(.28,.27,.20)*(crest*.66+glint*.57)*sparkle;
	float beach=1.-smoothstep(.025,.15,abs(fract((d+.17*sin(t+p.x)+swell*.7)*1.22-t*.25)-.50));
	sea=mix(sea,vec3(.83,.90,.77),beach*(1.-fresh)*(1.-smoothstep(-.2,1.35,d))*.8);
	vec2 rel=p-boat_xz;
	float aft=-dot(rel,heading);
	float across=abs(dot(rel,vec2(-heading.y,heading.x)));
	float wake=(1.-smoothstep(.015,.18,abs(across-(.75+aft*.20+.09*sin(aft*5.-t*3.)))))*smoothstep(0.,1.,aft)*(1.-smoothstep(1.6,6.2,aft))*speed;
	sea=mix(sea,vec3(.8,.91,.83),wake*(.46+.36*small));
	float hull_dist=length(vec2(dot(rel,heading)/2.13,dot(rel,vec2(-heading.y,heading.x))/.87));
	float lap=1.-smoothstep(.015,.085,abs(hull_dist-1.04-.025*sin(p.x*8.+t*2.)));
	sea=mix(sea,vec3(.73,.88,.76),lap*(.21+.40*longwave));
	float ring=abs(fract(school*.91-t*.38)-.51);
	float ripple=(1.-smoothstep(.012,.045,ring))*(1.-smoothstep(.48,2.22,school))*smoothstep(.35,.65,longwave);
	float fd=distance(p,float_xz);
	ripple+=float_active*(1.-smoothstep(.016,.079,abs(fract(fd*1.9-t*.83)-.5)))*(1.-smoothstep(.22,1.05,fd));
	sea=mix(sea,vec3(.80,.94,.84),clamp(ripple*.60,0.,.83));
	sea=mix(sea,vec3(.81,1.,.95),max(pulse,0.)*(.56+.32*small));
	sea*=1.+min(0.,pulse)*.42;
	float trough=sin(q.y*2.16+q.x*.52+t*.83+longwave*2.3);
	sea*=1.+.047*trough*calm;
	float shadow=1.-smoothstep(.65,1.23,length(vec2(dot(rel-vec2(.22,.10),heading)/2.05,dot(rel-vec2(.22,.10),vec2(-heading.y,heading.x))/.84)));
	sea=mix(sea,vec3(.064,.31,.33),.46*shadow);
	// Open water with its swell at its average and the sea floor showing through (the floor reads as this dark teal in the scene texture).
	vec3 open_sea=mix(vec3(.002,.177,.212),mix(vec3(.1175,.564,.615),vec3(.54,.73,.74),sky*.67),.7975);
	sea=mix(sea,open_sea,settle);
	vec3 near_water=sea*mix(vec3(.25,.38,.57),vec3(1.),daylight)+vec3(.12,.05,.02)*dusk;
	float grotto=1.-smoothstep(cave_pool.z-1.,cave_pool.z+6.,distance(p,cave_pool.xy));
	near_water=mix(near_water,near_water*vec3(.32,.68,.89)+vec3(.02,.04,.11),grotto);
	// Seen at a low angle, water mirrors more of the sky, so the calm far sea brightens toward the horizon where its glints are gone.
	near_water=mix(near_water,horizon_color(),.38*smoothstep(30.,220.,far_view));
	ALBEDO=mix(near_water,horizon_color(),air(far_view));
}
