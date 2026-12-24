"""Procedural paints of the hand-finished props (prop_forge.py bakes them into textures).

A Paint is a Cycles material with four readable sockets: colour, roughness, metal and the height of the relief. The patterns
follow the "local" attribute of each piece (its own coordinates in metres before it was placed), so the grain of a board or
the twist of a cord runs along the piece whichever way it lies. finish() adds what makes a painted prop read at a distance:
darker and warmer hollows, pale worn edges and a soft light from above.
"""

import bpy

DEEP = "2B1A14"  # o fundo das frestas: escuro quente, nunca preto


def linear(hex_color: str) -> tuple:
    """sRGB hex -> linear RGB."""
    channels = [int(hex_color[index:index + 2], 16) / 255.0 for index in (0, 2, 4)]

    return tuple(channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4 for channel in channels)


class Paint:
    """Node tree of one paint. The helpers return sockets, so a pattern is written like an expression."""

    def __init__(self, name: str) -> None:
        self.material = bpy.data.materials.new(name)
        self.material.use_nodes = True
        self.tree = self.material.node_tree
        self.tree.nodes.clear()
        self.output = self.tree.nodes.new("ShaderNodeOutputMaterial")
        self.color = self.rgb("BBBBBB")
        self.rough = self.value(0.8)
        self.metal = self.value(0.0)
        self.height = None
        self.relief = 1.0  # metros por unidade da altura
        self._local = None

    # -- nodes --

    def node(self, kind: str, inputs: dict = None, **settings):
        made = self.tree.nodes.new(kind)

        for key, setting in settings.items():
            setattr(made, key, setting)

        for key, given in (inputs or {}).items():
            if isinstance(given, bpy.types.NodeSocket):
                self.tree.links.new(given, made.inputs[key])
            elif given is not None:
                made.inputs[key].default_value = given

        return made

    def value(self, number: float):
        made = self.node("ShaderNodeValue")
        made.outputs[0].default_value = number

        return made.outputs[0]

    def rgb(self, hex_color: str):
        made = self.node("ShaderNodeRGB")
        made.outputs[0].default_value = (*linear(hex_color), 1.0)

        return made.outputs[0]

    def local(self, stretch: tuple = (1.0, 1.0, 1.0), shift: float = 0.0):
        """Coordinates of the piece, stretched per axis (a small number draws the pattern out along that axis)."""
        if self._local is None:
            self._local = self.node("ShaderNodeAttribute", attribute_name="local").outputs["Vector"]

        return self.node("ShaderNodeMapping", {0: self._local, "Location": (shift, shift * 1.7, shift * 0.6), "Scale": stretch}).outputs[0]

    def axis(self, name: str, stretch: tuple = (1.0, 1.0, 1.0)):
        return self.node("ShaderNodeSeparateXYZ", {0: self.local(stretch)}).outputs["XYZ".index(name)]

    def attribute(self, name: str):
        """A number painted per vertex by the model (how far along a tuft, how raw a face is)."""
        return self.node("ShaderNodeAttribute", attribute_name=name).outputs["Factor"]

    def noise(self, scale: float, detail: float = 3.0, stretch: tuple = (1.0, 1.0, 1.0), warp: float = 0.0, shift: float = 0.0, grain: float = 0.5):
        return self.node("ShaderNodeTexNoise", {"Vector": self.local(stretch, shift), "Scale": scale, "Detail": detail, "Roughness": grain, "Distortion": warp}).outputs["Factor"]

    def cells(self, scale: float, stretch: tuple = (1.0, 1.0, 1.0), feature: str = "F1", shift: float = 0.0, output: str = "Distance", loose: float = 1.0):
        """Voronoi: F1 distance (dents, pebbles) or DISTANCE_TO_EDGE (cracks, scales)."""
        return self.node("ShaderNodeTexVoronoi", {"Vector": self.local(stretch, shift), "Scale": scale, "Randomness": loose}, feature=feature).outputs[output]

    def waves(self, scale: float, along: str = "X", warp: float = 0.0, stretch: tuple = (1.0, 1.0, 1.0), detail: float = 2.0, rings: bool = False, profile: str = "SIN"):
        kind = {"wave_type": "RINGS", "rings_direction": along} if rings else {"wave_type": "BANDS", "bands_direction": along}

        return self.node("ShaderNodeTexWave", {"Vector": self.local(stretch), "Scale": scale, "Distortion": warp, "Detail": detail}, wave_profile=profile, **kind).outputs["Factor"]

    def math(self, operation: str, first, second=None, third=None):
        return self.node("ShaderNodeMath", {0: first, 1: second, 2: third}, operation=operation, use_clamp=False).outputs[0]

    def step(self, given, low: float, high: float):
        """0 below `low`, 1 above `high` (or the other way round when low > high), smooth between."""
        flipped = low > high
        made = self.node("ShaderNodeMapRange", {0: given, 1: min(low, high), 2: max(low, high), 3: 1.0 if flipped else 0.0, 4: 0.0 if flipped else 1.0}, interpolation_type="SMOOTHSTEP")

        return made.outputs[0]

    def times(self, first, second):
        return self.math("MULTIPLY", first, second)

    def plus(self, first, second):
        return self.math("ADD", first, second)

    def ramp(self, given, *stops):
        """Colours (hex) along a value: ramp(noise, (0.2, "5A3A22"), (0.8, "A87848"))."""
        made = self.node("ShaderNodeValToRGB", {0: given})
        elements = made.color_ramp.elements

        while len(elements) < len(stops):
            elements.new(0.5)

        for element, (place, hex_color) in zip(elements, stops):
            element.position, element.color = place, (*linear(hex_color), 1.0)

        return made.outputs[0]

    def mix(self, share, first, second, blend: str = "MIX"):
        """Colour `second` over `first` by `share`; hex strings are accepted."""
        first, second = (self.rgb(given) if isinstance(given, str) else given for given in (first, second))

        return self.node("ShaderNodeMix", {0: share, 6: first, 7: second}, data_type="RGBA", blend_type=blend, clamp_factor=True).outputs[2]

    def blend(self, share, first, second):
        """The same for numbers."""
        return self.node("ShaderNodeMix", {0: share, 2: first, 3: second}, data_type="FLOAT", clamp_factor=True).outputs[0]

    # -- what the shape says --

    def edge(self, radius: float, low: float = 0.04, high: float = 0.3):
        """1 on the ridges of the piece within `radius` metres of an edge, 0 on faces and in corners."""
        rounded = self.node("ShaderNodeBevel", {"Radius": radius}, samples=8).outputs[0]
        facing = self.node("ShaderNodeNewGeometry").outputs["Normal"]
        bend = self.math("SUBTRACT", 1.0, self.node("ShaderNodeVectorMath", {0: rounded, 1: facing}, operation="DOT_PRODUCT").outputs["Value"])

        return self.times(self.step(bend, low, high), self.step(self.open(radius * 2.0), 0.35, 0.75))

    def open(self, distance: float):
        """1 in the open, toward 0 the deeper the spot sits between things less than `distance` away."""
        return self.node("ShaderNodeAmbientOcclusion", {"Distance": distance}, samples=16).outputs["AO"]

    def upward(self):
        """1 where the surface looks at the sky, 0 where it looks at the ground."""
        facing = self.node("ShaderNodeSeparateXYZ", {0: self.node("ShaderNodeNewGeometry").outputs["Normal"]}).outputs[2]

        return self.math("MULTIPLY_ADD", facing, 0.5, 0.5)

    # -- the finish --

    def finish(self, hollow: float = 0.05, depth: float = 0.65, worn: str = "FFF2DC", wear: float = 0.5, rim: float = 0.004, lit: float = 0.16, deep: str = DEEP) -> "Paint":
        """hollow: metres within which things shade each other; depth: how dark a hollow gets; worn, wear, rim: colour,
        strength and width of the rubbed edges; lit: how much lighter the top is than the underside."""
        if wear > 0.0:
            rubbed = self.times(self.edge(rim), self.step(self.noise(1.0 / max(rim * 9.0, 0.004), 2.0, shift=3.7), 0.3, 0.55))
            self.color = self.mix(self.times(rubbed, wear), self.color, worn)

        closed = self.math("SUBTRACT", 1.0, self.step(self.open(hollow), 0.1, 0.95))
        self.color = self.mix(self.times(closed, depth), self.color, self.mix(0.75, self.color, deep, "MULTIPLY"))
        self.color = self.mix(1.0, self.color, self.ramp(self.upward(), (0.0, "D2CCDC"), (0.5, "F1EEF0"), (1.0, "FFFFFF")) if lit > 0.0 else "FFFFFF", "MULTIPLY")

        return self

    # -- the bakes --

    def show(self, what: str) -> None:
        """Wire the output for a bake: "color", "surface" (occlusion, roughness, metal in RGB) or "relief"."""
        if what == "relief":
            surface = self.node("ShaderNodeBsdfPrincipled")

            if self.height is not None:
                bump = self.node("ShaderNodeBump", {"Height": self.height, "Distance": self.relief, "Strength": 1.0})
                self.tree.links.new(bump.outputs[0], surface.inputs["Normal"])
        else:
            shown = self.color if what == "color" else self.node("ShaderNodeCombineColor", {0: self.open(0.08), 1: self.rough, 2: self.metal}).outputs[0]
            surface = self.node("ShaderNodeEmission", {"Color": shown})

        self.tree.links.new(surface.outputs[0], self.output.inputs[0])


