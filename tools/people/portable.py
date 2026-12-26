"""Standalone glTF 2.0 copies of the dressed Boardwalk cast.

Run tools/people/sample_poses.gd through Godot first. Only the interchange
copy needs these baked channels. The game continues to use one GLB, three
shared material atlases and the live pose texture.
"""

import argparse
import io
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess

import numpy as np
from PIL import Image

from portable_face import TARGETS, channels, displacements, ease, fit


ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets" / "people"
WORK = ROOT / ".godot" / "boardwalk"
IDS = ("club", "breton", "varsity", "crew", "courier", "market", "lea", "niko",
       "bay_27", "shore", "garage", "barista", "skater", "mariner", "runner",
       "photographer", "visitor")
BONES = ("Hips","Spine","Head","UpperArm.L","Forearm.L","UpperArm.R","Forearm.R",
         "Thigh.L","Calf.L","Foot.L","Thigh.R","Calf.R","Foot.R")
PARENTS = (-1,0,1,1,3,1,5,0,7,8,0,10,11)
REST = np.array([[0,.906,.006],[0,1.13,0],[0,1.471,-.013],
                 [-.193,1.372,.001],[-.254,1.123,.01],[.193,1.372,.001],[.254,1.123,.01],
                 [-.09,.906,.006],[-.095,.5,-.022],[-.09,.105,.018],
                 [.09,.906,.006],[.095,.5,-.022],[.09,.105,.018]])
WIDTH = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
DTYPES = {5121:"u1",5123:"<u2",5126:"<f4"}


def read_glb(path):
    raw = path.read_bytes()
    magic, version, total, size, kind = struct.unpack_from("<4sIII4s",raw)
    assert (magic,version,total,kind)==(b"glTF",2,len(raw),b"JSON")
    doc = json.loads(raw[20:20+size])
    length, kind = struct.unpack_from("<I4s",raw,20+size)
    assert kind==b"BIN\0" and length+size+28==total
    return doc, memoryview(raw)[28+size:]


def array(doc, data, index):
    info = doc["accessors"][index]
    size = WIDTH[info["type"]]
    dtype = DTYPES[info["componentType"]]

    def read(record, count, kind):
        view = doc["bufferViews"][record["bufferView"]]
        offset = view.get("byteOffset",0)+record.get("byteOffset",0)
        return np.frombuffer(data, dtype=kind, count=count, offset=offset)

    if "bufferView" in info:
        result = read(info,info["count"]*size,dtype).reshape(-1,size)
    else:
        result = np.zeros((info["count"],size),dtype=dtype)
    if "sparse" in info:
        patch = info["sparse"]
        keys = patch["indices"]
        rows = read(keys,patch["count"],DTYPES[keys["componentType"]])
        assert np.all(rows[1:]>rows[:-1]) and rows[-1]<len(result)
        result[rows] = read(patch["values"],patch["count"]*size,dtype).reshape(-1,size)
    return result


def source_meshes(path):
    doc, data = read_glb(path)
    out = {}
    for mesh in doc["meshes"]:
        section = mesh["primitives"][0]
        attrs = {k:array(doc,data,v) for k,v in section["attributes"].items()}
        attrs["triangles"] = array(doc,data,section["indices"]).reshape(-1,3)
        out[mesh["name"]] = attrs
    return out


def linear(x):
    return np.where(x < .04045,x/12.92,((x+.055)/1.055)**2.4)


def image_bytes(rgb, alpha=None):
    value = np.clip(rgb,0.,1.)
    srgb = np.where(value <= .0031308,12.92*value,1.055*value**(1/2.4)-.055)
    if alpha is not None:
        srgb = np.dstack((srgb,alpha))
    file = io.BytesIO()
    Image.fromarray(np.rint(srgb*255).astype("uint8")).save(file,"PNG")
    return file.getvalue()


