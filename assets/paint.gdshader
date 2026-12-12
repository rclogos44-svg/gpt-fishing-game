shader_type spatial;
render_mode cull_disabled,unshaded;
uniform bool swimming = false;
uniform bool walking = false;
uniform float meal_lift=0.;
uniform float sip=0.;
uniform float cast_lift=0.;
uniform float walk_phase=0.;
uniform float walk_amount=0.;
varying vec3 world_normal;
varying vec3 surface_pos;
varying vec3 world_pos;
#include "res://assets/air.gdshaderinc"
mat2 turn(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
// Hip swing and knee bend in radians at phase p of one leg's cycle (heel strike at 0, toe off about .6).
vec2 gait(float p){
	float a=p-.1-round(p-.1);
	float b=p-.72-round(p-.72);
	return vec2(.6*cos(6.28318*p),.25*exp(-pow(a/.08,2.))+1.05*exp(-pow(b/.14,2.)));
}
// The lowest point of that leg's boot (townsfolk only).
float foot_low(float p,float amount){
	vec2 g=gait(p)*amount;
	vec2 knee=vec2(.77,0.)+turn(-g.x)*vec2(-.38,.02);
	vec2 ankle=knee+turn(g.y-g.x)*vec2(-.29,-.02);
	float pitch=g.y-g.x;
	return ankle.x-.09*cos(pitch)-.17*abs(sin(pitch));
}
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
	// The walk cycle (the same as cove.gd's gait_angles): each leg swings from the hip and bends at the knee,
	// half a cycle apart; the shoulders turn a little against the hips and the body leans into the walk.
	// The player's phase follows the ground covered; townsfolk (walking) keep their own steady pace.
	float amount=walking?.75:walk_amount;
	if(amount>.001){
		float base_phase=walking?TIME*.85+MODEL_MATRIX[3].x*.37+MODEL_MATRIX[3].z*.21:walk_phase;
		if(VERTEX.y<.80){
			float p=fract(base_phase+(VERTEX.x>0.?0.:.5));
			vec2 g=gait(p)*amount;
			vec2 yz=VERTEX.yz;
			vec2 knee=vec2(.39,.02);
			float shin=1.-smoothstep(.355,.425,VERTEX.y);
			yz=mix(yz,knee+turn(g.y)*(yz-knee),shin);
			vec2 hip=vec2(.77,0.);
			float leg=1.-smoothstep(.70,.775,VERTEX.y);
			yz=mix(yz,hip+turn(-g.x)*(yz-hip),leg);
			VERTEX.yz=yz;
		}else{
			float upper=smoothstep(.77,1.25,VERTEX.y);
			float twist=-.07*amount*cos(6.28318*base_phase)*upper;
			VERTEX.xz=mat2(vec2(cos(twist),-sin(twist)),vec2(sin(twist),cos(twist)))*VERTEX.xz;
			vec2 hip=vec2(.77,0.);
			VERTEX.yz=hip+turn(-.06*amount*upper)*(VERTEX.yz-hip);
		}
		if(walking){
			// Townsfolk sink onto the planted foot here; the player's body is lowered by the game instead.
			float p=fract(base_phase);
			VERTEX.y+=.01-min(foot_low(p,amount),foot_low(fract(p+.5),amount));
		}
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
	// After dark, about half the windows glow warm: the town's dark window glass, picked out by its colour.
	if(daylight<.6 && distance(pigment,vec3(.184,.286,.314))<.035){
		vec3 cell=floor(world_pos*vec3(.7,.45,.7));
		float pick=fract(sin(dot(cell,vec3(12.9898,78.233,37.719)))*43758.5453);
		lit=mix(lit,vec3(1.,.78,.42),step(.48,pick)*smoothstep(.6,.15,daylight)*.92);
	}
	ALBEDO=mix(lit,horizon_color(),air(distance(world_pos.xz,CAMERA_POSITION_WORLD.xz)));
}