# ---------- the paints the props share ----------

def wood(name: str, dark: str = "5B3822", mid: str = "8E5D38", light: str = "B98553", rings: float = 1.0, **finish) -> Paint:
    """Sawn or carved wood, grain along local X: broad streaks, fine dark pores and a few long cracks."""
    p = Paint(name)
    streaks = p.noise(26.0 * rings, 3.0, (0.09, 1.0, 1.0), 0.6)
    pores = p.step(p.noise(150.0 * rings, 2.0, (0.035, 1.0, 1.0), 0.2, 5.0), 0.56, 0.68)
    cracks = p.step(p.cells(30.0 * rings, (0.05, 1.0, 1.0), "DISTANCE_TO_EDGE", 2.0), 0.035, 0.0)
    p.color = p.ramp(streaks, (0.3, dark), (0.5, mid), (0.68, light))
    p.color = p.mix(p.times(pores, 0.45), p.color, dark)
    p.color = p.mix(p.times(cracks, 0.7), p.color, DEEP)
    p.rough = p.blend(streaks, 0.85, 0.68)
    p.height = p.math("SUBTRACT", p.times(streaks, 0.6), p.plus(p.times(pores, 0.35), p.times(cracks, 0.9)))
    p.relief = 0.0016

    return p.finish(**{"worn": "E3B98A", "wear": 0.6, **finish})