def insignia(look, panel, colors):
    """Reproject the game's cloth graphics to small UV panels for glTF."""
    resolution = 256
    j,i = np.indices((resolution,resolution),dtype=float)
    u,v = (i+.5)/resolution,(j+.5)/resolution
    if panel=="Hardhat":
        x,y = (u-.5)*2.,(.5-v)*2.
        wave = np.abs(np.abs(y+.17*np.sin(4.5*x)+.16)-.24)
        mask = (1.-ease(.085,.096,wave))*(1.-ease(.63,.641,abs(x)))
        return image_bytes([.019,.046,.069]+mask[:,:,None]*[.941,.764,.401])

    x,y = (u-.5)*.49,1.48-.51*v
    base = np.broadcast_to(colors[8],(resolution,resolution,3))

    def paint(source,ink,alpha):
        return source+(ink-source)*np.clip(alpha,0.,1.)[:,:,None]

    def stroke(a,b,width):
        dx,dy = b[0]-a[0],b[1]-a[1]
        t = np.clip(((px-a[0])*dx+(py-a[1])*dy)/(dx*dx+dy*dy),0.,1.)
        return 1.-ease(width,width+.026,np.hypot(px-a[0]-dx*t,py-a[1]-dy*t))

    if look==10:
        py = y-1.256
        disk = (1.-ease(.078,.080,np.hypot(x,py)))*(py>=.015)
        wave = abs((py-.014*np.sin(51.*x))%.026-.013)
        water = (1.-ease(.006,.008,wave))*(py>=-.075)*(py<=.014)*(abs(x)<.126)
        base = paint(base,[.90,.32,.073],disk)
        return image_bytes(paint(base,[.93,.73,.46],water))
    if look==2:
        px,py = (.083-x)/.058,(y-1.269)/.058
        logo = np.maximum(stroke((-.32,.46),(-.36,-.45),.10),stroke((-.38,-.46),(.28,-.38),.10))
        return image_bytes(paint(base,colors[10],logo))
    trim = colors[10]
    if look==1:
        phase = ((y-1.026)*22.5)%1.
        bands = (1.-ease(.09,.128,abs(phase-.42)))+.55*(1.-ease(.038,.076,abs(phase-.73)))
        base = paint(base,colors[9],bands*.88*ease(1.032,1.048,y)*(1.-ease(1.304,1.317,y)))
        base = paint(base,.69*base+.16*trim,ease(1.322,1.332,y+.30*x*x))
        if panel=="Fleet":
            px,py = x/.145,(y-1.25)/.122
        else:
            px,py,trim = (x-.079)/.057,(y-1.292)/.061,colors[15]
    else:
        px,py = (x+.110)/.042,(y-1.21)/.045
    mast = stroke((-.10,-.04),(-.10,.65),.027)
    hull = stroke((-.52,-.18),(.55,-.11),.049)
    wake = (1.-ease(.021,.048,abs(py+.35-.035*np.cos(7.5*px))))*(1.-ease(.43,.58,abs(px)))
    sail = (px>.045)&((px-.045)*.68+py<.57)&(py>.02)
    jib = (px<-.16)&(py>-.13)&(px*.95-py+.43>0.)
    return image_bytes(paint(base,trim,.91*(mast+hull+wake+sail+jib)))


def rotate(q, v):
    axis = q[..., :3]
    return v+2*np.cross(axis,np.cross(axis,v)+q[..., 3:]*v)


def multiply(a,b):
    v, w = a[...,:3], a[...,3:]
    u, s = b[...,:3], b[...,3:]
    return np.concatenate((w*u+s*v+np.cross(v,u), w*s-np.sum(v*u,axis=-1,keepdims=True)),axis=-1)


def local_tracks(frames):
    # The game stores absolute skin transforms. Recover a parent-relative
    # skeleton without assuming a fixed IK segment length.
    samples = frames[:,:91].reshape(-1,13,7)
    q = samples[:,:,:4]
    q = q / np.linalg.norm(q,axis=-1,keepdims=True)
    t = rotate(q, REST) + samples[:,:,4:]
    relative_t, relative_q = t.copy(), q.copy()
    for j,parent in enumerate(PARENTS):
        if parent >= 0:
            inv = q[:,parent]*[-1.,-1.,-1.,1.]
            relative_t[:,j] = rotate(inv,t[:,j]-t[:,parent])
            relative_q[:,j] = multiply(inv,q[:,j])
    dot = (relative_q[1:]*relative_q[:-1]).sum(axis=-1)
    relative_q[1:] *= np.cumprod(np.where(dot<0,-1.,1.),axis=0)[...,None]
    return relative_t,relative_q


