shader_type canvas_item;

// 九宫格中的陶掌柜本是笑脸。谈到报丧时闭口，只有髭须下方随台词微动。
// 坐标相对单幅 418 像素图，睁眼、眨眼沿用同一组锚点。
uniform float reserve : hint_range(0.0,1.0) = 0.0;

void fragment() {
	vec2 p = fract(UV * 3.0);
	float ink = smoothstep(0.006,0.07,p.x) * smoothstep(0.002,0.09,1.0-p.x);
	ink *= smoothstep(0.004,0.025,p.y) * smoothstep(0.035,0.23,1.0-p.y);
	if (reserve > 0.0) {
		vec2 face = p * 418.0;
		float x = (face.x - 256.0) / 29.0;
		float y = face.y - 150.0;
		float weight = reserve * (1.0 - smoothstep(0.60,1.0,abs(x)));
		float fade = 1.0 - smoothstep(2.0,28.0,abs(y));
		float offset = 9.2 * clamp(y / 1.35,-1.0,1.0) - 1.3 - 1.5 * x*x;
		vec2 sample_at = UV + vec2(0.0,weight * fade * offset / 1254.0);
		vec4 lip = texture(TEXTURE,sample_at);
		float shade = weight * (1.0 - smoothstep(0.5,2.0,abs(y)));
		COLOR.rgb = mix(lip.rgb,vec3(0.18,0.085,0.05),0.84 * shade);
	}
	COLOR.a *= ink;
}