def leather(name: str, dark: str = "4A2A1B", mid: str = "7A4A2C", light: str = "A56C42", pebbles: float = 260.0, **finish) -> Paint:
    """Worn leather: pebbled skin, soft creases, the high spots rubbed pale."""
    p = Paint(name)
    skin = p.cells(pebbles, feature="SMOOTH_F1")
    stains = p.noise(22.0, 4.0, warp=0.4)
    creases = p.step(p.cells(38.0, (1.0, 0.6, 1.0), "DISTANCE_TO_EDGE", 4.0), 0.05, 0.0)
    p.color = p.mix(p.times(creases, 0.4), p.ramp(stains, (0.3, dark), (0.52, mid), (0.72, light)), dark)
    p.rough = p.blend(stains, 0.72, 0.5)
    p.height = p.math("SUBTRACT", p.times(skin, -0.35), p.times(creases, 0.5))
    p.relief = 0.0012

    return p.finish(**{"worn": "D9A777", "wear": 0.7, **finish})


def metal(name: str, dark: str = "3B4150", mid: str = "6C7686", light: str = "A7B1BF", hammered: float = 90.0, rust: float = 0.0, shine: float = 0.42, **finish) -> Paint:
    """Forged metal: hammer dents, tarnish in the hollows, bright rubbed edges; rust 0..1 spreads from the hollows."""
    p = Paint(name)
    dents = p.cells(hammered, feature="SMOOTH_F1")
    cloud = p.noise(30.0, 4.0, warp=0.5)
    scratches = p.step(p.noise(240.0, 1.0, (0.04, 1.0, 0.6), 0.0, 8.0), 0.6, 0.7)
    p.color = p.mix(p.times(scratches, 0.35), p.ramp(p.plus(p.times(cloud, 0.7), p.times(dents, 0.45)), (0.28, dark), (0.52, mid), (0.82, light)), light)
    p.rough = p.blend(cloud, shine + 0.14, shine - 0.1)
    p.metal = p.value(1.0)

    if rust > 0.0:
        eaten = p.step(p.plus(p.noise(48.0, 5.0, warp=0.8, shift=6.0), p.times(p.math("SUBTRACT", 1.0, p.open(0.03)), 0.35)), 0.72 - rust * 0.3, 0.86 - rust * 0.3)
        p.color = p.mix(p.times(eaten, 0.85), p.color, p.ramp(p.noise(120.0, 3.0), (0.3, "5A2C18"), (0.7, "A35A2A")))
        p.rough = p.blend(eaten, p.rough, 0.9)
        p.metal = p.math("SUBTRACT", 1.0, p.times(eaten, 0.9))

    p.height = p.math("SUBTRACT", p.times(dents, 0.5), p.times(scratches, 0.12))
    p.relief = 0.0014

    return p.finish(**{"worn": "E9F0F6", "wear": 0.8, "lit": 0.0, **finish})


