shader_type sky;
void sky(){
	float h=max(0.,EYEDIR.y);
	vec3 c=mix(vec3(.91,.88,.74),vec3(.50,.77,.84),smoothstep(-.04,.28,h));
	c=mix(c,vec3(.29,.59,.75),smoothstep(.42,1.,h));
	vec2 uv=EYEDIR.xz/max(.04,h);
	float cloud=sin(uv.x*.88+sin(uv.y*.50))+sin(uv.y*1.1+uv.x*.28)+.4*sin(uv.x*2.8-uv.y);
	c=mix(c,vec3(1.,.93,.79),smoothstep(1.26,1.42,cloud)*smoothstep(.025,.18,h)*.56);
	COLOR=c;
}
