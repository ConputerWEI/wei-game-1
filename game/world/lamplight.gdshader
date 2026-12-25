shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// 光斑贴在灯罩前方，受房柱、人物与摊伞的深度遮挡。
varying float phase;
void vertex() {
	phase = MODEL_MATRIX[3].x * 17.31;
}
void fragment() {
	vec2 delta = UV*2.0-1.0;
	float r = max(0.0,1.0-dot(delta,delta));
	float ember = r*r*r;
	float breath = 0.95 + 0.045*sin(1.88*TIME+phase) + 0.022*cos(4.51*TIME+phase);
	ALBEDO = vec3(1.0,0.37,0.067);
	ALPHA = (0.16*ember+0.39*pow(ember,10.0))*breath;
}
