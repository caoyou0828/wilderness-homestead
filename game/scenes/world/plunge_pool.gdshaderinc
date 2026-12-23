// 瀑布口仍取 B 样条河道。石壁下的潭身沿椭圆岸线收圆，避免十字形的格心采样。
// 参数以世界像素计，与 RiverChannel.pool_depth 保持一致。
uniform vec2 pool_center=vec2(-4096.0);

float pool_depth(vec2 offset,float channel_depth) {
	if (abs(offset.x)>125.0 || abs(offset.y)>90.0) { return channel_depth; }
	float basin=(1.0-length(offset/vec2(103.5,76.0)))*81.0;
	float throat=smoothstep(-82.0,-56.0,offset.y);
	return mix(channel_depth,basin,throat);
}
