"""Write docs/assets/catalog.md: every 3D model with its reference image, prompt,
triangle count, size and where the game uses it.

Run from the repository root:  python -I tools/make_catalog.py
"""
import json
import os
import re
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS = os.path.join(ROOT, "assets", "models")
REF = os.path.join(ROOT, "assets", "ref")
OUT = os.path.join(ROOT, "docs", "assets", "catalog.md")

GROUPS = [
    ("boat", "배"),
    ("ajeossi_", "캐릭터"),
    ("fp_", "1인칭 손"),
    ("harbor_", "항구"),
    ("island_", "구역 랜드마크"),
    ("prop_", "구역 랜드마크"),
    ("fish_", "물고기"),
    ("junk_", "물고기"),
    ("shark", "위협·생물"),
    ("seagull", "소품"),
    ("", "소품"),
]


def group_of(mid):
    for prefix, name in GROUPS:
        if mid.startswith(prefix):
            return name
    return "소품"


def glb_info(path):
    """Triangle count and whether the file carries skins / animations."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:4] != b"glTF":
        return None, False, 0
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + length])
    acc = doc.get("accessors", [])
    tris = 0
    for mesh in doc.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if prim.get("mode", 4) != 4:
                continue
            if "indices" in prim:
                tris += acc[prim["indices"]]["count"] // 3
            else:
                tris += acc[prim["attributes"]["POSITION"]]["count"] // 3
    return tris, bool(doc.get("skins")), len(doc.get("animations", []))


def zone_names():
    src = open(os.path.join(ROOT, "src", "data.gd"), encoding="utf-8").read()
    return dict(re.findall(r'^	"(\w+)": \{"name": "([^"]+)"', src, re.M))


def fish_table():
    """id -> (No., Korean name, zones) from src/data.gd."""
    src = open(os.path.join(ROOT, "src", "data.gd"), encoding="utf-8").read()
    out = {}
    for n, m in enumerate(re.finditer(r'\{"id": "([a-z_]+)", "name": "([^"]+)".*?"zones": \{([^}]*)\}', src, re.S), 1):
        weights = [(z, int(w)) for z, w in re.findall(r'"(\w+)": (\d+)', m.group(3))]
        zones = [z for z, w in weights if w >= 5] or [z for z, w in weights]
        out[m.group(1)] = (n, m.group(2), zones)
    return out


def code_users(mid):
    hits = []
    for dirpath, _, files in os.walk(os.path.join(ROOT, "src")):
        for fn in files:
            if fn.endswith(".gd"):
                p = os.path.join(dirpath, fn)
                if '"%s"' % mid in open(p, encoding="utf-8").read():
                    hits.append(os.path.relpath(p, ROOT).replace("\\", "/"))
    return hits


def main():
    fish = fish_table()
    zname = zone_names()
    rows = {}
    for fn in sorted(os.listdir(MODELS)):
        if not fn.endswith(".glb"):
            continue
        mid = fn[:-4]
        tris, skinned, anims = glb_info(os.path.join(MODELS, fn))
        size_kb = os.path.getsize(os.path.join(MODELS, fn)) // 1024
        ref = os.path.exists(os.path.join(REF, mid + ".png"))
        prompt = os.path.exists(os.path.join(REF, "prompts", mid + ".txt"))
        raw = os.path.exists(os.path.join(REF, "tripo_raw", mid + ".glb"))
        users = code_users(mid)
        if mid in fish:
            users = ["src/data.gd (도감 No.%02d)" % fish[mid][0]]
        rows.setdefault(group_of(mid), []).append((mid, tris, skinned, anims, size_kb, ref, prompt, raw, users))

    total = sum(len(v) for v in rows.values())
    lines = [
        "# 에셋 카탈로그 — 3D 모델",
        "",
        "> 자동 생성 문서: `python -I tools/make_catalog.py`. 손으로 고치지 말고 스크립트를 다시 돌린다.",
        "> 만드는 법은 [위키 asset-pipeline.md](../wiki/asset-pipeline.md). 모델은 `assets/models/`, 참조 이미지는 `assets/ref/<id>.png`,",
        "> 프롬프트는 `assets/ref/prompts/<id>.txt`, Tripo 원본(meshopt 압축)은 `assets/ref/tripo_raw/<id>.glb`.",
        "> Tripo 작업 키는 `fishing-<id>-v1`(생성), `fishing-<id>-export-v1`(내보내기).",
        "",
        "모델 %d개." % total,
        "",
        "| 분류 | 개수 |",
        "|---|---|",
    ]
    order = ["배", "캐릭터", "1인칭 손", "항구", "구역 랜드마크", "위협·생물", "소품", "물고기"]
    for g in order:
        if g in rows:
            lines.append("| [%s](#%s) | %d |" % (g, g.replace(" ", "-").replace("·", ""), len(rows[g])))
    for g in order:
        if g not in rows:
            continue
        lines += ["", "## " + g, ""]
        if g == "물고기":
            rows[g].sort(key=lambda r: fish.get(r[0], (99,))[0])
            lines += ["| 참조 | id | 도감 | 이름 | 주 구역 | 삼각형 | 크기 |", "|---|---|---|---|---|---|---|"]
        else:
            lines += ["| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |", "|---|---|---|---|---|---|---|"]
        for mid, tris, skinned, anims, size_kb, ref, prompt, raw, users in rows[g]:
            img = '<img src="../../assets/ref/%s.png" width="72">' % mid if ref else "—"
            tri = "{:,}".format(tris) if tris is not None else "(압축됨)"
            if g == "물고기":
                no, name, zones = fish.get(mid, (0, "?", []))
                lines.append("| %s | `%s` | %s | %s | %s | %s | %d KB |" % (
                    img, mid, "No.%02d" % no if no else "—", name, ", ".join(zname.get(z, z) for z in zones), tri, size_kb))
            else:
                rig = ("리깅, 애니 %d" % anims) if skinned else ("애니 %d" % anims if anims else "—")
                src = " · ".join(x for x, ok in (("프롬프트", prompt), ("Tripo 원본", raw)) if ok) or "—"
                use = "<br>".join("`%s`" % u for u in users) or "(안 씀)"
                lines.append("| %s | `%s` | %s | %d KB | %s | %s | %s |" % (img, mid, tri, size_kb, rig, src, use))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", os.path.relpath(OUT, ROOT), total, "models")


if __name__ == "__main__":
    main()
