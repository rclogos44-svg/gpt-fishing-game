shader_type spatial;
render_mode cull_disabled,unshaded;
uniform bool swimming = false;
uniform bool walking = false;
uniform float meal_lift=0.;
uniform float sip=0.;
uniform float cast_lift=0.;
varying vec3 world_normal;
varying vec3 surface_pos;
varying vec3 world_pos;
#include "res://assets/air.gdshaderinc"
void vertex(){
	if(VERTEX.y>1.28 && sip>0.){
		vec2 neck=VERTEX.yz-vec2(1.27,0.);
		float tilt=-.19*sip;
		VERTEX.yz=vec2(1.27,0.)+mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*neck;
	}
	if(VERTEX.y>.84 && VERTEX.y<1.30 && VERTEX.z>.10){
		float hand=smoothstep(.12,.37,VERTEX.z);
		VERTEX.y+=hand*(.41*meal_lift+.46*cast_lift);
		VERTEX.z-=hand*(.14*meal_lift+.30*cast_lift);
	}
	if(walking){
		float leg=1.-smoothstep(.12,.74,VERTEX.y);
		float step_phase=sin(TIME*9.+(VERTEX.x>0.?0.:3.14159));
		VERTEX.z+=leg*step_phase*.23;
		VERTEX.y+=leg*max(0.,step_phase)*.080;
	}
	if(swimming){
		float tail=1.-smoothstep(-.95,.15,VERTEX.x);
		VERTEX.z+=tail*tail*.15*sin(TIME*7.+MODEL_MATRIX[3].x+VERTEX.x*2.);
	}
	surface_pos=VERTEX;
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 n=normalize(world_normal);
	vec3 pigment=1.055*pow(max(COLOR.rgb,vec3(.0)),vec3(1./2.4))-.055;
	float sun=dot(n,normalize(vec3(-.65,.95,.64)));
	vec3 shade=mix(vec3(.68,.72,.79),vec3(1.04,1.01,.93),smoothstep(-.33,.89,sun));
	float stroke=sin(surface_pos.y*32.+1.8*sin(surface_pos.x*4.)+surface_pos.z*4.);
	float grain=smoothstep(.87,.99,stroke)*.025;
	vec3 lit=max(pigment,vec3(.025))*shade*(1.+grain)*mix(vec3(.36,.49,.67),vec3(1.),daylight)+pigment*vec3(.13,.027,0.)*dusk;
	ALBEDO=mix(lit,horizon_color(),air(distance(world_pos.xz,CAMERA_POSITION_WORLD.xz)));
}
