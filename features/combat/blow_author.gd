class_name BlowAuthor
extends RefCounted
## Quem deu um golpe, a partir do context de Destruction.strike: o golpe chega com o nó que o soltou
## (o jogador no soco, a magia no corte e na explosão, a bola no voo dela, o bicho na mordida e o
## arqueiro na flecha). Sobe da bola para quem a jogou e da magia para o dono dela, até achar o
## jogador ou o bicho; sem nenhum dos dois, o próprio context.


static func of(context: Node) -> Node:
	var node: Node = context.live_caster() if context is Fireball else context

	while node != null and not (node is PlayerController or node is Creature):
		node = node.get_parent()

	return node if node != null else context
