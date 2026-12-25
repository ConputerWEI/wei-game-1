shader_type canvas_item;

// 只在立绘边沿收墨。眼睛和嘴用独立绘制的表情帧切换。
void fragment() {
	vec2 p = fract(UV * 3.0);
	float ink = smoothstep(0.006,0.07,p.x) * smoothstep(0.002,0.09,1.0-p.x);
	ink *= smoothstep(0.004,0.025,p.y) * smoothstep(0.035,0.23,1.0-p.y);
	COLOR.a *= ink;
}
