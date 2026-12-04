shader_type canvas_item;

uniform sampler2D cleaned_pose : filter_nearest, repeat_disable;
uniform vec2 atlas_cell;
uniform vec2 pose_origin;
uniform vec4 repair_bounds;
uniform float max_channel;
uniform bool use_exact_mask = false;
uniform sampler2D exact_mask : filter_nearest, repeat_disable;
uniform vec2 mask_cell;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Use the atlas' integer texels on either facing direction, not screen coordinates.
	ivec2 texel = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	vec4 pixel = texelFetch(TEXTURE, texel, 0);
	vec2 local = vec2(texel) - atlas_cell;
	if (pixel.a * 255.0 < 0.5 && all(greaterThanEqual(local, repair_bounds.xy))
			&& all(lessThan(local, repair_bounds.zw))) {
		ivec2 donor = ivec2(local + pose_origin);
		vec4 repaired = texelFetch(cleaned_pose, donor, 0);
		if ((!use_exact_mask || texelFetch(exact_mask, ivec2(local + mask_cell), 0).r > 0.5)
			&& repaired.a > 0.96 && max(max(repaired.r, repaired.g), repaired.b) <= max_channel) {
			pixel = repaired;
		}
	}
	COLOR = pixel * tint;
}
