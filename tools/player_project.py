"""Assemble a standalone player tree. Never copy editor state, credentials or server code."""
import argparse
import json
from pathlib import Path
import re
import shutil
import tempfile

ROOT=Path(__file__).resolve().parents[1]
TYPES={
    "assets": {".bin",".png",".webp",".glb",".svg",".ttf",".txt"},
    "loot": {".gd",".png"},
    "scripts": {".gd",".gdshader"},
    "scenes": {".tscn"},
    "data": {".json"},
}

def assemble(output,endpoint="",disposable=False,studio_preview=False):
    if studio_preview and (endpoint or disposable):
        raise ValueError("A local Studio preview cannot target a realm")
    if endpoint and not re.fullmatch(r"wss://[A-Za-z0-9.-]+(?::[0-9]{1,5})?/realm",endpoint):
        raise ValueError("Expected wss://host/realm")
    output=Path(output).resolve()
    if output.exists(): raise FileExistsError(output)
    if output.is_relative_to(ROOT): raise ValueError("Use a directory outside the source checkout")
    output.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        dst=Path(temp)/"client"
        dst.mkdir()
        project=(ROOT/"project.godot").read_text()
        if "[cross]" in project:raise ValueError("Review project settings before packaging")
        (dst/"project.godot").write_text(project+'\n[cross]\nplayer_only=true\ndisposable='+json.dumps(disposable)+'\nrealm_url='+json.dumps(endpoint)+'\n')
        shutil.copyfile(ROOT/"export_presets.cfg",dst/"export_presets.cfg")
        for tree,types in TYPES.items():
            for src in (ROOT/tree).rglob("*"):
                if src.is_symlink(): raise ValueError(src)
                if not src.is_file() or src.suffix not in types:continue
                rel=src.relative_to(ROOT)
                if "gm" in rel.parts or rel.name=="gm_catalog.gd":continue
                target=dst/rel
                target.parent.mkdir(exist_ok=True,parents=True)
                if src.suffix!=".gd":
                    shutil.copyfile(src,target)
                    continue
                body=src.read_text()
                if rel.as_posix()=="scripts/main.gd":
                    body=body.split("# Opt-in, read-only browser acceptance probe.")[0]
                    body=re.sub(r"(?m)^\s*(?:qa=JavaScriptBridge|if qa: observe).*?$","",body)
                if rel.as_posix()=="scripts/ui/shell.gd":
                    body=body[:body.index('func studio_preview():')]+'func studio_preview():\n\treturn false\n\n'+body[body.index('func realm_url():'):]
                    if studio_preview:
                        # Exercise the existing offline profile on the private test site.
                        # Never set an account's age, change its stats or connect to a realm.
                        body=body.replace("func studio_preview():\n\treturn false","func studio_preview():\n\treturn true")
                        body=body.replace('preview_age=0','preview_age=2')
                        body=body.replace('\t\t\tbutton(box,"เข้าสู่ระบบออนไลน์",show_page.bind("auth"),0,2)',
                                          '\t\t\tlabel_ui(box,"ทดสอบโมเดลผู้ใหญ่ • เล่นในเครื่อง",17)')
                if studio_preview and rel.as_posix()=="scripts/ui/field.gd":
                    body=body.replace("var preview_age=0","var preview_age=2")
                    body=body.replace("h,font,g.age(u),style_job",
                                      "h,font,2 if (p and u.id==p.id) or u==preview_user else g.age(u),style_job")
                if re.search(r'test_gm|gm_catalog|GM_ACCOUNT|scripts/gm/|res://server/|func admin\(|threeAgeQA|CROSS_TICKET|BRIDGE_KEY',body):
                    raise ValueError(f"Development source in player {rel}")
                target.write_text(body)
        if len(list((dst/"data").glob("*.json")))!=24:raise ValueError("Missing data")
        dst.rename(output)
if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("destination")
    parser.add_argument("--endpoint",default="",help="Native WSS endpoint. Web uses same-origin HTTPS.")
    parser.add_argument("--disposable",action="store_true")
    parser.add_argument("--studio-preview",action="store_true",help="Private offline character acceptance build only")
    args=parser.parse_args()
    assemble(args.destination,args.endpoint,args.disposable,args.studio_preview)
