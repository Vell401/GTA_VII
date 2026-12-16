"""Bake reversible, rigid door and landing gear clips into a binary glTF.

Parts use vehicle coordinates. Each hinge acts on the result of earlier steps.
The clips run from closed to open, or from wheels down to wheels up. The normal
glTF rest pose is preserved for the city editor and for static placements.
"""
from itertools import chain
import math

from gltf_binary import pack_values


def _cross(a, b):
    return (a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0])


def _turn(q, r):
    """Quaternion composition in glTF (x, y, z, w) order."""
    xyz = [a*r[3] + b*q[3] + c for a, b, c in zip(q, r, _cross(q, r))]
    return (*xyz, q[3]*r[3] - sum(q[i]*r[i] for i in range(3)))


def sample(point, steps, t):
    rotation = (0., 0., 0., 1.)
    for step in steps:
        start, end = step.get("start", 0.), step.get("end", 1.)
        if not 0 <= start < end <= 1:
            raise ValueError(f"Invalid travel interval {start}..{end}")
        u = min(1., max(0., (t - start) / (end - start)))
        u = u*u*(3 - 2*u)
        if "angle" in step:
            axis = step["axis"]
            pivot = step["pivot"]
            half = math.radians(step["angle"] * u) * .5
            scale = math.sin(half) / math.hypot(*axis)
            q = (*[a * scale for a in axis], math.cos(half))
            offset = tuple(v - c for v, c in zip(point, pivot))
            rotated = _turn(_turn(q, (*offset, 0.)), (-q[0], -q[1], -q[2], q[3]))
            point = tuple(c + v for c, v in zip(pivot, rotated))
            rotation = _turn(q, rotation)
        if "shift" in step:
            point = tuple(v + d*u for v, d in zip(point, step["shift"]))
    return point, rotation


def bake_motion(asset, design):
    nodes = asset.doc["nodes"]
    indices = {node["name"]: i for i, node in enumerate(nodes)}
    occupied = set()
    boxes = {}
    for key, groups in design.get("MOTION", {}).items():
        name = {"door": "OpenDoor", "gear": "RetractGear"}[key]
        seconds = design.get("MOTION_SECONDS", {}).get(key, 1. if key == "door" else 2.)
        frames = round(seconds * 30)
        times = [i / 30. for i in range(frames + 1)]
        clock = asset.accessor(pack_values("f", times), 5126, "SCALAR", len(times), None,
                               ([0.], [times[-1]]))
        reverse = key == "door" and not design.get("DOOR_OPENS", False)
        channels, samplers = [], []
        for group in groups:
            parts = group["parts"]
            owner = next((part for part in parts if "Wheel" not in part), parts[0])
            for slot in group.get("boxes", ()):
                if slot in boxes or not 0 <= slot < len(design["COLLIDERS"]):
                    raise ValueError(f"Invalid or repeated moving collider {slot}")
                boxes[slot] = owner
            for part in parts:
                index = indices[part]
                if part in occupied or "rotation" in nodes[index]:
                    raise ValueError(f"{part} needs one motion group and unrotated local axes")
                occupied.add(part)
                rest = nodes[index].get("translation", (0., 0., 0.))
                keys = [sample(rest, group["steps"], i/frames) for i in range(frames+1)]
                if reverse:
                    keys.reverse()
                for path, kind, rows in zip(("translation", "rotation"), ("VEC3", "VEC4"), zip(*keys)):
                    if all(math.dist(rows[0], row) < 1.e-8 for row in rows):
                        continue
                    output = asset.accessor(pack_values("f", chain.from_iterable(rows)), 5126,
                                            kind, len(rows), None)
                    channels.append(dict(sampler=len(samplers), target=dict(node=index, path=path)))
                    samplers.append(dict(input=clock, output=output, interpolation="LINEAR"))
        if not channels:
            raise ValueError(f"Empty animation {name}")
        asset.doc.setdefault("animations", []).append(dict(name=name, channels=channels, samplers=samplers))
    if boxes:
        asset.doc["scenes"][0]["extras"]["moving_boxes"] = boxes
