"""Assemble the deliverables from one clean commit, without user saves or editor caches.

python -B tools/people/release.py --output exports/boardwalk --godot <godot_console.exe>
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

from PIL import Image

from package_studio import ROOT, git, package
from windows_studio import export_windows


STILLS = (
    "acting","cast","fit-matrix","harbor","home","lea-before-after","lea-detail",
    "lea-portrait","lea-sunset","lea","neighbors","newcomers","niko-evening","pier",
    "portraits","promenade","quay-portraits","residents","studio-dyes","studio-gallery",
    "studio-hair","studio-ines","studio-lea","studio-residents","studio","wardrobe",
    "expressions","studio-smile",
)
GROUPS = (("base","poses","portable",17),("residents","residents","residents",18))
SYMBOLS = "0123456789ABCDEFGHJKLMNPQRSTUVWXYZ"


def execute(command, work, expected=None):
    """Use a separate user profile even for tests that exercise saved profiles."""
    app = work/"user"
    app.mkdir(exist_ok=True)
    env = dict(os.environ, PYTHONUTF8="1")
    # Keep user-installed NumPy and Pillow on the Python import path.
    # Only the game engine creates or reads the Studio preferences.
    if str(command[0]) != sys.executable:
        env.update(APPDATA=str(app), LOCALAPPDATA=str(app))
        if os.name!="nt":
            env.update(XDG_DATA_HOME=str(app),XDG_CACHE_HOME=str(app),XDG_CONFIG_HOME=str(app))
    proc = subprocess.run(command, cwd=work, env=env, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=600,
                          creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    log = proc.stdout.decode("utf-8","replace")
    if proc.returncode or "ERROR:" in log or (expected and expected not in log):
        raise RuntimeError(f"{command[0]} ({proc.returncode})\n{log[-2500:]}")
    if expected:
        print(next(line for line in log.splitlines() if expected in line),flush=True)


def run_editor(engine, work, script=None, options=(), expected=None, render=False):
    mode = ["--position","-4000,-4000","--resolution","440x260","--rendering-method","forward_plus"]
    cmd = [engine,"--path",work/"Studio","--log-file",work/"run.log"]
    cmd.extend(mode if render else ["--headless"])
    if script is None:
        cmd.extend(["--editor","--import"])
    else:
        cmd.extend(["--fixed-fps","60","--quit-after","3500","--script","res://"+script])
    if options:
        cmd.extend(["--",*options])
    execute(cmd,work,expected)


def metadata(path, group, index, look):
    with path.open("rb") as f:
        magic,version,length,n,kind = struct.unpack("<4sIII4s",f.read(20))
        if (magic,version,length,kind)!=(b"glTF",2,path.stat().st_size,b"JSON"):
            raise ValueError(f"Bad GLB header in {path.name}")
        doc = json.loads(f.read(n))
    if len(doc["skins"][0]["joints"])!=13 or len(doc["meshes"][1]["weights"])!=16:
        raise ValueError(f"Unexpected rig in {path.name}")
    triangles = 0
    for mesh in doc["meshes"]:
        for part in mesh["primitives"]:
            triangles += doc["accessors"][part["indices"]]["count"]//3
    clips = {}
    for animation in doc["animations"]:
        keys = doc["accessors"][animation["samplers"][0]["input"]]
        name = animation["name"]
        if len(look["clips"][name])!=keys["count"]:
            raise ValueError(f"Wrong length for {name} in {path.name}")
        clips[name] = {"samples":keys["count"],"seconds":round(keys["max"][0],5)}
    if set(clips)!={"Idle","Walk","Run","Jump","Greet"}:
        raise ValueError(f"Missing clip in {path.name}")
    code = look.get("code") or f"LB1-{SYMBOLS[look['id']]}{SYMBOLS[look['cut']]}00-1000-0000"
    if group=="residents" and doc["asset"]["extras"]["boardwalk"]!=code:
        raise ValueError(f"Outfit code mismatch for {path.name}")
    return {"id":index,"group":group,"name":look["name"],"code":code,
            "model":look["id"],"cut":look["cut"],"triangles":triangles,
            "path":group+"/"+path.name,"size":length,"clips":clips}


def export_models(engine,work,target):
    studio = work/"Studio"
    cache = studio/".godot"/"boardwalk"
    rows = []
    (target/"sheets").mkdir(parents=True)
    for group,poses,prefix,count in GROUPS:
        options = ["--residents"] if group=="residents" else []
        run_editor(engine,work,"tools/people/sample_poses.gd",options,f"BOARDWALK_POSES {count} looks")
        out = target/group
        execute([sys.executable,"-B",studio/"tools/people/portable.py","--output",out,*options],
                work,"PORTABLE_CHECK OK")
        run_editor(engine,work,"tools/people/check_portable.gd",
                   [*options,"--folder="+out.as_posix()],"PORTABLE_IMPORT",True)
        looks = json.loads((cache/(poses+".json")).read_text("utf-8"))["looks"]
        models = sorted(out.glob("*.glb"))
        if len(looks)!=count or len(models)!=count:
            raise ValueError(f"Expected {count} {group} outfits")
        for i,(look,path) in enumerate(zip(looks,models)):
            if not path.name.startswith(f"{i:02}_"):
                raise ValueError(f"Model ordering mismatch for {path.name}")
            rows.append(metadata(path,group,i,look))
        for view in ("bodies","portraits","back"):
            asset = cache/f"{prefix}-{view}.jpg"
            with Image.open(asset) as sheet:
                if sheet.size!=(2364,1608):
                    raise ValueError(f"Unexpected preview dimensions in {asset.name}")
                sheet.verify()
            shutil.copyfile(asset,target/"sheets"/asset.name)
    if len({r["code"] for r in rows})!=35:
        raise ValueError("Repeated outfit code")
    run_editor(engine,work,"tools/game/player/capture_wardrobe.gd",["--cutouts"],
               "WARDROBE_CUTOUTS 35 720x900 true",True)
    for row in rows:
        image = studio/".godot"/"cast"/"forward_plus"/"cards"/row["group"]/f"{row['id']:02}.png"
        with Image.open(image) as card:
            if card.size!=(720,900) or card.mode!="RGBA" or card.getextrema()[3]!=(0,255):
                raise ValueError(f"Bad portrait {image.name}")
        portrait = Path("portraits")/Path(row["path"]).with_suffix(".png")
        (target/portrait).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(image,target/portrait)
        row["portrait"] = portrait.as_posix()
    return rows


def catalog(template, rows, models):
    if template.count("__BOARDWALK_DATA__")!=1:
        raise ValueError("Invalid catalog template")
    code = json.dumps(rows,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    html = template.replace("__BOARDWALK_DATA__",code)
    (models/"index.html").write_text(html,encoding="utf-8")
    (models/"catalog.json").write_text(json.dumps(rows,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")


def archive(source,output):
    """Only copy regular files from freshly assembled folders into the ZIP."""
    entries = sorted(p for p in source.rglob("*") if p.is_file())
    with zipfile.ZipFile(output,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for path in entries:
            relative = path.relative_to(source)
            if (path.is_symlink() or any(p in {".godot",".git","__pycache__"} for p in relative.parts)
                    or path.suffix in {".log",".tmp",".pyc"}):
                raise ValueError(f"Unexpected package entry {relative}")
            z.write(path,relative.as_posix(),compress_type=zipfile.ZIP_STORED
                    if path.suffix in {".jpg",".mp4",".png"} else zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(output) as z:
        if len(z.namelist())!=len(entries) or z.testzip() is not None:
            raise ValueError(f"Archive verification failed: {output}")
    print(f"{output.name}   {len(entries)} files   {output.stat().st_size:,} bytes",flush=True)


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024*1024),b""):
            h.update(block)
    return h.hexdigest()


def release(engine,output,ref):
    if not engine.is_file():
        raise FileNotFoundError(engine)
    out = output.resolve()
    if out==ROOT or out in ROOT.parents or ".git" in out.parts:
        raise ValueError("Choose a separate release folder")
    if out.exists() and any(p.name not in {".gitignore",".gdignore"} for p in out.iterdir()):
        raise ValueError(f"Choose a new or empty destination: {out}")
    commit = git("rev-parse","--verify","--end-of-options",ref+"^{commit}").decode().strip()

    def source(name):
        return git("show",commit+":"+name)

    template = source("tools/people/catalog.html").decode()
    guide = source("tools/people/README.md").decode()
    scratch = ROOT/".godot"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="boardwalk-release-",dir=scratch) as root:
        work = Path(root)
        delivery = work/"delivery"
        bundle = delivery/"Boardwalk"
        bundle.mkdir(parents=True)
        studio = bundle/"Studio"
        package(studio,commit)
        # Import into a disposable copy. The shipping Studio stays clean.
        shutil.copytree(studio,work/"Studio")
        run_editor(engine,work)
        run_editor(engine,work,"tools/people/check_studio.gd",expected="STUDIO_SMOKE looks=17 residents=18")
        run_editor(engine,work,"scripts/life/check_pedestrian_models.gd",expected='"passed":true')
        export_windows(studio,bundle/"Windows",engine)
        rows = export_models(engine,work,bundle/"Models")
        catalog(template,rows,bundle/"Models")
        (bundle/"README.md").write_text(guide,encoding="utf-8")
        (studio/"README.md").write_text("# Luma Bay · Boardwalk\n\nОткройте project.godot в Godot 4.7.2 и нажмите F5.\n\n## Гардероб"+
                guide.split("## Гардероб",1)[1],encoding="utf-8")
        intro = ("# Luma Bay · Boardwalk\n\nОткройте index.html в браузере или выберите GLB в папке base "
                 "или residents. В студийном ракурсе показаны игровые материалы, в остальных трёх видах — "
                 "импортированные GLB. Нажмите на карточку, чтобы получить PNG из папки portraits. "
                 "Все текстуры встроены. В catalog.json содержатся коды гардероба, размеры и клипы. "
                 "Модели, материалы и анимации созданы для Luma Bay.\n\n")
        usage = guide.split("**Переносимые персонажи.**",1)[1].split("**Игровая библиотека.**",1)[0]
        (bundle/"Models"/"README.md").write_text(intro+usage.strip().replace("Models/base","base").replace(
               "Models/residents","residents")+"\n",encoding="utf-8")
        previews = bundle/"Previews"
        previews.mkdir()
        for filename in [*(image+".jpg" for image in STILLS),"photo-lea.png","photo-mariner.png","motion.mp4"]:
            content = source("previews/game/people/"+filename)
            (previews/filename).write_bytes(content)
        files = {f.relative_to(bundle).as_posix():digest(f) for f in sorted(bundle.rglob("*")) if f.is_file()}
        manifest = {"commit":commit,"characters":len(rows),"clips":sum(len(r["clips"]) for r in rows),
                    "samples":sum(c["samples"] for r in rows for c in r["clips"].values()),"sha256":files}
        (bundle/"manifest.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
        for folder,name in ((bundle,"Full"),(bundle/"Models","GLB"),(bundle/"Windows","Windows-x64")):
            archive(folder,delivery/f"Boardwalk-{name}.zip")
        checksums = [f"{digest(p)}  {p.name}\n" for p in sorted(delivery.glob("*.zip"))]
        (delivery/"SHA256SUMS.txt").write_text("".join(checksums),encoding="ascii")
        out.mkdir(parents=True,exist_ok=True)
        (out/".gdignore").touch(exist_ok=True)
        for obj in delivery.iterdir():
            if obj.is_dir():
                shutil.copytree(obj,out/obj.name)
            else:
                shutil.copyfile(obj,out/obj.name)
                if digest(obj)!=digest(out/obj.name):
                    raise OSError(f"Delivery copy mismatch: {obj.name}")
    print(f"BOARDWALK_RELEASE {len(rows)} models, {manifest['clips']} clips, {manifest['samples']} frames")
    print(out)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",type=Path,required=True,help="Local Godot 4.7.2 console editor")
    parser.add_argument("--output",type=Path,required=True,help="Empty output folder")
    parser.add_argument("--ref",default="HEAD",help="Git revision to package")
    args = parser.parse_args()
    release(args.godot.resolve(),args.output,args.ref)
