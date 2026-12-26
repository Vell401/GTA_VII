"""Blend shapes for the interchange copy. Coordinates in the game's rest pose.

The realtime shader can combine several controls nonlinearly. glTF uses
additive deltas, so split signed controls and cancel gaze during a blink.
"""

import numpy as np


TARGETS = ("Blink", "BrowUp", "BrowDown", "GazeLeft", "GazeRight", "GazeUp",
           "GazeDown", "Smile", "JawOpen", "CornerLeft", "CornerRight",
           "Pucker", "LipPress", "InnerBrowUp", "InnerBrowDown", "Squint")
PROFILES = ((0.,0.,0.),(.84,-.13,.77),(-.69,.55,-.51),(.46,-.57,-.62),
            (-.24,.79,.69),(.84,.24,-.98))


def channels(frames):
    """Expand the ten signed gesture channels into unit-range glTF weights."""
    blink, brow, x, y, smile, jaw, corner, lips, inner, tension = frames[:, 91:].T
    focus = (1 - blink) ** 2 / .33
    return np.clip(np.stack((blink, brow, -brow, -x*focus, x*focus, y*focus, -y*focus,
                             smile, jaw, corner, -corner, lips, -lips, inner, -inner,
                             tension*(1-blink)), axis=1), 0., 1.)


def ease(a, b, v):
    t = np.clip((v-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def fit(shape, pos, on_head):
    """Same pre-skinning transform as pose_walker, including the hairline."""
    wide, length, chin = PROFILES[shape]
    scale = np.ones_like(pos)
    active = on_head & (pos[:,1] > 1.443)
    jaw = 1.-ease(1.475,1.584,pos[active,1])
    scale[active,0] += .072*wide + .112*jaw*chin
    scale[active,1] += .061*length
    scale[active,2] += .048*chin
    pivot = np.array([0.,1.443,-.014])
    return (pos-pivot)*scale+pivot, scale


def displacements(look, vertex, slot, shade, surface):
    """Offsets on the skinned face only. Both mouth margins share their motion."""
    x, y, z = vertex.T
    y = y-1.578
    a = abs(x)
    sign = np.sign(x)
    zero = np.zeros_like(y)
    visible = (z < -.047) & ~np.isin(slot, [23, 25, 30]) & ~((slot == 21) & (y > -.04))
    eye = np.isin(slot, [3, 5, 28]) & visible
    area = (1.-ease(-.095,-.048,z)) * (visible & ~eye)
    offsets = {name: np.zeros_like(vertex) for name in TARGETS}

    def offset(name, dx=zero, dy=zero, dz=zero):
        offsets[name] = np.stack((dx,dy,dz), axis=1)

    lea = look in (1, 6, 11, 14)
    t = (a-.035)/.018
    radius = np.maximum(0.,1.-t*t)
    tilt = .00160*t + (.00137*ease(.08,1.,t) if lea else 0.)
    lid = -.00255+tilt+.00236*t*t
    lash = slot == 5
    rim = eye*np.where(slot == 28,1.-ease(.72,1.,shade),1.)
    line = np.clip((y-tilt)*.135,-.00059,.00126)
    offset("Blink", dy=rim*(lid-y+lash*line), dz=-rim*(.0018*radius+lash*(.0011+.0017*radius)))
    low = 1.-ease(-.003,.003,y-tilt)
    offset("Squint", dy=rim*radius*(.00252*low-.00198*(1.-low)))
    # Project the centre of the cornea into the aperture. Keep the outline
    # seated on the skin and move the inner rows carrying the iris texture.
    aperture = (slot == 3)*radius*4.*surface[:,0]*(1.-surface[:,0])
    offset("GazeLeft", dx=-.0052*aperture)
    offset("GazeRight", dx=.0052*aperture)
    vertical = .0032*aperture+.33*rim*(.010-.004*low)
    offset("GazeUp", dy=vertical)
    offset("GazeDown", dy=-vertical)

    arch = ease(.007,.017,y)*(1.-ease(.031,.050,y))*area*(1.-ease(.048,.072,a))
    outer = ease(.012,.050,a)
    lift = arch*(.0045+.0031*outer)
    pinch = arch*(.006-.008*outer)
    offset("BrowUp", dy=lift, dz=-.31*lift)
    offset("BrowDown", dy=-lift, dz=.31*lift)
    offset("InnerBrowUp", dy=pinch, dz=-.31*pinch)
    offset("InnerBrowDown", dx=-.0031*sign*arch*(1.-outer), dy=-pinch, dz=.31*pinch)

    tooth = slot == 21
    bottom = np.where(slot == 1, 0., np.where(slot == 29, 1.,
                      np.where(tooth,surface[:,1],1.-ease(-.079,-.055,y))))
    u = x/(.031 if lea else .029)
    middle = np.maximum(0.,1.-u*u)
    seam = -.064+.002*u*u-.0009*u
    corner = ease(.005,.028,a)*(1.-ease(.031,.051,a))
    mouth = ease(-.095,-.073,y)*(1.-ease(-.057,-.039,y))*area
    cheek = ease(-.061,-.028,y)*(1.-ease(-.023,-.008,y))
    cheek *= ease(.015,.038,a)*(1.-ease(.053,.081,a))*area
    chin = (1.-ease(.027,.070,a))*area
    opening = np.maximum(middle*mouth,ease(.074,.10,-y)*chin)
    offset("JawOpen", -.0014*corner*sign*mouth, opening*(.00175-.01155*bottom),
           .0028*bottom*chin-.0013*middle*mouth)
    offset("Smile", (.00107*cheek+.0052*mouth*corner)*sign,
           .00435*cheek+mouth*(.0078*corner-.00039*middle),
           -.00255*cheek+.0016*corner*mouth)
    for side, name in [(1,"CornerLeft"),(-1,"CornerRight")]:
        bias = side*sign*ease(0.,.025,a)
        offset(name, -.0012*middle*mouth*side, -.0036*corner*mouth*bias+.0031*arch*bias,
               -.00062*bias*cheek)
    offset("Pucker", -.0046*corner*sign*mouth, -.0017*corner*mouth, -.0046*middle*mouth)
    seal = np.isin(slot,[1,29])*(1.-.5*surface[:,1])
    offset("LipPress", dy=-.18*(y-seam)*middle*seal, dz=.00082*middle*mouth)
    return offsets
