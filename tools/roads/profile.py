"""Shared metre-scale road profiles and the Northspan material palette."""
from dataclasses import dataclass


@dataclass(frozen=True)
class RoadProfile:
    half_road: float
    half_walk: float
    edge_line: float
    divider: float | None = None


AVENUE = RoadProfile(7.23, 10.77, 6.87, 3.54)
STREET = RoadProfile(3.70, 6.40, 3.35)
WALK_HEIGHT = .15
CURB_WIDTH = .28
CURB_BEVEL = .055
CURB_FACE = .095
BASE = -.28


def crown(offset, half_road):
    return .055 * max(0.0, 1.0 - abs(offset) / half_road)


def materials(m):
    return {
        "asphalt": m.mat("Fine charcoal road aggregate", "#484e50", .91),
        "shoulder": m.mat("Paved asphalt shoulder", "#55595a", .95),
        "walk": m.mat("Broom finished pedestrian concrete", "#c3b39a", .89, finish="concrete"),
        "curb": m.mat("Pale precast edge", "#d9d5bd", .79, finish="concrete"),
        "white": m.mat("White road paint", "#e8e4d6", .74),
        "yellow": m.mat("Ochre centre line", "#efbd58", .70),
        "joint": m.mat("Sealed sidewalk joint", "#837c6b", .92),
        "drain": m.mat("Petrol blue steel", "#284b52", .55, .28),
        "metal": m.mat("Galvanized rail caps", "#a9bdb8", .43, .52),
        "steel": m.mat("Sea green box girder steel", "#548284", .53, .32),
    }
