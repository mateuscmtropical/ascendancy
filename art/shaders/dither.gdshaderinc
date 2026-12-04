// Pontilhado Bayer 4x4 dos sumiços no passe opaco: de 0 a 1, um limiar por ponto da tela.
float bayer_4x4(vec2 pixel) {
	int x = int(pixel.x) & 3;
	int y = int(pixel.y) & 3;
	int xor_xy = x ^ y;
	int pattern = (
		((xor_xy & 1) << 3)
		| ((y & 1) << 2)
		| (xor_xy & 2)
		| ((y & 2) >> 1)
	);

	return (float(pattern) + 0.5) / 16.0;
}
