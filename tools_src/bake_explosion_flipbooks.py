"""Assa os flipbooks da explosão lendária: fogo e fumaça simulados no Mantaflow e renderizados no
Cycles (CPU) com câmera ortográfica, um elemento centrado por atlas de 8x8 quadros.

Uso (Blender 5.x):
    blender -b --factory-startup -P tools_src/bake_explosion_flipbooks.py -- [nomes...] \
        [--work=<pasta do cache>] [--quality=previa|rascunho|final] [--keep-cache]
        [--preview=<quadros>]

--preview=sim simula tudo e grava só uns oito quadros espalhados, inteiros e lado a lado, em
<pasta do cache>/<nome>_previa.png (para afinar a simulação sem esperar o atlas).

Sem nomes, assa todos: fireball (bola de fogo que esfria em fumaça), cap (miolo do chapéu do
cogumelo: coluna que espalha debaixo de um teto, em loop), stem (coluna subindo, em loop), dust
(novelo de poeira rente ao chão) e smoke (novelo de fumaça quente fervendo no lugar, em loop). Saída em art/vfx/flipbooks/<nome>.png.

Cada atlas é um mapa de dados, não uma imagem pronta (a cor vem de gradiente no jogo, em
art/shaders/flipbook_smoke.gdshader):
    R = fumaça branca iluminada de cima (raiz quadrada da luminância)
    G = calor (raiz quadrada do brilho do fogo visto através da fumaça)
    B = fumaça branca iluminada pela direita (para o sol do jogo puxar a luz de lado)
    A = opacidade
Tudo é determinístico: nenhuma fonte de acaso além das sementes fixas abaixo.
"""

import math
import os
import shutil
import sys
import tempfile
import time

import bpy
import numpy as np

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT_FOLDER = os.path.join(REPO, "art", "vfx", "flipbooks")
GRID = 8
FRAME_COUNT = GRID * GRID
TURBULENCE_SEED = 7
NOISE_SEED_OFFSET = (3.1, 7.7, 1.3)

SUN_STRENGTH = 4.0
AMBIENT_STRENGTH = 0.3
# Brilho do fogo: quanto vale a chama e quanto vale a fumaça ainda quente.
FLAME_GLOW = 2.5
HEAT_GLOW = 0.35
SMOKE_HEAT_GLOW = 0.6
MIN_ALPHA = 0.03

QUALITY = {
    "previa": dict(resolution_scale=0.45, samples=8),
    "rascunho": dict(resolution_scale=0.6, samples=12),
    "final": dict(resolution_scale=0.75, samples=14),
}

# Cada elemento: domínio (tamanho x, y, z em unidades do Blender, com o chão em z=0), resolução
# da simulação, primeiro quadro e passo dos quadros que viram atlas, quadros a mais para fechar o
# loop, lado do quadro em pixels, densidade no render e quantas vezes a gravidade da Terra.
SPECS = {
    "fireball": dict(
        domain=(9.0, 9.0, 9.0),
        resolution=128,
        cell=384,
        first=2,
        step=1.25,
        loop=0,
        heat=True,
        density=7.0,
        gravity=5.0,
        build="build_fireball",
    ),
    "cap": dict(
        domain=(12.0, 12.0, 6.0),
        resolution=176,
        cell=384,
        first=70,
        step=1.0,
        loop=28,
        heat=True,
        density=9.0,
        gravity=30.0,
        build="build_cap",
    ),
    "stem": dict(
        domain=(5.0, 5.0, 10.0),
        resolution=128,
        cell=256,
        first=60,
        step=1.0,
        loop=28,
        heat=True,
        density=8.0,
        gravity=30.0,
        build="build_stem",
    ),
    "dust": dict(
        domain=(10.0, 10.0, 6.0),
        resolution=112,
        cell=256,
        first=2,
        step=1.2,
        loop=0,
        heat=False,
        density=5.0,
        gravity=5.0,
        build="build_dust",
    ),
    "smoke": dict(
        domain=(7.0, 7.0, 7.0),
        resolution=96,
        cell=256,
        first=50,
        step=1.0,
        loop=28,
        heat=True,
        density=7.0,
        gravity=8.0,
        build="build_smoke",
    ),
}


