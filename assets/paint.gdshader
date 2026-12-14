shader_type spatial;
render_mode cull_disabled,unshaded;
uniform vec4 mouth;
uniform bool cavern=false;
uniform bool swimming = false;
uniform bool walking = false;
uniform float meal_lift=0.;
uniform float sip=0.;
uniform float cast_lift=0.;
uniform float walk_phase=0.;
uniform float walk_amount=0.;
// Only the island's window glass lights up (tools/home_island.py saves it with vertex alpha .7): matching by colour
// lit up anything of a similar blue-grey, like the player's trousers, boats and signs.
uniform bool windows=false;
varying vec3 world_normal;
varying vec3 surface_pos;
varying vec3 world_pos;
#include "res://assets/air.gdshaderinc"
mat2 turn(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
uniform float run_amount=0.;
uniform float swim_blend=0.;
uniform float stroke=0.;
uniform float arms_free=0.;
uniform float jump_air=0.;
uniform float crouch=0.;
uniform float climbing=0.;
uniform float rung=0.;
// Hip swing and knee bend in radians at phase p of one leg's cycle (heel strike at 0).
// Walk: the hip swings about 26 degrees each way, the knee bends a little as the foot takes the weight (about 15%)
// and about 60 degrees in swing (about 72%); stance is about 60% of the cycle.
// Run: a bigger swing carried a little forward, a deeper give on landing and about 100 degrees of knee in swing.
vec2 gait(float p,float run){
	float a=p-.1-round(p-.1);
	float b=p-.72-round(p-.72);
	vec2 walk=vec2(.46*cos(6.28318*p),.25*exp(-pow(a/.08,2.))+1.05*exp(-pow(b/.14,2.)));
	float c=p-.12-round(p-.12);
	float d=p-.62-round(p-.62);
	vec2 jog=vec2(.62*cos(6.28318*p)+.12,.5*exp(-pow(c/.07,2.))+1.75*exp(-pow(d/.17,2.)));
	return mix(walk,jog,run);
}
// Legs in the air: the lead leg tucked higher than the trailing one. Crouching: both knees bent under the body.
vec2 leg_pose(vec2 g,bool lead){
	g=mix(g,lead?vec2(.75,1.25):vec2(.3,.85),jump_air);
	return mix(g,vec2(.45,.95),crouch);
}
// The lowest point of that leg's boot (townsfolk only).
float foot_low(float p,float amount){
	vec2 g=gait(p,0.)*amount;
	vec2 knee=vec2(.77,0.)+turn(-g.x)*vec2(-.38,.02);
	vec2 ankle=knee+turn(g.y-g.x)*vec2(-.29,-.02);
	float pitch=g.y-g.x;
	return ankle.x-.09*cos(pitch)-.17*abs(sin(pitch));
}
// Turns unit vector a onto unit vector b.
mat3 rotate_onto(vec3 a,vec3 b){
	vec3 v=cross(a,b);
	float c=dot(a,b);
	mat3 k=mat3(vec3(0.,v.z,-v.y),vec3(-v.z,0.,v.x),vec3(v.y,-v.x,0.));
	return mat3(1.)+k+k*k*(1./(1.+c));
}
float seg_dist(vec3 p,vec3 a,vec3 b){
	vec3 ab=b-a;
	float t=clamp(dot(p-a,ab)/dot(ab,ab),0.,1.);
	return length(p-a-ab*t);
}
vec3 down_swung(float side,float spread,float angle){
	return normalize(vec3(side*spread,-cos(angle),sin(angle)));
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
	float run=walking?0.:run_amount;
	float base_phase=walking?TIME*.85+MODEL_MATRIX[3].x*.37+MODEL_MATRIX[3].z*.21:walk_phase;
	// The player's arms: held out front for the rod or the cooler,
	// or hanging free and swinging against the legs (bent to a right angle when running, raised in a jump).
	// tools/walker_arms.py tags them in the vertex alpha: .5 upper arm, .25 forearm and hand.
	if(!walking && arms_free>.001 && COLOR.a<.9){
		bool upper=COLOR.a>.4;
		bool lower=!upper;
		if(upper||lower){
			// Which arm: the hands are held close together in front (the left hand reaches just past the middle),
			// so a forearm vertex belongs to the side whose elbow-to-hand line it is nearest, not the side of x=0.
			float side=VERTEX.x>0.?1.:-1.;
			if(lower){
				float near_r=seg_dist(VERTEX,vec3(.36,.98,.16),vec3(.155,1.08,.40));
				float near_l=seg_dist(VERTEX,vec3(-.36,.98,.16),vec3(-.055,1.08,.40));
				side=near_r<near_l?1.:-1.;
			}
			vec3 shoulder=vec3(side*.26,1.19,.01);
			vec3 elbow=vec3(side*.36,.98,.16);
			vec3 hand=vec3(.05+side*.105,1.08,.40);
			// The arm swings against the leg on its own side.
			float p=fract(base_phase+(side>0.?0.:.5));
			float swing=-mix(.4,.75,run)*amount*cos(6.28318*p);
			swing=mix(swing,.55,jump_air);
			swing=mix(swing,.35,crouch);
			float bend=mix(.22+.25*max(swing,0.),1.45,run);
			bend=mix(bend,.7,max(jump_air,crouch));
			swing=mix(swing,1.36+side*rung*.36,climbing);
			bend=mix(bend,1.16,climbing);
			vec3 elbow2=shoulder+down_swung(side,.17,swing)*.277;
			vec3 hand2=elbow2+down_swung(side,-.02,swing+bend)*.33;
			// Reach forward, then sweep out and pull back together.
			float reach=.5+.5*cos(stroke);
			float sweep=.5+.5*sin(stroke);
			elbow2=mix(elbow2,shoulder+normalize(vec3(side*(.15+.8*sweep),-.42,.10+reach))*.277,swim_blend);
			hand2=mix(hand2,elbow2+normalize(vec3(-side*(1.-sweep),-.36,.15+reach))*.33,swim_blend);
			vec3 moved;
			if(upper) moved=shoulder+rotate_onto(normalize(elbow-shoulder),normalize(elbow2-shoulder))*(VERTEX-shoulder);
			else moved=elbow2+rotate_onto(normalize(hand-elbow),normalize(hand2-elbow2))*(VERTEX-elbow);
			VERTEX=mix(VERTEX,moved,arms_free);
		}
	}
	float pose=max(jump_air,crouch);
	if(amount>.001 || pose>.001 || climbing>.001){
		// The player's jacket hem (bright, just above the hips) stays with the body: swung with a thigh it showed
		// as an orange patch on the back of the leg.
		bool hem=!walking && VERTEX.y>.70 && COLOR.r>.4;
		if(VERTEX.y<.80 && !hem){
			bool lead=VERTEX.x>0.;
			float p=fract(base_phase+(lead?0.:.5));
			vec2 g=leg_pose(gait(p,run)*amount,lead);
			float lift=lead?-rung:rung;
			g=mix(g,vec2(.80,.92)+lift*vec2(.46,.52),climbing);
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
			float twist=-mix(.07,.12,run)*amount*cos(6.28318*base_phase)*upper;
			VERTEX.xz=mat2(vec2(cos(twist),-sin(twist)),vec2(sin(twist),cos(twist)))*VERTEX.xz;
			vec2 hip=vec2(.77,0.);
			float lean=mix(.06,.2,run)*amount+.12*crouch;
			VERTEX.yz=hip+turn(lean*upper)*(VERTEX.yz-hip);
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
	if(swim_blend>0.){
		// Keep the chin up as the torso tips forward and the boots kick back.
		float lower=1.-smoothstep(.75,1.43,VERTEX.y);
		VERTEX.yz=vec2(1.20,0.)+turn(swim_blend*(.23+.73*lower))*(VERTEX.yz-vec2(1.20,0.));
		VERTEX.y+=swim_blend*.11*sin(stroke*2.)*sign(VERTEX.x)*(1.-smoothstep(.1,.7,VERTEX.y));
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
	float pattern=sin(surface_pos.y*32.+1.8*sin(surface_pos.x*4.)+surface_pos.z*4.);
	float grain=smoothstep(.87,.99,pattern)*.025;
	vec3 lit=max(pigment,vec3(.025))*shade*(1.+grain)*mix(vec3(.44,.56,.74),vec3(1.),daylight)+pigment*vec3(.13,.027,0.)*dusk;
	// After dark, about half the windows glow warm: the island's window glass, tagged in the vertex alpha.
	if(windows && daylight<.6 && abs(COLOR.a-.7)<.1){
		vec3 cell=floor(world_pos*vec3(.7,.45,.7));
		float pick=fract(sin(dot(cell,vec3(12.9898,78.233,37.719)))*43758.5453);
		lit=mix(lit,vec3(1.,.78,.42),step(.48,pick)*smoothstep(.6,.15,daylight)*.92);
	}
	if(cavern && dot(world_pos.xz-mouth.xy,mouth.zw)<-1.0){
		float glow=smoothstep(.64,.87,max(pigment.g,pigment.r));
		float wash=.5+.5*sin(world_pos.x*2.+world_pos.z+sin(world_pos.z*3.+TIME)+TIME);
		lit+=vec3(.02,.14,.15)*(.46+.54*wash)*(1.-smoothstep(.4,4.,world_pos.y));
		lit=mix(lit,pigment*1.22,glow);
	}
	ALBEDO=mix(lit,horizon_color(),air(distance(world_pos.xz,CAMERA_POSITION_WORLD.xz)));
}
