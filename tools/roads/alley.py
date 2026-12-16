"""Northspan service alley with dropped kerbs for courtyard garages."""
from roads import sections
from roads.paths import Alignment, light_route
from roads.profile import (BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, WALK_HEIGHT,
                           RoadProfile, materials)


ALLEY = RoadProfile(2.40, 3.00, 0)
ROAD = Alignment(ALLEY, 24)


def build(m):
    p = materials(m)
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    patch = m.mat("Saw cut asphalt repair", "#393f41", .94)
    w, edge = ALLEY.half_road, ALLEY.half_walk
    seam = w + CURB_WIDTH
    sections.sweep(m, ROAD, p["asphalt"], lambda s: [
        (-w, BASE), (w, BASE), (w, 0), (0, ROAD.surface_y(s, 0)), (-w, 0)])

    for side, bays in ((-1, (6, 18)), (1, (12,))):
        # A four-metre apron flares out over the next two metres at each end.
        # Keep the back edge at the garage threshold throughout the drop.
        def height(s, u):
            drop = min(1, max(0, 2 - min(abs(s - x) for x in bays) / 2))
            offset = abs(u) - w
            kerb = min(WALK_HEIGHT, CURB_FACE + offset)
            ramp = .012 + (WALK_HEIGHT - .012) * offset / (edge - w)
            return kerb + (ramp - kerb) * drop

        def curb(s):
            return [(w, BASE), (seam, BASE), (seam, height(s, seam)),
                    (w + CURB_BEVEL, height(s, w + CURB_BEVEL)), (w, height(s, w))]

        def verge(s):
            return [(seam, BASE), (edge, BASE), (edge, WALK_HEIGHT), (seam, height(s, seam))]

        sections.sweep(m, ROAD, p["curb"], curb, side)
        sections.sweep(m, ROAD, p["walk"], verge, side)
        for s in range(1, ROAD.length, 2):
            if any(abs(s - x) == 3 for x in bays):
                continue  # Leave the twisted concrete wings unscored.
            sections.band(m, ROAD, p["joint"], s - .009, s + .009,
                          lambda x: (side * (w + CURB_BEVEL), side * edge),
                          lambda x, u: height(x, u) + .003)
        for s in bays:
            sections.band(m, ROAD, p["joint"], s - 2, s + 2,
                          lambda x: (side * (seam - .009), side * (seam + .009)),
                          lambda x, u: height(x, u) + .004)
        sections.grate(m, ROAD, p, 12 if side < 0 else 6, side)

    # A patched lateral from the utility cover to the property line.
    sections.road_patch(m, ROAD, patch, [(13.45, -.32), (14.61, -.32), (14.61, -1.42),
                        (14.29, -1.42), (14.29, -2.40), (13.73, -2.40),
                        (13.73, -1.42), (13.45, -1.42)], .003)
    sections.utility_cover(m, ROAD, p, 14, -.86)
    sections.utility_cover(m, ROAD, p, 4.65, 1.48)


def designs():
    ports = [ROAD.port_at(end, "alley") for end in (False, True)]
    routes = [light_route(ROAD, "road", ALLEY.half_walk)]
    return {"alley_straight_24": ("Узкий переулок", "Прямые", ports, build, {"routes": routes})}
