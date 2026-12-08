shader_type spatial;
render_mode unshaded;
#include "res://assets/horizon.gdshaderinc"
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	// Haze by where the sight line met the sea surface, so the floor seen through far water, or past the sea's edge, fades exactly like the water.
	float eye=max(CAMERA_POSITION_WORLD.y,.1);
	float crossing=distance(world.xz,CAMERA_POSITION_WORLD.xz)*eye/(eye-world.y);
	// Linear #347780.
	ALBEDO=mix(vec3(.0343,.1845,.2158),horizon_color(),horizon_haze(crossing));
}
