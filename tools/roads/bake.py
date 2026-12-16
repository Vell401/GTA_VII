"""Rebuild the Northspan road kit, its Godot catalogue and plan thumbnails."""
from math import atan2, hypot, isfinite
import json
from io import BytesIO
from pathlib import Path
import sys

from PIL import Image, ImageDraw

sys.dont_write_bytecode = True
TOOLS = Path(__file__).resolve().parents[1]
ROOT = TOOLS.parent
DEST = ROOT / "assets" / "roads"
sys.path.insert(0, str(TOOLS))
from architecture.bake import ArchitectureGltf
from architecture.designs import northspan_crossing
from architecture.geometry import Model
from gltf_binary import embedded_textures, replace_if_changed
from roads import (alley, bus_bay, canal, canal_bridge, cloverleaf, diamond, driveway, fork, interchanges,
                   junctions, marina, mountain, paths, quay, residential, retail, sections, taxi_bay, transit_tunnels,
                   trumpet, underdeck)
from roads.curve_template import add_bending_rings

ICON_WIDTH, ICON_HEIGHT, COLUMNS = 64, 42, 4
CURVE_TEMPLATES = {"avenue_straight_32", "street_straight_32", "alley_straight_24", "path_straight_16", "park_straight_24",
                   "viaduct_span_32", "avenue_monorail_straight_32", "street_tunnel_straight_32", "mountain_32",
                   "canal_32"}


def plan_icon(model):
    tones = {"Broom finished pedestrian concrete": "#adb8ae", "Pale precast edge": "#d2cdbd",
             "Fine charcoal road aggregate": "#637a7b", "Paved asphalt shoulder": "#748383",
             "White road paint": "#e9e9d9",
             "Ochre centre line": "#ffc465", "Harbor clay pavers": "#cd9c79",
             "Compacted park gravel": "#bbad82", "Sea green box girder steel": "#82a7a4"}
    faces = []
    for name, tint in tones.items():
        surf = model.surfaces.get(name)
        if not surf:
            continue
        for i in range(0, len(surf.indices), 3):
            verts = [surf.vertices[n] for n in surf.indices[i:i + 3]]
            if verts[0][1][1] > .55:
                faces.append((sum(v[0][1] for v in verts) / 3, tint, [(v[0][0], v[0][2]) for v in verts]))
    points = [p for _, _, poly in faces for p in poly]
    x0, z0 = map(min, zip(*points))
    x1, z1 = map(max, zip(*points))
    scale = min((ICON_WIDTH - 6) / (x1 - x0), (ICON_HEIGHT - 6) / (z1 - z0))
    factor = 4
    image = Image.new("RGBA", (ICON_WIDTH * factor, ICON_HEIGHT * factor))
    draw = ImageDraw.Draw(image)
    for _, tint, poly in sorted(faces, key=lambda face: face[0]):
        draw.polygon([((ICON_WIDTH / 2 + (x - (x0 + x1) / 2) * scale) * factor,
                       (ICON_HEIGHT / 2 + (z - (z0 + z1) / 2) * scale) * factor) for x, z in poly],
                     fill=tint)
    return image.resize((ICON_WIDTH, ICON_HEIGHT), Image.Resampling.LANCZOS)


def bridge_scene(ports, model):
    lines = ['[gd_scene load_steps=2 format=3]', '',
             '[ext_resource type="PackedScene" path="res://assets/architecture/northspan_crossing.glb" id="1_bridge"]',
             '', '[node name="Northspan" type="Node3D"]', 'metadata/road_id = "northspan_crossing"', '',
             '[node name="Bridge" parent="." instance=ExtResource("1_bridge")]', '',
             '[node name="Ports" type="Node3D" parent="."]']
    for i, port in enumerate(ports):
        x, y, z = port["at"]
        dx, dz = port["out"]
        lines += ['', f'[node name="Port{i + 1}" type="Marker3D" parent="Ports"]',
                  f'position = Vector3({x}, {y}, {z})', f'rotation = Vector3(0, {atan2(-dz, dx):.12f}, 0)',
                  'metadata/profile = "avenue"']
    # Each lantern housing has one downward-facing quad. Use its actual underside.
    lamps = model.surfaces["Opal road lantern"]
    bottoms = {}
    for i in range(0, len(lamps.indices), 3):
        face = lamps.indices[i:i + 3]
        if lamps.vertices[face[0]][1][1] < -.9:
            bottoms.setdefault(face[0], set()).update(face)
    lines += ['', '[node name="Lanterns" type="Node3D" parent="."]']
    for i, corners in enumerate(bottoms.values()):
        x, y, z = (sum(axis) / len(corners) for axis in zip(*(lamps.vertices[j][0] for j in corners)))
        centre, slope = northspan_crossing.plan(x)
        tilt = .24 if z < centre else -.24
        lines += ['', f'[node name="Lamp{i + 1}" type="Marker3D" parent="Lanterns" groups=["road_kit_lamp"]]',
                  f'position = Vector3({x:.6f}, {y - .045:.6f}, {z:.6f})',
                  f'metadata/beam = Vector3({-tilt * slope:.6f}, -1, {tilt:.6f})']
    return "\n".join(lines + ['']).encode()