def gold(name: str, **finish) -> Paint:
    return metal(name, "7A4B16", "C98F2C", "F0CE6A", shine=0.34, **{"worn": "FFF0B4", "deep": "4A2208", **finish})


def linen(name: str, dark: str = "B9A98C", mid: str = "DDD1B8", light: str = "F4ECDA", weave: float = 520.0, **finish) -> Paint:
    """Woven cloth: threads over and under along local X and Y, slubs, soft stains."""
    p = Paint(name)
    warp = p.waves(weave / 6.28, "X", 0.4, detail=1.0)
    weft = p.waves(weave / 6.28, "Y", 0.4, detail=1.0)
    threads = p.math("MAXIMUM", warp, weft)
    slubs = p.step(p.noise(90.0, 2.0, (0.12, 1.0, 1.0)), 0.55, 0.72)
    p.color = p.mix(p.times(p.math("SUBTRACT", 1.0, threads), 0.4), p.ramp(p.noise(16.0, 4.0, warp=0.5), (0.3, dark), (0.52, mid), (0.72, light)), dark)
    p.color = p.mix(p.times(slubs, 0.3), p.color, light)
    p.rough = p.value(0.92)
    p.height = p.plus(p.times(threads, 0.5), p.times(slubs, 0.25))
    p.relief = 0.0009

    return p.finish(**{"worn": "FFFBEF", "wear": 0.35, "deep": "5A4632", **finish})


def bone(name: str, dark: str = "B08D5C", mid: str = "E2CFA5", light: str = "F7EFD8", **finish) -> Paint:
    """Old bone or ivory along local X: fine lengthwise lines, stains and hairline cracks."""
    p = Paint(name)
    lines = p.noise(120.0, 2.0, (0.05, 1.0, 1.0), 0.3)
    stains = p.noise(20.0, 4.0, warp=0.6)
    cracks = p.step(p.cells(26.0, (0.18, 1.0, 1.0), "DISTANCE_TO_EDGE", 3.0), 0.022, 0.0)
    p.color = p.ramp(p.plus(p.times(stains, 0.7), p.times(lines, 0.3)), (0.32, dark), (0.5, mid), (0.66, light))
    p.color = p.mix(p.times(cracks, 0.55), p.color, "6B4A2C")
    p.rough = p.blend(stains, 0.62, 0.4)
    p.height = p.math("SUBTRACT", p.times(lines, 0.35), p.times(cracks, 0.8))
    p.relief = 0.0011

    return p.finish(**{"worn": "FFFBEE", "wear": 0.4, "deep": "5C3A22", **finish})
