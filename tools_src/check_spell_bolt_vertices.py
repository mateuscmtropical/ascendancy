"""CPU-only transform feedback probe of the two authored Godot vertex() bodies.
Linux: install moderngl, glcontext, numpy; requires Mesa EGL/llvmpipe. Run from repo root.
Not a Godot GPU/Forward+ capture, a fragment test, or a performance benchmark.
"""

import math
import os
import re
from pathlib import Path

os.environ["LIBGL_ALWAYS_SOFTWARE"] = "1"
os.environ["GALLIUM_DRIVER"] = "llvmpipe"
os.environ["LP_NUM_THREADS"] = "1"
os.environ["MESA_SHADER_CACHE_DISABLE"] = "true"
import moderngl
import numpy as np

ROOT = Path.cwd()
ctx = moderngl.create_standalone_context(require=330, backend="egl")
assert "llvmpipe" in ctx.info["GL_RENDERER"].lower(), ctx.info
ctx.simple_framebuffer((1, 1)).use()
print("EGL CPU:", ctx.info["GL_RENDERER"])
v = np.array([(x, y, 0) for y in (-0.5, 0.0, 0.5) for x in (-0.5, 0.5)], "f4")
vbo = ctx.buffer(v.tobytes())
out = ctx.buffer(reserve=len(v) * 24)
results = []
for shader in ("arc_bolt", "lava_bolt"):
    lava = shader == "lava_bolt"
    source = (ROOT / f"art/shaders/{shader}.gdshader").read_text()
    # Feed exact resource functions into a minimal shader, with the spatial builtins as uniforms.
    included = "\n".join(
        (ROOT / s).read_text() for s in re.findall(r'#include "res://([^"]+)"', source)
    )
    vertex = source[source.index("void vertex()") : source.index("void fragment()")]
    code = (
        """#version 330 core
in vec3 pos;
uniform mat4 MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX;
#define NODE_POSITION_WORLD MODEL_MATRIX[3].xyz
#define CAMERA_POSITION_WORLD INV_VIEW_MATRIX[3].xyz
uniform sampler2D noise_texture;
uniform float TIME, kinks, kink_rate, kink_size, white_hot, halo;
float height; vec3 VERTEX, NORMAL;
out vec3 wp, n;
"""
        + included
        + "\n"
        + vertex
        + """
void main() {
    VERTEX=pos; NORMAL=vec3(0.,0.,1.);
    vertex();
    wp=("""
        + ("INV_VIEW_MATRIX" if lava else "MODEL_MATRIX")
        + """*vec4(VERTEX,1.)).xyz;
    n=NORMAL;
    gl_Position=vec4(wp,1.);
}
"""
    )
    prog = ctx.program(vertex_shader=code, varyings=["wp", "n"])
    vao = ctx.vertex_array(prog, [(vbo, "3f", "pos")])
    for name in ("kinks", "kink_rate", "kink_size", "halo"):
        if name in prog:
            prog[name].value = float(
                re.search(r"uniform float " + name + r" = ([\d.]+);", source).group(1)
            )
    cases = 0
    fails = []
    max_rel = 0.0
    origin = np.array([77.0, 4.0, -31.0], dtype=float)
    axes = [(math.sin(a), 0.3, math.cos(a)) for a in np.arange(0, 2 * math.pi, 0.25)]
    views = [(axis, np.eye(3)) for axis in axes]
    # Camera on the bolt axis or exactly at its center: projected local right can point
    # along world X or Z, or vanish entirely when the camera is rolled 90 degrees.
    for axis in [(0, 15, 0), (0, -15, 0), (0, 0, 0)]:
        views.extend(
            (axis, camera_basis)
            for camera_basis in (
                np.eye(3),
                np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]]),
                np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1]]),
            )
        )
    scales = (
        [(3.0, 0.01, 3.0), (16.0, 900.0, 16.0), (32.0, 900.0, 32.0)]
        if lava
        else [(0.5, 0.12, 1.0), (40.0, 9.6, 80.0)]
    )
    for sx, sy, sz in scales:
        model = np.diag([sx, sy, sz, 1.0])
        model[:3, 3] = origin
        prog["MODEL_MATRIX"].write(model.T.astype("f4").tobytes())
        for axis, camera_basis in views:
            pos = origin + axis
            inv_view = np.eye(4)
            inv_view[:3, :3] = camera_basis
            inv_view[:3, 3] = pos
            prog["INV_VIEW_MATRIX"].write(inv_view.T.astype("f4").tobytes())
            if "VIEW_MATRIX" in prog:
                prog["VIEW_MATRIX"].write(
                    np.linalg.inv(inv_view).T.astype("f4").tobytes()
                )
            side = np.array([axis[2], 0.0, -axis[0]], dtype=float)
            polar = np.linalg.norm(side) < 1e-8
            if polar:
                side = inv_view[:3, 0].copy()
                side[1] = 0
                if np.linalg.norm(side) == 0:
                    side = np.array([1.0, 0.0, 0.0])
            side /= np.linalg.norm(side)
            for noise, hot in (
                [(0.0, 0.0), (0.5, 0.0), (1.0, 0.0), (1.0, 1.0)]
                if lava
                else [(0.5, 0.0)]
            ):
                if lava:
                    texture = ctx.texture(
                        (1, 1), 1, np.array([noise], "f4").tobytes(), dtype="f4"
                    )
                    texture.use(0)
                    prog["noise_texture"].value = 0
                    prog["white_hot"].value = hot
                vao.transform(out, mode=moderngl.POINTS)
                pts = np.frombuffer(out.read(), dtype="f4").reshape(-1, 6)
                actual = pts[:, :3] - origin
                expected = []
                for x, y, _ in v:
                    cross = (
                        (
                            x * 2 * 3
                            + (noise - 0.5)
                            * 1.3
                            * 3
                            * 2
                            * np.clip((y + 0.5) / 0.12, 0, 1)
                            * (1 - hot * 0.6)
                        )
                        if lava
                        else x
                    )
                    expected.append(
                        side * float(cross) * sx + np.array([0.0, float(y) * sy, 0.0])
                    )
                if (
                    not np.isfinite(pts).all()
                    or not np.allclose(actual, expected, atol=0.002)
                    or (
                        lava
                        and not np.allclose(
                            np.linalg.norm(pts[:, 3:], axis=1), 1, atol=0.0001
                        )
                    )
                ):
                    fails.append((axis, sx, noise, hot))
                elif not polar:
                    max_rel = max(max_rel, float(np.max(np.abs(actual - expected))))
                if lava:
                    texture.release()
                cases += 1
    print(
        shader,
        cases,
        "configs,",
        len(fails),
        "failing;",
        "nonpolar finite max error",
        max_rel,
    )
    if fails:
        print("first failure:", fails[0])
    results.append(not fails)
assert all(results), "shader vertices or normals disagree at a tested view"