def main():
    parts = {}
    bridge = {"northspan_crossing": (northspan_crossing.TITLE, "Мосты и уклоны",
                                      northspan_crossing.road_ports(), northspan_crossing.build)}
    for designs in (sections.designs(), junctions.designs(), paths.designs(), interchanges.designs(),
                    transit_tunnels.designs(), bridge, alley.designs(), residential.designs(), retail.designs(),
                    driveway.designs(), mountain.designs(), fork.designs(), bus_bay.designs(), taxi_bay.designs(),
                    diamond.designs(), cloverleaf.designs(), trumpet.designs(), canal.designs(), canal_bridge.designs(),
                    quay.designs(), marina.designs(), underdeck.designs()):
        duplicate = parts.keys() & designs.keys()
        if duplicate:
            raise ValueError(f"Duplicate road ID: {duplicate}")
        parts.update(designs)
    icons = Image.new("RGBA", (ICON_WIDTH * COLUMNS, ICON_HEIGHT * ((len(parts) + COLUMNS - 1) // COLUMNS)))
    catalogue = {}
    for i, (part_id, definition) in enumerate(parts.items()):
        title, category, ports, make = definition[:4]
        extras = definition[4] if len(definition) > 4 else {}
        if part_id.endswith("_interchange") or part_id.startswith(("street_tunnel_", "viaduct_", "mountain_")):
            extras["shoulder"] = True
            for route in extras["routes"]:
                if route["kind"] in ("viaduct", "road"):
                    route["shoulder"] = True
        # A bay widens the right edge only. The lamp run stays on the straight side.
        if part_id in ("street_taxi_bay", "street_bus_bay"):
            bay = taxi_bay.RIGHT if part_id == "street_taxi_bay" else bus_bay.BAY
            route = extras["routes"][0]
            stations = bay.stations(0, bay.length)
            route["points"] = [[s, 0, 0] for s in stations]
            route["right_widths"] = [round(bay.profile_at(s).half_walk, 5) for s in stations]
        model = Model()
        make(model)
        if part_id in CURVE_TEMPLATES:
            add_bending_rings(model)
        for port in ports:
            if (len(port["at"]) != 3 or len(port["out"]) != 2 or not all(isfinite(x) for x in port["at"])
                    or abs(hypot(*port["out"]) - 1) > 1e-5 or not port["profile"]):
                raise ValueError(f"{part_id}: invalid port {port}")
        if part_id == "northspan_crossing":
            path = DEST / (part_id + ".tscn")
            replace_if_changed(path, bridge_scene(ports, model))
            embedded_textures(ROOT / "assets/architecture/northspan_crossing.glb", basis_universal=True,
                              import_script="res://tools/architecture/import_building.gd", generate_lods=False)
        else:
            path = DEST / (part_id + ".glb")
            gltf = ArchitectureGltf(part_id, title, category, model)
            gltf.doc["asset"]["generator"] = "Luma Bay road kit"
            gltf.doc["scenes"][0]["extras"]["ports"] = ports
            gltf.doc["scenes"][0]["extras"].update(extras)
            # Automatic simplification folds the long fascia over the crowned road at survey distances.
            embedded_textures(path, basis_universal=True, import_script="res://tools/roads/import_road.gd",
                              generate_lods=False)
            replace_if_changed(path, gltf.bytes())
        coords = list(zip(*(v[0] for s in model.surfaces.values() for v in s.vertices)))
        bounds = [[round(fn(axis), 5) for axis in coords] for fn in (min, max)]
        catalogue[part_id] = {"title": title, "category": category, "ports": ports, "bounds": bounds,
                              "path": "res://assets/roads/" + path.name, "icon": i, **extras}
        icons.paste(plan_icon(model), ((i % COLUMNS) * ICON_WIDTH, (i // COLUMNS) * ICON_HEIGHT))
        print(f"{part_id}: {sum(len(s.indices) // 3 for s in model.surfaces.values())} triangles, {len(ports)} ports")
    buf = BytesIO()
    icons.save(buf, format="PNG", optimize=True)
    replace_if_changed(DEST / "plan_icons.png", buf.getvalue())
    lines = ['extends RefCounted', '', '## Generated by tools/roads/bake.py from the road and bridge designs.',
             'const PROFILES := {']
    for kind, profile in [('avenue', sections.AVENUE), ('street', sections.STREET), ('alley', alley.ALLEY)]:
        lines.append(f'\t"{kind}": Vector2({profile.half_road}, {profile.half_walk}),')
    lines.extend(['}', '', 'const PARTS := {'])
    for key, entry in catalogue.items():
        lines.append('\t"' + key + '": ' + json.dumps(entry, ensure_ascii=False, allow_nan=False) + ',')
    replace_if_changed(ROOT / "scripts/roads/road_parts.gd", "\n".join(lines + ['}', '']).encode("utf-8"))


if __name__ == "__main__":
    main()
