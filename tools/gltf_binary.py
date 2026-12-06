"""Shared binary glTF writing and Godot import settings for Luma Bay assets."""
from array import array
from contextlib import contextmanager
import json
import os
from pathlib import Path
import re
import struct
import sys
import tempfile


def rgb_bytes(s):
    return bytes.fromhex(s.removeprefix("#"))


def linear_color(s):
    values = (v / 255 for v in rgb_bytes(s))
    return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in values)


def pack_values(fmt, values):
    result = array(fmt, values)
    if sys.byteorder != "little":
        result.byteswap()
    return result.tobytes()


class BinaryGltf:
    def view(self, data, target=None):
        self.binary.extend(b"\x00" * (-len(self.binary) % 4))
        value = {"buffer": 0, "byteOffset": len(self.binary), "byteLength": len(data)}
        if target is not None:
            value["target"] = target
        self.binary.extend(data)
        views = self.doc["bufferViews"]
        views.append(value)
        return len(views) - 1

    def accessor(self, data, component, shape, count, target, limits=None, normalized=False):
        acc = {"bufferView": self.view(data, target), "componentType": component, "count": count, "type": shape}
        if limits:
            acc["min"], acc["max"] = limits
        if normalized:
            acc["normalized"] = True
        self.doc["accessors"].append(acc)
        return len(self.doc["accessors"]) - 1

    def node(self, name, **kwargs):
        self.doc["nodes"].append(dict(name=name, **kwargs))
        return len(self.doc["nodes"]) - 1

    def bytes(self):
        self.doc["buffers"] = [{"byteLength": len(self.binary)}]
        payload = json.dumps(self.doc, ensure_ascii=False, separators=(",", ":"), allow_nan=False).encode("utf-8")
        payload += b" " * (-len(payload) % 4)
        binary = bytes(self.binary) + b"\x00" * (-len(self.binary) % 4)
        return (struct.pack("<4sII", b"glTF", 2, 28 + len(payload) + len(binary)) +
                struct.pack("<I4s", len(payload), b"JSON") + payload +
                struct.pack("<I4s", len(binary), b"BIN\x00") + binary)


def replace_if_changed(path, data):
    if path.exists() and path.read_bytes() == data:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=path.stem + ".", suffix=".tmp", delete=False) as out:
        temp = Path(out.name)
        out.write(data)
    try:
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def embedded_textures(asset_path, *, basis_universal=False, import_script=None, generate_lods=None):
    # Keep embedded textures inside the imported scene, without new source files.
    path = asset_path.with_suffix(".glb.import")
    key = "gltf/embedded_image_handling"
    setting = key + ("=2" if basis_universal else "=3")
    if path.exists():
        settings = path.read_text(encoding="utf-8")
        option = re.compile(r"(?m)^gltf/embedded_image_handling=\d+$")
        if option.search(settings):
            settings = option.sub(setting, settings)
        else:
            settings = settings.rstrip() + "\n" + setting + "\n"
    else:
        settings = '[remap]\n\nimporter="scene"\n\n[params]\n\n' + setting + '\n'
    if import_script:
        entry = 'import_script/path=' + json.dumps(import_script)
        if re.search(r"(?m)^import_script/path=.*$", settings):
            settings = re.sub(r"(?m)^import_script/path=.*$", lambda _: entry, settings)
        else:
            settings = settings.rstrip() + "\n" + entry + "\n"
    if generate_lods is not None:
        entry = "meshes/generate_lods=" + str(generate_lods).lower()
        if re.search(r"(?m)^meshes/generate_lods=.*$", settings):
            settings = re.sub(r"(?m)^meshes/generate_lods=.*$", lambda _: entry, settings)
        else:
            settings = settings.rstrip() + "\n" + entry + "\n"
    replace_if_changed(path, settings.encode("utf-8"))


def read_gltf(path):
    with path.open("rb") as file:
        header = file.read(20)
        if len(header) != 20 or header[:4] != b"glTF" or header[16:] != b"JSON":
            raise ValueError(f"Invalid GLB: {path}")
        return json.loads(file.read(struct.unpack_from("<I", header, 12)[0]))


@contextmanager
def library_lock(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a+b") as handle:
        if os.name == "nt":
            import msvcrt
            handle.seek(0)
            msvcrt.locking(handle.fileno(), msvcrt.LK_LOCK, 1)
        else:
            import fcntl
            fcntl.flock(handle, fcntl.LOCK_EX)
        yield