# Raio e deslocamento de cada esfera do cacho que solta a bola de fogo.
FIREBALL_LOBES = (
    (0.8, (0.0, 0.0, 0.0)),
    (0.55, (0.62, 0.21, 0.35)),
    (0.5, (-0.55, 0.3, -0.2)),
    (0.45, (0.1, -0.6, 0.45)),
    (0.42, (-0.25, -0.35, -0.55)),
    (0.4, (0.35, 0.5, -0.4)),
    (0.38, (-0.4, -0.1, 0.62)),
)


# --- cena e simulação ------------------------------------------------------------------------


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    scene = bpy.context.scene

    scene.unit_settings.system = "METRIC"
    scene.render.fps = 24

    return scene


def add_domain(spec, cache_folder, frame_end, **settings):
    """Caixa do gás com o chão em z=0; settings sobrepõe os padrões do domínio."""
    size = spec["domain"]

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, size[2] * 0.5))

    domain_object = bpy.context.object
    domain_object.name = "Domain"
    domain_object.scale = size
    bpy.ops.object.transform_apply(scale=True)

    modifier = domain_object.modifiers.new("Fluid", "FLUID")
    modifier.fluid_type = "DOMAIN"

    domain = modifier.domain_settings
    domain.domain_type = "GAS"
    domain.resolution_max = max(32, int(spec["resolution"] * spec["resolution_scale"]))
    domain.use_adaptive_domain = False
    domain.use_noise = False
    domain.cache_type = "ALL"
    domain.cache_data_format = "OPENVDB"
    domain.cache_directory = cache_folder
    domain.cache_frame_start = 1
    domain.cache_frame_end = frame_end
    domain.vorticity = 0.25
    domain.cfl_condition = 2.0
    domain.timesteps_max = 8
    domain.use_collision_border_bottom = True

    for side in ("front", "back", "left", "right", "top"):
        setattr(domain, "use_collision_border_" + side, False)

    for name, value in settings.items():
        setattr(domain, name, value)

    return domain_object


def add_noise_texture(name, scale):
    texture = bpy.data.textures.new(name, "CLOUDS")

    texture.noise_scale = scale
    texture.noise_depth = 2

    return texture


def add_flow(mesh_object, flow_type, **settings):
    """Faz do objeto uma fonte de gás; settings sobrepõe os padrões da fonte."""
    modifier = mesh_object.modifiers.new("Fluid", "FLUID")
    modifier.fluid_type = "FLOW"

    flow = modifier.flow_settings
    flow.flow_type = flow_type
    flow.flow_behavior = "INFLOW"
    flow.surface_distance = 0.5
    flow.volume_density = 1.0
    flow.subframes = 1

    for name, value in settings.items():
        setattr(flow, name, value)

    mesh_object.hide_render = True

    return flow


def emit_between(flow, first_frame, last_frame):
    """A fonte só solta gás entre os dois quadros (rajada)."""
    for frame, is_emitting in ((first_frame - 1, False), (first_frame, True), (last_frame + 1, False)):
        flow.use_inflow = is_emitting
        flow.keyframe_insert("use_inflow", frame=max(frame, 0))


