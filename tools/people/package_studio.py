"""Build the standalone Boardwalk Studio from one committed Luma Bay snapshot.

python -B tools/people/package_studio.py --output .godot/boardwalk-studio [--ref HEAD]
"""

import argparse
import io
from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[2]
SCENE = "scenes/boardwalk_studio.tscn"
PAVING = "scripts/world/paving_patch.gd"


def manifest():
    """Keep the package independent of unrelated additions to the game."""
    yield SCENE
    yield "project.godot"
    yield "default_bus_layout.tres"
    # Native resources for the avatar's sip animation. No vehicle scene or importer.
    yield "assets/people/boardwalk_takeaway.res"
    yield "assets/people/lirio_mug.res"
    yield "tools/people/portable.py"
    yield "tools/people/portable_face.py"
    for module in (
        "make_walker_models", "marea_leads", "marea_portraits", "marea_street",
        "marea_barista", "marea_skater", "marea_mariner", "marea_runner",
        "marea_photographer", "marea_visitor",
    ):
        yield f"scripts/life/{module}.py"

    scripts = (
        "attention.gd", "check_pedestrian_models.gd", "fitting_room.gd",
        "native_fall.gd", "pedestrians.gd", "reaction.gd", "studio_style.gd",
        "style_book.gd", "walker_batches.gd", "wardrobe.gd",
        "expression.gdshaderinc", "walker_rig.gdshaderinc",
        "garment.gdshader", "head_detail.gdshader", "head_distance.gdshader",
        "shoe_contact.gdshader", "studio_backdrop.gdshader",
    )
    for path in (
        *(f"scripts/life/{name}" for name in scripts),
        "scripts/game/player/avatar.gd", "scripts/game/player/footsteps.gd",
        "scripts/game/player/hand_pose.gd", "scripts/game/player/reply.gd", "scripts/game/player/sip.gd",
        "scripts/game/jobs/contacts.gd", PAVING,
        "scripts/audio/sounds.gd", "scripts/audio/profiles.gd",
        "tools/game/player/capture_wardrobe.gd", "tools/game/performance/boardwalk.gd",
        "tools/people/check_studio.gd", "tools/people/check_portable.gd",
        "tools/people/sample_poses.gd",
    ):
        yield path
        yield path + ".uid"

    textures = ("club_prints.png", "portrait_detail.png", "strand_detail.png",
                "lineup.jpg", "residents.jpg", "terrace.jpg")
    surfaces = ("brick", "business", "concrete", "gravel", "lawn",
                "path", "run", "sandal", "stone", "wood")
    steps = (f"step_{surface}{i}" for surface in surfaces for i in range(4))
    for path in (
        "assets/people/boardwalk.glb",
        *(f"assets/people/{name}" for name in textures),
        *(f"assets/audio/{name}.wav" for name in (*steps, "land0", "land1", "land2", "cloth", "jump")),
    ):
        yield path
        yield path + ".import"


def git(*args, data=b""):
    result = subprocess.run(["git", *args], cwd=ROOT, input=data, capture_output=True)
    if result.returncode:
        raise ValueError(result.stderr.decode("utf-8", "replace").strip())
    return result.stdout


def snapshot(commit):
    """Use raw blobs, independent of staged files, checkout filters and autocrlf."""
    paths = sorted(manifest())
    entries = git("ls-tree", "-z", commit, "--", *paths)
    blobs = {}
    for entry in entries.split(b"\0"):
        if not entry:
            continue
        metadata, raw_path = entry.split(b"\t", 1)
        mode, kind, oid = metadata.split()
        if kind != b"blob" or mode not in (b"100644", b"100755"):
            raise ValueError(f"Expected a regular file at {raw_path.decode()}")
        blobs[raw_path.decode()] = oid
    missing = sorted(set(paths) - blobs.keys())
    if missing:
        raise ValueError(f"Missing files in {commit}: {', '.join(missing)}")

    # One Git process for all the assets. The length in each header excludes
    # the newline that follows the blob, including for binary GLB and WAV data.
    request = b"".join(blobs[path] + b"\n" for path in paths)
    stream = io.BytesIO(git("cat-file", "--batch", data=request))
    files = {}
    for path in paths:
        oid, kind, size = stream.readline().split()
        files[path] = stream.read(int(size))
        if oid != blobs[path] or kind != b"blob" or stream.read(1) != b"\n":
            raise ValueError(f"Invalid Git data for {path}")
    return files


