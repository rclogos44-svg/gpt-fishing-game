shader_type spatial;
// The lighthouse beam: a soft additive cone, bright at the lamp and fading out along its length and at its edge.
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0,.86,.55,1.0);
uniform float strength = .45;
varying float edge;
void vertex(){
	edge=abs(dot(normalize((MODELVIEW_MATRIX*vec4(NORMAL,0.)).xyz),normalize(-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz)));
}
void fragment(){
	float along=UV.y;
	ALBEDO=tint.rgb*strength*pow(along,1.2)*smoothstep(.05,.6,edge);
}