def add_sphere(radius, location, scale=(1.0, 1.0, 1.0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=radius, location=location)

    sphere = bpy.context.object
    sphere.scale = scale

    return sphere


def add_turbulence(location, strength, size, flow=0.0):
    bpy.ops.object.effector_add(type="TURBULENCE", location=location)

    field = bpy.context.object.field
    field.strength = strength
    field.size = size
    field.flow = flow
    field.seed = TURBULENCE_SEED
    field.noise = 0.0

    return field


def build_fireball(spec, cache_folder, frame_end):
    """Rajada de combustível para fora de uma esfera: bola de fogo que rola, apaga e vira fumaça."""
    center = (0.0, 0.0, spec["domain"][2] * 0.36)
    domain_object = add_domain(
        spec,
        cache_folder,
        frame_end,
        alpha=0.1,
        beta=1.4,
        vorticity=0.9,
        burning_rate=0.32,
        flame_smoke=1.6,
        flame_vorticity=1.5,
        flame_ignition=1.2,
        flame_max_temp=2.6,
        time_scale=1.0,
        timesteps_min=2,
        use_collision_border_bottom=False,
    )
    noise = add_noise_texture("BurstNoise", 0.55)

    # Um cacho de esferas desiguais em vez de uma só: a bola já nasce torta, sem simetria.
    for radius, offset in FIREBALL_LOBES:
        location = (center[0] + offset[0], center[1] + offset[1], center[2] + offset[2])
        burst = add_flow(
            add_sphere(radius, location),
            "BOTH",
            density=1.0,
            fuel_amount=2.0,
            temperature=2.2,
            use_initial_velocity=True,
            velocity_normal=6.0 + radius * 4.0,
            use_texture=True,
            noise_texture=noise,
            texture_size=1.0,
            texture_offset=NOISE_SEED_OFFSET[0] + radius,
        )

        emit_between(burst, 1, 6)

    add_turbulence(center, 4.0, 0.7, 0.4)

    return domain_object


def build_cap(spec, cache_folder, frame_end):
    """Chapéu do cogumelo parado no lugar, para tocar em loop: a mesma coluna quente de
    build_stem, mas num domínio largo de teto fechado. O gás bate no teto, espalha para os lados
    e enrola na beirada antes de sair pelas laterais abertas."""
    domain_object = add_domain(
        spec,
        cache_folder,
        frame_end,
        alpha=0.05,
        beta=0.9,
        vorticity=0.4,
        burning_rate=0.5,
        flame_smoke=1.6,
        flame_max_temp=2.0,
        time_scale=1.0,
        use_collision_border_top=True,
        use_dissolve_smoke=True,
        dissolve_speed=45,
        use_dissolve_smoke_log=False,
    )

    add_flow(
        add_sphere(0.8, (0.0, 0.0, 0.6), (1.0, 1.0, 0.6)),
        "BOTH",
        density=1.0,
        fuel_amount=0.8,
        temperature=1.8,
        use_initial_velocity=True,
        velocity_coord=(0.0, 0.0, 2.0),
        use_texture=True,
        noise_texture=add_noise_texture("JetNoise", 0.35),
        texture_size=1.0,
        texture_offset=NOISE_SEED_OFFSET[1],
    )
    add_turbulence((0.0, 0.0, 4.0), 0.8, 1.0, 0.5)

    return domain_object


def build_stem(spec, cache_folder, frame_end):
    """Coluna contínua de fumaça quente subindo do chão e saindo pelo topo aberto."""
    domain_object = add_domain(
        spec,
        cache_folder,
        frame_end,
        alpha=0.05,
        beta=0.9,
        vorticity=0.4,
        burning_rate=0.5,
        flame_smoke=1.6,
        flame_max_temp=2.0,
        time_scale=1.0,
    )

    add_flow(
        add_sphere(0.55, (0.0, 0.0, 0.5), (1.0, 1.0, 0.6)),
        "BOTH",
        density=1.0,
        fuel_amount=0.8,
        temperature=1.8,
        use_initial_velocity=True,
        velocity_coord=(0.0, 0.0, 2.0),
        use_texture=True,
        noise_texture=add_noise_texture("StemNoise", 0.35),
        texture_size=1.0,
        texture_offset=NOISE_SEED_OFFSET[2],
    )
    add_turbulence((0.0, 0.0, 5.0), 0.8, 1.0, 0.5)

    return domain_object


def build_dust(spec, cache_folder, frame_end):
    """Novelo de poeira fria soprado para os lados rente ao chão: nasce baixo e encorpa."""
    domain_object = add_domain(
        spec,
        cache_folder,
        frame_end,
        alpha=0.0,
        beta=0.6,
        vorticity=0.5,
        time_scale=1.0,
    )
    burst = add_flow(
        add_sphere(1.1, (0.0, 0.0, 0.75), (1.0, 1.0, 0.55)),
        "SMOKE",
        density=1.3,
        temperature=0.15,
        use_initial_velocity=True,
        velocity_normal=3.4,
        velocity_coord=(0.0, 0.0, 0.6),
        use_texture=True,
        noise_texture=add_noise_texture("DustNoise", 0.4),
        texture_size=1.0,
        texture_offset=NOISE_SEED_OFFSET[0],
    )

    emit_between(burst, 1, 6)
    add_turbulence((0.0, 0.0, 1.5), 1.2, 0.8)

    return domain_object


def build_smoke(spec, cache_folder, frame_end):
    """Novelo que ferve no lugar: fonte fraca, fumaça que se dissolve e vento turbulento."""
    center = (0.0, 0.0, spec["domain"][2] * 0.45)
    domain_object = add_domain(
        spec,
        cache_folder,
        frame_end,
        alpha=0.0,
        beta=0.12,
        vorticity=0.5,
        use_dissolve_smoke=True,
        dissolve_speed=18,
        use_dissolve_smoke_log=False,
        time_scale=1.0,
        use_collision_border_bottom=False,
    )

    add_flow(
        add_sphere(1.25, center),
        "SMOKE",
        density=0.55,
        temperature=1.0,
        use_initial_velocity=True,
        velocity_normal=2.5,
        use_texture=True,
        noise_texture=add_noise_texture("SmokeNoise", 0.5),
        texture_size=1.0,
        texture_offset=NOISE_SEED_OFFSET[1],
    )
    add_turbulence(center, 12.0, 0.9, 0.5)

    return domain_object


def bake_simulation(scene, domain_object, frame_end):
    scene.frame_start = 1
    scene.frame_end = frame_end
    bpy.context.view_layer.objects.active = domain_object
    domain_object.select_set(True)

    with bpy.context.temp_override(object=domain_object, active_object=domain_object):
        bpy.ops.fluid.bake_all()


# --- render ----------------------------------------------------------------------------------


def volume_material(density):
    """Fumaça branca que espalha a luz, com o fogo (grades flame e temperature) brilhando só no
    canal verde: junto das luzes coloridas, um render só entrega os três canais do atlas."""
    material = bpy.data.materials.new("Gas")
    material.use_nodes = True

    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.clear()

    output = nodes.new("ShaderNodeOutputMaterial")
    volume = nodes.new("ShaderNodeVolumePrincipled")
    flame = nodes.new("ShaderNodeAttribute")
    heat = nodes.new("ShaderNodeAttribute")
    smoke_heat = nodes.new("ShaderNodeAttribute")
    glow = nodes.new("ShaderNodeMath")
    smoke_glow = nodes.new("ShaderNodeMath")
    total = nodes.new("ShaderNodeMath")

    volume.inputs["Density"].default_value = density
    volume.inputs["Density Attribute"].default_value = "density"
    volume.inputs["Anisotropy"].default_value = 0.35
    volume.inputs["Blackbody Intensity"].default_value = 0.0
    volume.inputs["Color"].default_value = (0.92, 0.92, 0.92, 1.0)
    volume.inputs["Emission Color"].default_value = (0.0, 1.0, 0.0, 1.0)
    flame.attribute_name = "flame"
    heat.attribute_name = "temperature"
    glow.operation = "MULTIPLY"
    glow.inputs[1].default_value = HEAT_GLOW
    total.operation = "MULTIPLY_ADD"
    total.inputs[1].default_value = FLAME_GLOW
    smoke_heat.attribute_name = "heat"
    smoke_glow.operation = "MULTIPLY_ADD"
    smoke_glow.inputs[1].default_value = SMOKE_HEAT_GLOW
    links.new(heat.outputs["Fac"], glow.inputs[0])
    links.new(smoke_heat.outputs["Fac"], smoke_glow.inputs[0])
    links.new(glow.outputs["Value"], smoke_glow.inputs[2])
    links.new(flame.outputs["Fac"], total.inputs[0])
    links.new(smoke_glow.outputs["Value"], total.inputs[2])
    links.new(total.outputs["Value"], volume.inputs["Emission Strength"])
    links.new(volume.outputs["Volume"], output.inputs["Volume"])

    return material


def add_sun(name, elevation_degrees, azimuth_degrees, strength, color):
    """Sol vindo do azimute dado (0 = da câmera, 90 = da direita de quem olha)."""
    data = bpy.data.lights.new(name, "SUN")
    sun = bpy.data.objects.new(name, data)
    tilt = math.radians(90.0 - elevation_degrees)

    data.energy = strength
    data.color = color
    data.angle = math.radians(8.0)
    sun.rotation_euler = (tilt, 0.0, math.radians(azimuth_degrees))
    bpy.context.scene.collection.objects.link(sun)

    return sun


def setup_render(scene, spec, width, height, view_height):
    """Câmera ortográfica de frente (olhando +Y), enquadrando o domínio inteiro na largura."""
    camera_data = bpy.data.cameras.new("Camera")
    camera = bpy.data.objects.new("Camera", camera_data)
    size = spec["domain"]

    camera_data.type = "ORTHO"
    camera_data.ortho_scale = view_height
    camera_data.clip_end = 200.0
    camera.location = (0.0, -40.0, size[2] * 0.5)
    camera.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    scene.collection.objects.link(camera)
    scene.camera = camera

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = spec["samples"]
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.use_denoising = True
    scene.cycles.seed = 11
    scene.cycles.volume_step_rate = 1.0
    scene.cycles.volume_max_steps = 256
    scene.cycles.volume_bounces = 2
    scene.cycles.max_bounces = 4
    scene.render.film_transparent = True
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "32"
    scene.view_settings.view_transform = "Standard"

    # Céu magenta: clareia a fumaça nos canais das duas luzes e deixa o verde só para o fogo.
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (1.0, 0.0, 1.0, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = AMBIENT_STRENGTH
    scene.world = world


def render_pixels(scene, path):
    """Renderiza o quadro atual e devolve (altura, largura, 4) em float linear, linha 0 no topo."""
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)

    image = bpy.data.images.load(path)
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)

    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)

    return pixels.reshape(height, width, 4)[::-1]


