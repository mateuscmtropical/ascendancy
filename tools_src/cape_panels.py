"""Continuous pleated panels, in Blender metres (+Y behind the wearer).

Only the hem undulates. Adjacent columns start and end on the same courses so
that a crease never connects the hip directly to a distant point of the hem.
"""

from math import cos, pi, sin

ROWS, COLUMNS = 29, 53
HEM = 0.175
KING_ROWS, KING_COLUMNS = 21, 33


def pleat(u, t):
    phase = 5.4 * pi * u + 0.53 * sin(7 * u + t * 2.4) + 0.8 * t
    return (cos(phase) + 0.23 * sin(2 * phase)) * (0.42 + 0.58 * t)


def knight(top, waist, shoulder):
    """The top gathers under the collar. The folds deepen as the cloth fans out."""
    for row in range(ROWS):
        t = row / (ROWS - 1)
        height = top + (HEM - top) * t
        fall = max(0.0, (waist - height) / (waist - HEM))
        width = shoulder + (0.29 - shoulder) * min(t / 0.41, 1.0) + 0.20 * fall
        for col in range(COLUMNS):
            u = 2 * col / (COLUMNS - 1) - 1
            fold = pleat(u, t)
            gather = max(0, 1 - t / 0.10) ** 2
            depth = 0.206 - 0.062 * gather + 0.022 * min(t / 0.42, 1)
            depth += (0.012 + 0.020 * fall) * fold - (0.044 * gather + 0.013) * u * u
            edge = 0.072 * u * u + 0.013 * sin(11 * u) + 0.008 * cos(19 * u)
            yield (width * u, depth, height + fall ** 5 * edge), u


def weights(height, u, spine, waist):
    """Bilinear skin weights across the five long seams and down each seam."""
    if height >= spine[0]:
        for i in (1, 2):
            if height <= spine[i]:
                blend = (height - spine[i - 1]) / (spine[i] - spine[i - 1])
                return {f"spine_0{i}": 1 - blend, f"spine_0{i+1}": blend}
        return {"spine_03": 1.0}

    between = min(4, 2 * (u + 1))
    along = min(4, (waist - height) / (waist - HEM) * 4)
    if height > waist:
        along = (waist - height) / (spine[0] - waist)
    left, upper = min(3, int(between)), min(3, int(along // 1))
    result = {}
    for seam in (left, left + 1):
        for row in (upper, upper + 1):
            name = "spine_01" if row < 0 else f"sway_{seam}_{row}"
            w = (1 - abs(seam - between)) * (1 - abs(row - along))
            if w > 0:
                result[name] = result.get(name, 0) + w
    return result


def king():
    """The red mantle falls over the wide belt and leather skirt."""
    for row in range(KING_ROWS):
        t = row / (KING_ROWS - 1)
        band = []
        for col in range(KING_COLUMNS):
            u = 2 * col / (KING_COLUMNS - 1) - 1
            depth = 0.113 + 0.176 * (1 - (1 - t) ** 3)
            depth += 0.019 * pleat(u, t) - 0.055 * u * u * (1 - t) ** 2
            height = 0.861 - 0.709 * t + (0.048 * u * u + 0.01 * sin(u * 10)) * t ** 5
            band.append(((0.145 + 0.139 * t) * u, depth, height))
        yield band
