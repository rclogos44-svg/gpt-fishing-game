shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int part = 0;
uniform vec2 heat;
uniform vec2 fish_pos;
uniform vec2 tool_pos;
uniform vec3 mesh_center;
uniform vec3 mesh_size;
uniform float lift;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=VERTEX;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 paint=1.055*pow(max(COLOR.rgb,vec3(.0)),vec3(1./2.4))-.055;
	vec3 normal=normalize(n);
	float light=dot(normal,normalize(vec3(-.55,.88,.4)));
	vec3 shade=mix(vec3(.61,.66,.74),vec3(1.06,1.,.91),smoothstep(-.45,.8,light));
	if(part==0){
		vec2 d=p.xz-fish_pos;
		float shadow=exp(-dot(d*d,vec2(2.6,12.)))*(.58-.28*lift);
		vec2 s=p.xz-tool_pos;
		shadow+=.26*exp(-dot(s*s,vec2(12.,14.)));
		paint*=1.-shadow;
		if(p.y<.005 && p.y>-.11 && p.x<.3){
			paint+=vec3(.21,.057,.009)*(.72+.28*sin(TIME*4.+p.z*6.+p.x*3.));
		}
	}else if(part==1){
		vec3 q=(p-mesh_center)/max(mesh_size,vec3(.001));
		float browning=mix(heat.x,heat.y,smoothstep(-.08,.08,q.z));
		float marks=smoothstep(.86,.93,cos(37.*q.x+4.*q.y))*(1.-smoothstep(.24,.37,abs(q.x)));
		vec3 toasted=vec3(.76,.395,.135)*(.58+.76*paint.g)+paint*.18;
		paint=mix(paint,toasted,browning*.91);
		paint*=1.-marks*.58*smoothstep(.38,1.,browning);
	}else{
		paint+=vec3(.13)*smoothstep(.8,1.,sin(p.z*9.+tool_pos.x*2.));
	}
	ALBEDO=paint*shade;
}