def render_frame(scene, frame, work_folder):
    """Um quadro num render só: R = luz de cima, G = calor, B = luz da direita, A = opacidade."""
    scene.frame_set(frame)

    packed = render_pixels(scene, os.path.join(work_folder, "pass.exr")).copy()
    alpha = np.clip(packed[..., 3], 0.0, 1.0)

    # A fumaça sai pré-multiplicada; o brilho do fogo não (ele soma por cima).
    packed[..., 0] /= np.maximum(alpha, MIN_ALPHA)
    packed[..., 2] /= np.maximum(alpha, MIN_ALPHA)
    packed[..., 3] = alpha

    return packed


# --- quadros para atlas ----------------------------------------------------------------------


def resize_bilinear(image, height, width):
    source_height, source_width = image.shape[:2]
    rows = np.clip((np.arange(height) + 0.5) * source_height / height - 0.5, 0, source_height - 1)
    columns = np.clip((np.arange(width) + 0.5) * source_width / width - 0.5, 0, source_width - 1)
    row_low = np.floor(rows).astype(int)
    column_low = np.floor(columns).astype(int)
    row_high = np.minimum(row_low + 1, source_height - 1)
    column_high = np.minimum(column_low + 1, source_width - 1)
    row_share = (rows - row_low)[:, None, None]
    column_share = (columns - column_low)[None, :, None]
    upper = image[row_low][:, column_low] * (1 - column_share) + image[row_low][:, column_high] * column_share
    lower = image[row_high][:, column_low] * (1 - column_share) + image[row_high][:, column_high] * column_share

    return upper * (1 - row_share) + lower * row_share


