shader_type sky;
uniform float daylight = 1.;
uniform float dusk = 0.;
void sky(){
	float h=max(0.,EYEDIR.y);
	vec3 c=mix(vec3(.91,.88,.74),vec3(.50,.77,.84),smoothstep(-.04,.28,h));
	c=mix(c,vec3(.29,.59,.75),smoothstep(.42,1.,h));
	vec2 uv=EYEDIR.xz/max(.04,h);
	float cloud=sin(uv.x*.88+sin(uv.y*.50))+sin(uv.y*1.1+uv.x*.28)+.4*sin(uv.x*2.8-uv.y);
	c=mix(c,vec3(1.,.93,.79),smoothstep(1.26,1.42,cloud)*smoothstep(.025,.18,h)*.56);
	vec2 stars=EYEDIR.xy*210.;
	float speck=step(.992,fract(sin(dot(floor(stars),vec2(12.9898,78.233)))*43758.5453))*(1.-smoothstep(.05,.33,length(fract(stars)-.5)));
	vec3 moonpos=normalize(vec3(-.22,.23,-1.));
	float moon=1.-smoothstep(.019,.022,distance(EYEDIR,moonpos));
	vec3 night=mix(vec3(.125,.195,.29),vec3(.035,.065,.155),smoothstep(0.,.5,h));
	COLOR=mix(night+vec3(.72,.82,.86)*(moon+speck*smoothstep(.01,.16,h)),c,daylight)+vec3(.23,.074,.012)*dusk*(1.-smoothstep(.05,.4,h));
}
