// Queda da árvore que o vento de uma explosão derruba (WildsTreeFalls), feita na placa: a instância
// guarda a árvore já deitada, e o INSTANCE_CUSTOM, como ela caiu até ali. Sem TREE_FALLS definido, a
// árvore fica como está e nada disto custa.

#ifdef TREE_FALLS
// Segundos no relógio das quedas (WildsTreeFalls.CLOCK_NAME).
global uniform float tree_fall_clock;
// Quanto o pé sobe ao deitar (o tronco apoia no chão), no tamanho do modelo.
uniform float fall_lift = 0.0;
const float FALL_BOUNCE_SECONDS = 0.7;
const float FALL_BOUNCE_SHARE = 0.05;


// 0 em pé, 1 deitada: o vento arranca, o peso acelera, o chão devolve um quique.
float fall_share(float age, float seconds) {
	float progress = clamp(age / seconds, 0.0, 1.0);
	float after = clamp((age - seconds) / FALL_BOUNCE_SECONDS, 0.0, 1.0);
	float bounce = sin(after * PI) * (1.0 - after) * FALL_BOUNCE_SHARE;

	return progress * 0.2 + progress * progress * progress * 0.8 - bounce;
}


mat3 turn_around(vec3 axis, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec3 t = axis * (1.0 - c);

	return mat3(
		vec3(t.x * axis.x + c, t.x * axis.y + s * axis.z, t.x * axis.z - s * axis.y),
		vec3(t.y * axis.x - s * axis.z, t.y * axis.y + c, t.y * axis.z + s * axis.x),
		vec3(t.z * axis.x + s * axis.y, t.z * axis.y - s * axis.x, t.z * axis.z + c)
	);
}
#endif


// A matriz da árvore agora. fall: x e z do eixo deitado (o comprimento é o ângulo até deitar), o
// instante em que começa a cair e quanto leva (0 na que não cai).
mat4 fallen_matrix(mat4 lying, vec4 fall) {
#ifdef TREE_FALLS
	float left = fall.w > 0.0 ? 1.0 - fall_share(max(tree_fall_clock - fall.z, 0.0), fall.w) : 0.0;
	float angle = length(fall.xy);
	vec3 axis = angle > 0.0001 ? vec3(fall.x, 0.0, fall.y) / angle : vec3(1.0, 0.0, 0.0);
	mat3 basis = turn_around(axis, -angle * left) * mat3(lying);
	vec3 foot = lying[3].xyz;

	foot.y -= fall_lift * length(lying[1].xyz) * left;

	return mat4(vec4(basis[0], 0.0), vec4(basis[1], 0.0), vec4(basis[2], 0.0), vec4(foot, 1.0));
#else
	return lying;
#endif
}


// Leva o vértice (no modelo) da árvore deitada para onde ela está caindo.
void fall_with_tree(mat4 lying, mat4 placed, inout vec3 vertex, inout vec3 normal) {
#ifdef TREE_FALLS
	// A que já quebrou está encolhida a nada, e essa matriz não tem inversa.
	if (determinant(mat3(lying)) > 0.0) {
		mat3 to_model = inverse(mat3(lying));

		vertex = to_model * (mat3(placed) * vertex + placed[3].xyz - lying[3].xyz);
		normal = normalize(to_model * (mat3(placed) * normal));
	}
#endif
}