def smooth(values, radius):
    kernel = np.ones(radius * 2 + 1) / (radius * 2 + 1)
    padded = np.pad(values, radius, mode="edge")

    return np.convolve(padded, kernel, mode="valid")


def close_loop(frames, overlap):
    """FRAME_COUNT + overlap quadros viram FRAME_COUNT em loop: o fim funde-se no começo."""
    looped = []

    for index in range(FRAME_COUNT):
        current = frames[overlap + index]
        share = max(0.0, (index - (FRAME_COUNT - overlap)) / overlap)

        if share > 0.0:
            wrapped = frames[index - (FRAME_COUNT - overlap)]
            current = blend_premultiplied(current, wrapped, share)

        looped.append(current)

    return looped


def blend_premultiplied(first, second, share):
    alpha = first[..., 3:] * (1 - share) + second[..., 3:] * share
    color = first[..., :3] * first[..., 3:] * (1 - share) + second[..., :3] * second[..., 3:] * share
    blended = np.empty_like(first)

    blended[..., :3] = color / np.maximum(alpha, 1e-4)
    blended[..., 3:] = alpha

    return blended


def fade_borders(frame, top_and_bottom):
    """Garante que nada encosta na borda do quadro (vizinho do atlas não vaza)."""
    size = frame.shape[0]
    ramp = np.clip(np.minimum(np.arange(size), size - 1 - np.arange(size)) / (size * 0.06), 0.0, 1.0)

    frame[..., 3] *= ramp[None, :]

    if top_and_bottom:
        frame[..., 3] *= ramp[:, None]

    return frame