def footsteps_paving(source):
    """Keep the two geometry helpers without loading the city's terrain."""
    parts = ["extends RefCounted",
             "## Boardwalk Studio subset of Luma Bay paving_patch.gd for footsteps."]
    for name in ("xz", "hits_trail"):
        methods = re.findall(rf"^static func {name}\(.*?(?=^\S|\Z)", source, re.M | re.S)
        if len(methods) != 1:
            raise ValueError(f"Expected one static {name} method in {PAVING}")
        parts.append(methods[0].rstrip())
    return "\n\n".join(parts) + "\n"


def project_settings(game):
    # Use the same window and UI scaling as this revision of the game.
    keys = (
        "window/size/viewport_width", "window/size/viewport_height",
        "window/size/window_width_override", "window/size/window_height_override",
        "window/stretch/mode",
    )
    display = {line.partition("=")[0]: line for line in game.splitlines()}
    for key in keys:
        if key not in display:
            raise ValueError(f"Missing {key} in project.godot")
    window = "\n".join(display[key] for key in keys)
    return f'''config_version=5

[application]

config/name="Luma Bay Boardwalk"
config/use_custom_user_dir=true
config/custom_user_dir_name="Luma Bay Boardwalk"
run/main_scene="res://{SCENE}"
config/features=PackedStringArray("4.7", "Forward Plus")

[display]

{window}

[rendering]

renderer/rendering_method="forward_plus"
renderer/rendering_method.mobile="gl_compatibility"
anti_aliasing/quality/msaa_3d=1

[shader_globals]

city_twilight={{
"type": "float",
"value": 0.0
}}
'''


def sources(commit):
    return f"""# Материалы Luma Bay Boardwalk

Студия собрана из коммита Luma Bay `{commit}`.

* [Персонажи Boardwalk](assets/people/boardwalk.glb), одежда, причёски и атласы
  принтов, лиц и волос созданы для Luma Bay. [Генератор](scripts/life/make_walker_models.py)
  использует Python, NumPy и Pillow. Анимацию и мимику рассчитывают игровые скрипты
  и шейдеры из `scripts/life/` и [контроллер игрока](scripts/game/player/avatar.gd).
* [Базовые комплекты](assets/people/lineup.jpg) и [жители](assets/people/residents.jpg) сняты в Godot с этих моделей
  [скриптом студии](tools/game/player/capture_wardrobe.gd) в режиме `--lineup`.
* [Вид на залив](assets/people/terrace.jpg) подготовлен из фона Pacific
  `overlook.png`, созданного для Luma Bay встроенным генератором изображений
  OpenAI по макету Pacific 2.0. Интерфейс и персонажей отрисовывает Godot.
* Звуки шагов, прыжка, приземления и движения ткани в `assets/audio/`
  подготовлены для Luma Bay. Из [модуля покрытий](scripts/world/paving_patch.gd)
  сохранены только функции `xz` и `hits_trail` для определения поверхности под ногами.
* [Переносимые GLB](tools/people/portable.py) используют скелет из 13 костей,
  записанные по игровым позам движения и 16 [каналов мимики](tools/people/portable_face.py).
  Экспортёр не нужен для запуска студии.
"""


def package(output, ref):
    output = output.resolve()
    if output == ROOT or output in ROOT.parents or ".git" in output.parts:
        raise ValueError(f"Refusing to overwrite the source project or repository at {output}")
    if output.exists() and (not output.is_dir() or any(output.iterdir())):
        raise ValueError(f"Choose a new or empty output directory: {output}")

    commit = git("rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()
    files = snapshot(commit)
    files[PAVING] = footsteps_paving(files[PAVING].decode()).encode()
    files["project.godot"] = project_settings(files["project.godot"].decode()).encode()
    files["SOURCES.md"] = sources(commit).encode()

    # Check static resource paths before creating the output directory.
    for path, content in files.items():
        if path.endswith((".tscn", ".gd", ".gdshader", ".gdshaderinc", ".tres")):
            for resource in re.findall(r'''["']res://([^"'\r\n]+)["']''', content.decode()):
                if not resource.endswith("/") and resource not in files:
                    raise ValueError(f"{path} requires unpackaged resource {resource}")

    for path, content in files.items():
        target = output / path
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as file:
            file.write(content)
    print(f"Boardwalk Studio {commit} ({len(files)} files, {sum(map(len, files.values()))} bytes)")
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True, help="New or empty project folder")
    parser.add_argument("--ref", default="HEAD", help="Git commit, branch or tag (default HEAD)")
    args = parser.parse_args()
    try:
        package(args.output, args.ref)
    except (OSError, ValueError) as error:
        parser.exit(1, f"Boardwalk Studio: {error}\n")
