shader_type canvas_item;
render_mode unshaded;
// 只出颜色与透明度，不拷贝屏幕。檐下冷影与沿街光斑分开，UI 在上层。
void fragment() {
	vec2 edge = abs(UV * 2.0 - 1.0);
	float corners = smoothstep(0.39,1.85,dot(edge,edge));
	float bank = smoothstep(0.65,1.02,UV.y);
	float dust = (1.0-smoothstep(0.0,0.47,UV.y)) * (1.0-edge.x*edge.x);
	vec3 night = vec3(0.052,0.061,0.126);
	float shade = 0.38*corners+0.26*bank;
	float mist = 0.175*dust;
	COLOR = vec4(mix(night,vec3(1.0,0.82,0.58),mist/(0.0001+shade+mist)),shade+mist);
}