def pack_atlas(frames, cell, normalizers):
    atlas = np.zeros((cell * GRID, cell * GRID, 4), dtype=np.float32)

    for index, frame in enumerate(frames):
        row, column = divmod(index, GRID)
        encoded = np.empty_like(frame)

        encoded[..., 0] = np.sqrt(np.clip(frame[..., 0] / normalizers[0], 0.0, 1.0))
        encoded[..., 1] = np.sqrt(np.clip(frame[..., 1] / normalizers[1], 0.0, 1.0))
        encoded[..., 2] = np.sqrt(np.clip(frame[..., 2] / normalizers[0], 0.0, 1.0))
        encoded[..., 3] = np.clip(frame[..., 3], 0.0, 1.0)
        atlas[row * cell : (row + 1) * cell, column * cell : (column + 1) * cell] = encoded

    return atlas


def save_png(atlas, path):
    height, width = atlas.shape[:2]
    image = bpy.data.images.new("Atlas", width, height, alpha=True, float_buffer=False)

    image.colorspace_settings.name = "Non-Color"
    image.alpha_mode = "STRAIGHT"
    image.pixels.foreach_set(atlas[::-1].astype(np.float32).ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def percentile_of(frames, channel, percent):
    """Valor que deixa percent% dos pixels visíveis abaixo dele (para a escala do canal)."""
    visible = np.concatenate([frame[..., channel][frame[..., 3] > 0.2].ravel() for frame in frames])

    if visible.size == 0:
        return 1.0

    return max(float(np.percentile(visible, percent)), 1e-3)


# --- um elemento inteiro ---------------------------------------------------------------------


def save_preview(scene, name, frames, work_root):
    """Quadros pedidos da simulação lado a lado, com cor de conferência (fogo sobre fumaça)."""
    strip = []

    for frame in frames:
        packed = render_frame(scene, frame, work_root)
        fire = np.clip(packed[..., 1:2] * 0.5, 0.0, 1.0)
        smoke = np.clip(packed[..., 0:1] * 0.5, 0.0, 1.0) * (1.0 - fire)
        color = smoke + fire * np.array([1.0, 0.5, 0.1], dtype=np.float32)
        alpha = packed[..., 3:]
        sky = np.array([0.45, 0.6, 0.85], dtype=np.float32)
        view = np.concatenate([color * alpha + sky * (1.0 - alpha), np.ones_like(alpha)], axis=2)

        strip.append(view.astype(np.float32))

    save_png(np.concatenate(strip, axis=1), os.path.join(work_root, name + "_previa.png"))


def bake_element(name, quality, work_root, keeps_cache, preview_frames):
    spec = dict(SPECS[name], **QUALITY[quality])
    cell = spec["cell"] if quality == "final" else spec["cell"] // 2
    work_folder = os.path.join(work_root, name)
    cache_folder = os.path.join(work_folder, "cache")
    sample_count = FRAME_COUNT + spec["loop"]
    sample_frames = [int(round(spec["first"] + index * spec["step"])) for index in range(sample_count)]
    frame_end = sample_frames[-1]
    preview_frames = sample_frames[:: max(1, sample_count // 7)] if preview_frames else []
    size = spec["domain"]
    view_height = max(size[0], size[2])
    width = cell
    height = cell

    started = time.time()

    shutil.rmtree(work_folder, ignore_errors=True)
    os.makedirs(cache_folder)

    scene = reset_scene()
    # O domínio tem metros e a fumaça de verdade levaria minutos para atravessá-lo: a gravidade
    # mais forte dá o empuxo que faz o gás rolar na duração do flipbook.
    scene.gravity = (0.0, 0.0, -9.81 * spec["gravity"])
    domain_object = globals()[spec["build"]](spec, cache_folder, frame_end)

    print("[flipbook] %s: simulando %d quadros" % (name, frame_end), flush=True)
    bake_simulation(scene, domain_object, frame_end)

    setup_render(scene, spec, width, height, view_height)
    add_sun("TopSun", 62.0, 25.0, SUN_STRENGTH, (1.0, 0.0, 0.0))
    add_sun("SideSun", 20.0, 90.0, SUN_STRENGTH, (0.0, 0.0, 1.0))
    domain_object.data.materials.append(volume_material(spec["density"]))
    print("[flipbook] %s: simulado em %.0f s" % (name, time.time() - started), flush=True)
    print("[flipbook] %s: renderizando %d quadros de %dx%d" % (name, sample_count, width, height), flush=True)

    if preview_frames:
        save_preview(scene, name, preview_frames, work_root)

        return

    frames = [render_frame(scene, frame, work_folder) for frame in sample_frames]

    if spec["loop"] > 0:
        frames = close_loop(frames, spec["loop"])

    if not spec["heat"]:
        for frame in frames:
            frame[..., 1] = 0.0

    # A coluna atravessa o quadro de baixo a cima: quem some nas pontas é o shader do jogo.
    frames = [fade_borders(frame, name != "stem") for frame in frames]

    normalizers = (percentile_of(frames, 0, 99.5), percentile_of(frames, 1, 99.8))
    atlas = pack_atlas(frames, cell, normalizers)
    output = os.path.join(OUTPUT_FOLDER, name + ".png")

    os.makedirs(OUTPUT_FOLDER, exist_ok=True)
    save_png(atlas, output)
    print("[flipbook] %s: %.0f s no total" % (name, time.time() - started), flush=True)
    print("[flipbook] %s: %s (luz %.3f, calor %.3f)" % (name, output, normalizers[0], normalizers[1]), flush=True)

    if not keeps_cache:
        shutil.rmtree(work_folder, ignore_errors=True)


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    options = dict(argument[2:].split("=", 1) for argument in arguments if argument.startswith("--") and "=" in argument)
    names = [argument for argument in arguments if not argument.startswith("--")] or list(SPECS)
    work_root = options.get("work", os.path.join(tempfile.gettempdir(), "ascendancy_flipbooks"))
    quality = options.get("quality", "final")

    preview_frames = "preview" in options

    for name in names:
        bake_element(name, quality, work_root, "--keep-cache" in arguments, preview_frames)


main()