class Archive:
    def __init__(self):
        self.binary = bytearray()
        self.doc = {"asset":{"version":"2.0","generator":"Luma Bay Boardwalk"},"scene":0,
                    "scenes":[{"nodes":[]}],"nodes":[],"skins":[],"meshes":[],"materials":[],
                    "accessors":[],"bufferViews":[],"animations":[],"images":[],"textures":[]}

    def append(self, kind, value):
        self.doc[kind].append(value)
        return len(self.doc[kind])-1

    def view(self, data, target=None):
        self.binary.extend(bytes(-len(self.binary)%4))
        info = {"buffer":0, "byteOffset":len(self.binary), "byteLength":len(data)}
        if target:
            info["target"] = target
        self.binary.extend(data)
        return self.append("bufferViews",info)

    def accessor(self, values, shape, component=5126, target=None, bounds=False, normalized=False):
        a = np.ascontiguousarray(values,dtype=DTYPES[component]).reshape(-1,WIDTH[shape])
        if not len(a) or not np.isfinite(a).all():
            raise ValueError(f"Bad {shape} channel")
        info = {"bufferView":self.view(a.tobytes(),target),"type":shape,
                "componentType":component,"count":len(a)}
        if bounds:
            info.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
        if normalized:
            info["normalized"] = True
        return self.append("accessors",info)

    def shape_channel(self, vectors):
        # A blink need not allocate a row of zeros for every vertex on
        # the jaw. Use glTF core sparse accessors, without a decoder plugin.
        values = np.asarray(vectors,dtype="<f4")
        rows = np.flatnonzero(np.any(values!=0.,axis=1))
        if len(rows)*14+112 >= values.nbytes:
            return self.accessor(values,"VEC3",target=34962,bounds=True)
        info = {"componentType":5126,"type":"VEC3","count":len(values),
                "min":values.min(axis=0).tolist(),"max":values.max(axis=0).tolist()}
        if len(rows):
            info["sparse"] = {"count":len(rows),
                "indices":{"bufferView":self.view(rows.astype("<u2").tobytes()),"componentType":5123},
                "values":{"bufferView":self.view(values[rows].tobytes())}}
        return self.append("accessors",info)

    def skeleton(self, width=1.):
        for j,parent in enumerate(PARENTS):
            at = REST[j] if parent<0 else REST[j]-REST[parent]
            node = self.append("nodes",{"name":BONES[j],"translation":at.tolist()})
            if parent<0:
                self.doc["scenes"][0]["nodes"].append(node)
            else:
                self.doc["nodes"][parent].setdefault("children",[]).append(node)
        # Column-major inverse binds for the upright rest pose.
        inv = np.tile(np.eye(4),(len(BONES),1,1))
        inv[:,3,:3] = -REST
        self.append("skins",{"name":"Boardwalk","skeleton":0,"joints":list(range(len(BONES))),
                             "inverseBindMatrices":self.accessor(inv,"MAT4")})
        if width != 1.:
            # Width scales the entire animated figure in game space, not
            # each bone. Keep inverse binds and the knee solver unchanged.
            build = self.append("nodes",{"name":"Build","scale":[width,1.,1.],"children":[0]})
            self.doc["scenes"][0]["nodes"] = [build]

    def add_mesh(self, name, primitives, morph=False):
        mesh = {"name":name,"primitives":primitives}
        if morph:
            mesh["weights"] = [0.]*len(TARGETS)
            mesh["extras"] = {"targetNames":list(TARGETS)}
        node = self.append("nodes",{"name":name,"mesh":self.append("meshes",mesh),"skin":0})
        self.doc["scenes"][0]["nodes"].append(node)
        return node

    def animate(self, name, frames, fps, face_node):
        if frames.ndim != 2 or frames.shape[1]!=101:
            raise ValueError(f"Invalid frame data in {name}")
        samplers, tracks = [], []
        time = self.accessor(np.arange(len(frames))/fps, "SCALAR",bounds=True)

        def sample(node, channel, values, shape):
            if channel != "weights" and np.max(np.abs(values-values[0]))<1e-6:
                rest = self.doc["nodes"][node].get(channel,[0,0,0,1])
                if np.allclose(values[0],rest,atol=1e-6):
                    return
            output = self.accessor(values,shape)
            tracks.append({"sampler":len(samplers),"target":{"node":node,"path":channel}})
            samplers.append({"input":time,"output":output,"interpolation":"LINEAR"})

        pos,rot = local_tracks(frames)
        for j in range(len(BONES)):
            sample(j,"translation",pos[:,j],"VEC3")
            sample(j,"rotation",rot[:,j],"VEC4")
        sample(face_node,"weights",channels(frames),"SCALAR")
        self.append("animations",{"name":name,"channels":tracks,"samplers":samplers})

    def save(self,path):
        self.binary.extend(bytes(-len(self.binary)%4))
        self.doc["buffers"] = [{"byteLength":len(self.binary)}]
        payload = json.dumps(self.doc,separators=(",",":"),allow_nan=False).encode("utf-8")
        payload += b" "*(-len(payload)%4)
        head = struct.pack("<4sIII4s",b"glTF",2,28+len(payload)+len(self.binary),len(payload),b"JSON")
        body = struct.pack("<I4s",len(self.binary),b"BIN\0")
        path.write_bytes(head+payload+body+self.binary)


class Palette:
    def __init__(self,archive,profile,atlases):
        self.archive = archive
        self.look = profile["id"]
        self.cut = profile["cut"]
        self.shape = profile.get("shape",0)
        self.detail = profile.get("detail",0)
        self.colors = linear(np.asarray(profile["palette"]))
        self.atlases = atlases
        self.materials = {}

    def add(self, name, image=None, rough=.74, metal=0., mask=False):
        pbr = {"roughnessFactor":rough,"metallicFactor":metal}
        mat = {"name":name,"pbrMetallicRoughness":pbr}
        if image is not None:
            tile = self.archive.view(image)
            source = self.archive.append("images",{"name":name,"mimeType":"image/png","bufferView":tile})
            pbr["baseColorTexture"] = {"index":self.archive.append("textures",{"source":source})}
        if mask:
            mat.update(alphaMode="MASK",alphaCutoff=.44)
        self.materials[name] = self.archive.append("materials",mat)

    def get(self,name):
        if name in self.materials:
            return self.materials[name]
        if name=="Skin":
            self.add(name,self.skin(),.56)
        elif name=="Cornea":
            self.add(name,self.eye(),.33)
        elif name=="Alloy":
            self.add(name,rough=.32,metal=.65)
        elif name=="Mouth":
            self.add(name,rough=.45)
        elif name=="Acetate":
            self.add(name,rough=.21)
        elif name in ("Strands","Flyaways"):
            data = self.atlases["strand_detail"]
            fibre = (.91+2.03*(data[:,:,0]-.5)+.46*(data[:,:,2]-.5)).clip(.17,1.)
            solid = name=="Strands"
            ink = image_bytes(np.repeat(fibre[:,:,None],3,axis=2),None if solid else data[:,:,3])
            self.add(name,ink,.54,mask=not solid)
        elif name in ("Back","Print","Breton"):
            self.add(name,self.cloth(name),.78)
        elif name in ("Front","Fleet","Sunset","Hardhat"):
            self.add(name,insignia(self.look,name,self.colors),.49 if name=="Hardhat" else .78)
        else:
            self.add(name,rough=.8)
        return self.materials[name]

    def skin(self):
        cols = self.atlases["portrait_detail"]
        region = {1:(0,0,512),6:(0,0,512),7:(0,512,512),
                  3:(512,512,256),15:(512,512,256),2:(768,512,256),4:(768,512,256),
                  14:(768,512,256),5:(512,768,256),13:(512,768,256),16:(512,768,256)}
        x,y,n = region.get(self.look,(512,0,512))
        r,g,b,_ = cols[y:y+n,x:x+n].transpose(2,0,1)[:,:,:,None]
        amount = .98 if self.look==6 else .90
        v,u = np.indices((n,n),dtype=float)
        side = np.abs((u+.5)/n-.5)[:,:,None]*.20
        height = 1.658-(v+.5)[:,:,None]*.22/n
        if self.detail==1:
            marks = cols[:512,:512].reshape(n,512//n,n,512//n,4).mean(axis=(1,3))
            sun = 1.-ease(.013,.032,abs(height-1.552))
            r = r+sun*(np.minimum(r,marks[:,:,:1])-r)
            g = g+sun*(marks[:,:,1:2]-g)
        elif self.detail==3:
            g = np.minimum(1.,g*1.35+.09)
            amount *= .74
        tone = 1.+((r-.86)*amount+(b-.5)*.14)*np.array([.93,1.,1.11])
        tone *= 1.+g*np.array([.02,-.165,-.225])
        tone[:,:,2] *= 1.+.55*(b[:,:,0]-.5)
        if self.detail==2:
            beard = 1.-ease(1.512,1.54,height-.35*side)
            mouth = ease(.90,1.34,np.hypot(side/.032,(height-1.515)/.014))
            tone *= 1.-beard*mouth*(.83+.9*(b-.5))*np.array([.41,.34,.26])
        return image_bytes(.84*tone)

    def eye(self):
        y,x = np.indices((128,192),dtype=float)
        x = (x+.5)*36/192-18
        y = 12-(y+.5)*24/128
        radius = np.hypot(x,y)
        tile = self.atlases["portrait_detail"][768:,768:]
        stroma = tile[np.clip((128.-y*15.88).astype(int),0,255),
                      np.clip((128.+x*15.88).astype(int),0,255)]
        fibres, ring, fleck, edge = stroma.transpose(2,0,1)[:,:,:,None]
        hazel = self.colors[4]*(.43+1.23*(1.-ease(-5,5,y))[:,:,None])*(.28+1.55*fibres)
        hazel += (.81*ring+fleck)*np.array([.117,.067,.028])
        iris = (.095+.905*edge)*hazel
        iris = .008+ease(3.21,3.54,radius)[:,:,None]*(iris-.008)
        white = self.colors[3]*(np.array([.69,.69,.68])-ease(8.,18.,abs(x))[:,:,None]*[.22,.40,.42])
        tone = iris+(white-iris)*ease(7.21,7.53,radius)[:,:,None]
        tone *= 1.-.39*ease(0.,6.5,y)[:,:,None]
        tone += np.array([.81,.76,.64])*(1.-ease(.52,1.22,np.hypot(x-1.96,y-1.95)))[:,:,None]
        tone += np.array([.2,.22,.21])*(1.-ease(.11,.56,np.hypot(x+1.87,y+1.86)))[:,:,None]
        return image_bytes(tone)

    def cloth(self, name):
        atlas = self.atlases["club_prints"]
        if name=="Back":
            x = 512 if self.look==8 else 0
            src = atlas[:512,x:x+512]
            mask = src[:,:,3:4]
            return image_bytes(linear(src[:,:,:3])*mask+self.colors[8]*(1.-mask))
        if name=="Print":
            x = 512 if self.look==5 else 0
            mask = linear(atlas[512:,x:x+512,0:1])*(.95 if self.look==5 else .66)
            return image_bytes(self.colors[8]*(1.-mask)+self.colors[10]*mask)
        phase = np.arange(128)/128.
        dark, light = self.colors[9], self.colors[22]
        bands = (abs(phase-.5)<.205).astype(float)
        return image_bytes(np.tile((dark+(light-dark)*bands[:,None])[:,None,:],(1,8,1)))


def primitive(out, material, data, tri, group, morph=False):
    indices, remap = np.unique(tri.ravel(),return_inverse=True)
    pos = data["POSITION"][indices].astype(float)
    uv = data["TEXCOORD_0"][indices]
    packed = data["TEXCOORD_1"][indices]*16.
    normal = data["NORMAL"][indices]
    dye = uv[:,1,None]
    slot = (uv[:,0]*32.).astype(int)
    surface = np.clip(((packed % 1.)-.02)/.96,0.,1.)
    a,b = np.floor(packed).astype(int).T
    t = np.where(a==b,0.,np.clip(((packed[:,0] % 1.)-.12)/.46,0.,1.))
    t[t<.001] = 0.
    t[t>.999] = 1.
    joints = np.zeros((len(a),4),dtype=np.uint8)
    joints[:,0] = np.where(t==1,b,a)
    joints[:,1] = np.where((t>0)&(t<1),b,0)
    weights = np.zeros_like(joints,dtype=float)
    weights[:,1] = np.where(t==1,0.,t)
    weights[:,0] = 1.-weights[:,1]

    colors = material.colors[slot]*dye
    x,y,z = pos.T
    uv_map = None
    if group=="Skin":
        uv_map = np.clip(np.column_stack((.5+x/.20,(1.658-y)/.22)),.014,.986)
        colors *= 1./.84
        colors[slot==28] *= [.88,.79,.78]
    elif group=="Cornea":
        uv_map = np.column_stack((.5+(x-.0349*np.sign(x))/.036,.5-(y-1.57869)/.024))
        colors = np.repeat(dye,3,axis=1)
    elif group=="Mouth":
        u,v = surface.T
        teeth = ease(.09,.26,v)*(1.-ease(.35,.56,v))*(1.-ease(.23,.44,abs(u-.5)))
        colors[slot==21] = (np.array([.032,.004,.004])+teeth[:,None]*[.47,.40,.34])[slot==21]
    elif group=="Strands":
        uv_map = surface*np.where((slot==26)[:,None],[5.4,1.4],[.57,1.])
        colors *= 1.28
    elif group=="Flyaways":
        uv_map = surface*[.241,.976]+[(material.cut%4+.018)*.25,.012]
    elif group=="Print":
        uv_map = np.column_stack((x+.62*z,-y))*(3.15 if material.look==5 else 2.45)
        colors = np.repeat(dye,3,axis=1)
    elif group=="Breton":
        phase = y/.034
        uv_map = np.column_stack((np.full_like(x,.5),phase))
        colors = np.repeat(dye,3,axis=1)
    elif group in ("Front","Fleet","Sunset","Hardhat"):
        if group=="Hardhat":
            uv_map = np.column_stack((x/.034+.5,.5-(y-1.657)/.022))
        else:
            uv_map = np.column_stack((x/.49+.5,(1.48-y)/.51))
        uv_map = np.clip(uv_map,.003,.997)
        colors = np.repeat(dye,3,axis=1)
    elif group=="Back":
        uv_map = np.column_stack((x/.238+.5,(1.346-y)/.268)) if material.look==8 else (
                 np.column_stack((x/.210+.5,(1.338-y)/.217)))
        uv_map = np.clip(uv_map,[.005,.005],[.995,.938])
        colors = np.repeat(dye,3,axis=1)
    elif group=="Whiskers":
        u,v = surface.T
        tip = ease(.0,.28,v)*(1.-ease(.51,1.0,v))
        beard = (slot==26)[:,None]
        mask = tip*(.83-.59*ease(.08,.38,abs(u-.5)))
        colors = np.where(beard,colors*mask[:,None]+material.colors[0]*(.8-.8*mask[:,None]),colors)
    elif group=="Acetate":
        colors *= [.57,.65,.76]
        colors += ease(1.562,1.592,y)[:,None]*[.024,.032,.042]
    elif group=="Fabric":
        # Fold shadows and stonewashed knees use the existing vertex
        # colors. This keeps hems continuous without a second UV set.
        knees = 1.-ease(.0,.104,abs(y-.50))
        cuff = 1.-ease(.03,.127,abs(y-(.268 if material.look==3 else .154)))
        fade = (.5*knees*(1.-ease(-.075,-.022,z))+.37*cuff+.13*abs(x))*np.isin(slot,[11,12])
        fade *= .27 if material.look in (7,9) else 1.
        colors = colors*(1.+.53*fade[:,None])+fade[:,None]*[.026,.03,.037]

    deltas = displacements(material.look,pos,slot,dye[:,0],surface) if morph else {}
    if material.shape:
        on_head = (a==2)|(b==2)
        base, scale = fit(material.shape,pos,on_head)
        for key, delta in deltas.items():
            deltas[key] = fit(material.shape,pos+delta,on_head)[0]-base
        pos = base
        normal = normal/scale
        normal /= np.linalg.norm(normal,axis=1,keepdims=True)
    rgba = np.c_[np.clip(colors,0,1),np.ones(len(pos))]
    attrs = {
        "POSITION":out.accessor(pos,"VEC3",target=34962,bounds=True),
        "NORMAL":out.accessor(normal,"VEC3",target=34962),
        "COLOR_0":out.accessor(np.rint(65535*rgba),"VEC4",5123,34962,normalized=True),
        "JOINTS_0":out.accessor(joints,"VEC4",5121,34962),
        "WEIGHTS_0":out.accessor(weights,"VEC4",target=34962),
    }
    if uv_map is not None:
        attrs["TEXCOORD_0"] = out.accessor(uv_map,"VEC2",target=34962)
    result = {"attributes":attrs, "indices":out.accessor(remap,"SCALAR",5123,34963),
              "material":material.get(group)}
    if morph:
        result["targets"] = [{"POSITION":out.shape_channel(deltas[key])} for key in TARGETS]
    return result


def sections(out, palette, data, hair):
    tris = data["triangles"]
    mid = data["POSITION"][tris].mean(axis=1)
    x,y,z = mid.T
    slot = (data["TEXCOORD_0"][tris[:,0],0]*32).astype(int)
    binding = np.floor(data["TEXCOORD_1"][:,0]*16)
    face = (binding[tris]==2).all(axis=1) & (y>1.443) if not hair else np.zeros(len(x),bool)
    group = np.full(len(x),"Fabric",dtype="<U16")
    look = palette.look
    group[np.isin(slot,[16,23,31])] = "Alloy"
    if hair:
        group[np.isin(slot,[7,26])] = "Strands"
        group[slot==27] = "Flyaways"
        if palette.cut==4:
            group[(slot==21)&(z<-.120)] = "Hardhat"
    else:
        group[face & np.isin(slot,[0,28]) & (z<-.041)] = "Skin"
        group[face & np.isin(slot,[2,26])] = "Whiskers"
        group[face & (slot==3)] = "Cornea"
        group[face & (np.isin(slot,[1,29])|((slot==21)&(y<1.538)))] = "Mouth"
        if look in (5,16):
            group[face & (slot==(21 if look==5 else 30)) & (y>1.54)] = "Acetate"
        if look in (5,9,16):
            group[slot==8] = "Print"
        if look in (6,13):
            group[slot==9] = "Breton"
        if look in (0,1,2):
            group[(slot==8)&(z<-.025)] = "Front"
        if look==1:
            group[(slot==8)&(z>=-.025)] = "Fleet"
        if look==10:
            group[(slot==8)&(z>.045)] = "Sunset"
        if look in (0,2,8):
            group[(slot==8)&(z>.055)&(abs(x)<.14)&(y>1.03)&(y<1.36)] = "Back"
    parts, expression = [], []
    for on_face in [False,True]:
        # Godot 4.7.2's direct GLTFDocument loader can miss COLOR_0 on
        # surface zero when the material only occurs at that index. Start
        # each mesh with a shared material used later in the other one.
        first = "Fabric" if on_face else "Alloy"
        for label in sorted(np.unique(group[face==on_face]),key=lambda name: name!=first):
            batch = tris[(face==on_face)&(group==label)]
            item = primitive(out,palette,data,batch,str(label),on_face)
            (expression if on_face else parts).append(item)
    return parts,expression


def build(meshes, profile, fps, atlases):
    label = profile.get("slug", IDS[profile["id"]])
    result = Archive()
    result.skeleton(profile.get("width",1.))
    if "code" in profile:
        result.doc["asset"]["extras"] = {"boardwalk":profile["code"]}
    palette = Palette(result,profile,atlases)
    body, head = sections(result,palette,meshes["Look"+str(profile["id"])],False)
    hair, _ = sections(result,palette,meshes["Hair"+str(palette.cut)],True)
    result.add_mesh(label+"_body",body+hair)
    face_node = result.add_mesh(label+"_face",head,True)
    for clip, frames in profile["clips"].items():
        result.animate(clip,np.array(frames),fps,face_node)
    return result


def verify(doc, buf, source_count):
    """Check all channel references, weights and deformation tracks after writing."""
    assert len(doc["skins"][0]["joints"])==13 and len(doc["animations"])==5
    faces = 0
    for i,view in enumerate(doc["bufferViews"]):
        assert view["byteOffset"] % 4==0 and view["byteLength"]>0
        assert view["byteOffset"]+view["byteLength"]<=len(buf), i
    for i,accessor in enumerate(doc["accessors"]):
        assert np.isfinite(array(doc,buf,i)).all()
    for mesh in doc["meshes"]:
        for primitive_info in mesh["primitives"]:
            attrs = primitive_info["attributes"]
            pos = array(doc,buf,attrs["POSITION"])
            normal = array(doc,buf,attrs["NORMAL"])
            assert np.allclose(np.linalg.norm(normal,axis=1),1.,atol=.002)
            joints = array(doc,buf,attrs["JOINTS_0"])
            weights = array(doc,buf,attrs["WEIGHTS_0"])
            assert np.max(joints)<13 and np.allclose(weights.sum(axis=1),1.)
            indices = array(doc,buf,primitive_info["indices"])
            assert len(indices)%3==0 and indices.max()<len(pos)
            faces += len(indices)//3
            if mesh["name"].endswith("_face"):
                assert len(primitive_info["targets"])==len(TARGETS)
                for target in primitive_info["targets"]:
                    vectors = array(doc,buf,target["POSITION"])
                    assert len(vectors)==len(pos) and np.max(np.abs(vectors))<.035
    assert faces==source_count,(faces,source_count)
    for track in doc["animations"]:
        for part in track["channels"]:
            keys = track["samplers"][part["sampler"]]
            t = array(doc,buf,keys["input"])[:,0]
            values = array(doc,buf,keys["output"])
            channel = part["target"]["path"]
            assert np.all(np.diff(t)>0.) and t[0]==0.
            assert len(values)==len(t)*(len(TARGETS) if channel=="weights" else 1)
            if channel=="rotation":
                assert np.allclose(np.linalg.norm(values,axis=1),1.,atol=.00001)
                assert np.min(np.sum(values[1:]*values[:-1],axis=1))>.78
            if track["name"] in ("Idle","Walk","Run"):
                values = values.reshape(len(t),-1)
                assert np.allclose(values[0],values[-1],atol=.00001)
    return faces


def sample_custom(code, engine):
    """Ask the studio's own palette and validation code for one dressed actor."""
    godot = engine or shutil.which("godot") or shutil.which("godot4")
    if not godot:
        raise ValueError("Set --godot to the path of a Godot 4.7 editor executable.")
    WORK.mkdir(parents=True,exist_ok=True)
    common = [godot,"--headless","--path",str(ROOT),"--log-file",str(WORK/"export.log")]
    if not any((ROOT/".godot"/"imported").glob("boardwalk.glb-*.scn")):
        subprocess.run(common+["--editor","--import"],check=True,timeout=600)
    subprocess.run(common+["--fixed-fps","60","--script","res://tools/people/sample_poses.gd",
                            "--","--code="+code],check=True,timeout=90)
    return WORK/(code+".json")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--poses",type=Path,help="Use existing samples instead of requesting a studio pose bake")
    parser.add_argument("--output",type=Path,help="Destination folder for the GLB files")
    parser.add_argument("--godot",type=Path,help="Godot 4.7 editor executable for --code")
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--only",type=int,choices=range(len(IDS)))
    source.add_argument("--code",type=str.upper,help="One LB1 outfit code copied from Boardwalk Studio")
    source.add_argument("--residents",action="store_true",help="All named Studio variants")
    args = parser.parse_args()
    try:
        if args.code is not None:
            if not re.fullmatch(r"LB1(-[0-9A-HJ-NP-Z]{4}){3}", args.code):
                parser.error("Expected a code like LB1-6E53-2567-98A1")
            path = args.poses or sample_custom(args.code,args.godot)
        elif args.residents:
            path = args.poses or WORK/"residents.json"
        else:
            path = args.poses or WORK/"poses.json"
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError,ValueError,subprocess.SubprocessError) as error:
        parser.exit(1,f"Boardwalk: {error}\n")
    output = args.output or (Path.cwd() if args.code else WORK/("residents" if args.residents else "glb"))
    output.mkdir(parents=True,exist_ok=True)
    meshes = source_meshes(ASSETS/"boardwalk.glb")
    atlases = {name:np.asarray(Image.open(ASSETS/(name+".png")).convert("RGBA"),dtype=float)/255.
               for name in ("club_prints","portrait_detail","strand_detail")}
    if args.code:
        if len(data["looks"])!=1 or data["looks"][0].get("code")!=args.code:
            parser.error("Samples do not match the requested outfit")
    elif args.residents:
        slugs = [p.get("slug","") for p in data["looks"]]
        if len(set(slugs))!=18 or len(slugs)!=18 or not all(re.fullmatch(r"[a-z0-9_]+",s) for s in slugs):
            parser.error("Expected eighteen distinct residents")
    elif [p["id"] for p in data["looks"]]!=list(range(len(IDS))):
        parser.error("Expected all seventeen outfits in ascending order")
    for index,profile in enumerate(data["looks"]):
        i = profile["id"]
        if args.only is not None and i!=args.only:
            continue
        model = build(meshes,profile,data["fps"],atlases)
        filename = f"{index:02}_{profile['slug']}.glb" if args.residents else f"{i:02}_{IDS[i]}.glb"
        path = output/(args.code+".glb" if args.code else filename)
        model.save(path)
        doc, buf = read_glb(path)
        count = sum(len(meshes[k]["triangles"]) for k in ("Look"+str(i),"Hair"+str(profile["cut"])))
        verify(doc,buf,count)
        print(f"{path.name:23s} {count:5} triangles   {path.stat().st_size:8} B")
    print("PORTABLE_CHECK OK")


if __name__=="__main__":
    main()
