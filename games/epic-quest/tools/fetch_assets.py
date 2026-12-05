#!/usr/bin/env python3
"""Downloads and post-processes the CC0 3D asset packs used by Epic Quest.

Run from the project root (games/epic-quest):  python3 tools/fetch_assets.py

All sources are CC0 1.0 (public domain). See CREDITS.md for authors and links.
The script uses the GitHub contents API through the `gh` CLI (or plain HTTPS to
api.github.com when `gh` is missing) so it works in restricted CI sandboxes.

Post-processing:
  * animations are stripped from every rig except the shared animation library
    (all KayKit characters share one 41-bone rig, so one library drives them all)
  * glTF files with embedded base64 buffers are converted to binary .glb
  * large textures are downscaled (mobile budget: 512 px for bark/rock, 256 px for foliage)
  * normal maps are dropped (the stylised look does not need them, saves ~40 MB)
"""
from __future__ import annotations

import base64
import io
import json
import os
import shutil
import struct
import subprocess
import sys
import urllib.parse
import urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CACHE = os.path.join(ROOT, ".asset_cache")
A = os.path.join(ROOT, "assets", "models")

KK_ADV = "KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0"
KK_SKEL = "KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0"
KK_HEX = "KayKit-Game-Assets/KayKit-Medieval-Hexagon-Pack-1.0"
KK_DUN = "KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0"
Q_MON = "flawlesshappiness/EmotionCreatures"           # mirror of Quaternius Ultimate Monsters (CC0)
Q_NAT = "tilakpatell/tilakverse-assets"                 # mirror of Quaternius Stylized Nature MegaKit (CC0)
OGA = "oosawak/cc0-monsters"                            # mirror of OpenGameArt CC0 creatures


def fetch(repo: str, path: str) -> bytes:
    key = os.path.join(CACHE, repo.replace("/", "__"), path)
    if os.path.exists(key):
        return open(key, "rb").read()
    q = urllib.parse.quote(path)
    if shutil.which("gh"):
        data = subprocess.run(["gh", "api", f"repos/{repo}/contents/{q}", "-H", "Accept: application/vnd.github.raw"],
                              capture_output=True, check=True).stdout
    else:
        req = urllib.request.Request(f"https://api.github.com/repos/{repo}/contents/{q}",
                                     headers={"Accept": "application/vnd.github.raw"})
        data = urllib.request.urlopen(req).read()
    os.makedirs(os.path.dirname(key), exist_ok=True)
    open(key, "wb").write(data)
    return data


# --------------------------------------------------------------------------- glTF helpers
def read_glb(data: bytes):
    off, j, b = 12, None, b""
    while off < len(data):
        ln, typ = struct.unpack("<II", data[off:off + 8])
        chunk = data[off + 8:off + 8 + ln]
        if typ == 0x4E4F534A:
            j = json.loads(chunk)
        else:
            b = chunk
        off += 8 + ln
    return j, b


def write_glb(j: dict, b: bytes) -> bytes:
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    b += b"\0" * ((4 - len(b) % 4) % 4)
    total = 12 + 8 + len(js) + (8 + len(b) if b else 0)
    out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js
    if b:
        out += struct.pack("<II", len(b), 0x004E4942) + b
    return out


def compact(j: dict, buffers: list[bytes], strip_anims: bool) -> tuple[dict, bytes]:
    """Merge all buffers into one and drop unreferenced buffer views (e.g. animation data)."""
    if strip_anims:
        j.pop("animations", None)
    used_acc = set()

    def mark(v):
        if isinstance(v, int):
            used_acc.add(v)
    for m in j.get("meshes", []):
        for p in m["primitives"]:
            for v in p["attributes"].values():
                mark(v)
            mark(p.get("indices"))
            for t in p.get("targets", []):
                for v in t.values():
                    mark(v)
    for s in j.get("skins", []):
        mark(s.get("inverseBindMatrices"))
    for a in j.get("animations", []):
        for smp in a["samplers"]:
            mark(smp["input"]); mark(smp["output"])
    used_bv = set()
    for i in used_acc:
        acc = j["accessors"][i]
        if "bufferView" in acc:
            used_bv.add(acc["bufferView"])
        if "sparse" in acc:
            used_bv.add(acc["sparse"]["indices"]["bufferView"]); used_bv.add(acc["sparse"]["values"]["bufferView"])
    for img in j.get("images", []):
        if "bufferView" in img:
            used_bv.add(img["bufferView"])
    acc_map, new_acc = {}, []
    for i, acc in enumerate(j.get("accessors", [])):
        if i in used_acc:
            acc_map[i] = len(new_acc); new_acc.append(acc)
    bv_map, new_bv, blob = {}, [], bytearray()
    for i, bv in enumerate(j.get("bufferViews", [])):
        if i not in used_bv:
            continue
        src = buffers[bv.get("buffer", 0)]
        o = bv.get("byteOffset", 0)
        chunk = src[o:o + bv["byteLength"]]
        while len(blob) % 4:
            blob.append(0)
        nb = dict(bv); nb["buffer"] = 0; nb["byteOffset"] = len(blob)
        blob += chunk
        bv_map[i] = len(new_bv); new_bv.append(nb)
    for acc in new_acc:
        if "bufferView" in acc:
            acc["bufferView"] = bv_map[acc["bufferView"]]
        if "sparse" in acc:
            acc["sparse"]["indices"]["bufferView"] = bv_map[acc["sparse"]["indices"]["bufferView"]]
            acc["sparse"]["values"]["bufferView"] = bv_map[acc["sparse"]["values"]["bufferView"]]
    for img in j.get("images", []):
        if "bufferView" in img:
            img["bufferView"] = bv_map[img["bufferView"]]

    def remap(v):
        return acc_map[v]
    for m in j.get("meshes", []):
        for p in m["primitives"]:
            p["attributes"] = {k: remap(v) for k, v in p["attributes"].items()}
            if "indices" in p:
                p["indices"] = remap(p["indices"])
            if "targets" in p:
                p["targets"] = [{k: remap(v) for k, v in t.items()} for t in p["targets"]]
    for s in j.get("skins", []):
        if "inverseBindMatrices" in s:
            s["inverseBindMatrices"] = remap(s["inverseBindMatrices"])
    for a in j.get("animations", []):
        for smp in a["samplers"]:
            smp["input"] = remap(smp["input"]); smp["output"] = remap(smp["output"])
    j["accessors"] = new_acc
    j["bufferViews"] = new_bv
    j["buffers"] = [{"byteLength": len(blob)}]
    return j, bytes(blob)


def glb_from_repo(repo, path, out, strip_anims=False, rename_anims=None):
    data = fetch(repo, path)
    if path.endswith(".glb"):
        j, b = read_glb(data)
        bufs = [b]
    else:
        j = json.loads(data)
        bufs = []
        for buf in j.get("buffers", []):
            uri = buf.get("uri", "")
            if uri.startswith("data:"):
                bufs.append(base64.b64decode(uri.split(",", 1)[1]))
            else:
                bufs.append(fetch(repo, os.path.join(os.path.dirname(path), urllib.parse.unquote(uri))))
        for img in j.get("images", []):
            uri = img.get("uri")
            if uri and uri.startswith("data:"):
                raw = base64.b64decode(uri.split(",", 1)[1])
                bufs.append(raw)
                j.setdefault("bufferViews", []).append({"buffer": len(bufs) - 1, "byteOffset": 0, "byteLength": len(raw)})
                img["bufferView"] = len(j["bufferViews"]) - 1
                img["mimeType"] = uri[5:uri.index(";")]
                del img["uri"]
    j, b = compact(j, bufs, strip_anims)
    if rename_anims:
        for a in j.get("animations", []):
            a["name"] = rename_anims(a["name"])
    os.makedirs(os.path.dirname(out), exist_ok=True)
    open(out, "wb").write(write_glb(j, b))
    print(f"  {os.path.relpath(out, ROOT)}  {os.path.getsize(out) // 1024} KB")


def gltf_with_deps(repo, folder, name, outdir, max_tex=512, skip_normals=True):
    """Copy an external-buffer .gltf with its .bin and textures (downscaled)."""
    from PIL import Image
    os.makedirs(outdir, exist_ok=True)
    j = json.loads(fetch(repo, f"{folder}/{name}.gltf"))
    for buf in j.get("buffers", []):
        uri = urllib.parse.unquote(buf["uri"])
        dst = os.path.join(outdir, os.path.basename(uri))
        if not os.path.exists(dst):
            open(dst, "wb").write(fetch(repo, f"{folder}/{uri}"))
        buf["uri"] = os.path.basename(uri)
    normal_tex = {m["normalTexture"]["index"] for m in j.get("materials", []) if "normalTexture" in m}
    color_tex = {m.get("pbrMetallicRoughness", {}).get("baseColorTexture", {}).get("index") for m in j.get("materials", [])}
    drop_tex = set()
    for ti, tex in enumerate(j.get("textures", [])):
        img = j["images"][tex["source"]]
        uri = urllib.parse.unquote(img["uri"])
        if skip_normals and ti in normal_tex and ti not in color_tex:
            drop_tex.add(ti)
            continue
        dst = os.path.join(outdir, os.path.basename(uri))
        if not os.path.exists(dst):
            im = Image.open(io.BytesIO(fetch(repo, f"{folder}/{uri}")))
            if max(im.size) > max_tex:
                im.thumbnail((max_tex, max_tex), Image.LANCZOS)
            im.save(dst, optimize=True)
        img["uri"] = os.path.basename(uri)
    for m in j.get("materials", []):
        nt = m.get("normalTexture")
        if nt is not None and nt["index"] in drop_tex:
            del m["normalTexture"]
    if drop_tex:  # re-index textures/images so no dangling file references remain
        tex_map, new_tex = {}, []
        for ti, tex in enumerate(j["textures"]):
            if ti not in drop_tex:
                tex_map[ti] = len(new_tex); new_tex.append(tex)
        used_img = sorted({t["source"] for t in new_tex})
        img_map = {old: new for new, old in enumerate(used_img)}
        j["images"] = [j["images"][i] for i in used_img]
        for t in new_tex:
            t["source"] = img_map[t["source"]]
        j["textures"] = new_tex
        for m in j.get("materials", []):
            for holder in (m, m.get("pbrMetallicRoughness", {})):
                for k, v in list(holder.items()):
                    if isinstance(v, dict) and "index" in v and k.endswith("Texture"):
                        v["index"] = tex_map[v["index"]]
    open(os.path.join(outdir, f"{name}.gltf"), "w").write(json.dumps(j, indent=1))
    print(f"  {os.path.relpath(os.path.join(outdir, name + '.gltf'), ROOT)}")


def main():
    os.makedirs(CACHE, exist_ok=True)
    print("KayKit Adventurers (heroes, modular armour parts)")
    p = "addons/kaykit_character_pack_adventures/Characters/gltf"
    for n in ["Knight", "Barbarian", "Mage", "Rogue", "Rogue_Hooded"]:
        glb_from_repo(KK_ADV, f"{p}/{n}.glb", f"{A}/characters/{n}.glb", strip_anims=True)
    print("KayKit weapons and props")
    p = "addons/kaykit_character_pack_adventures/Assets/gltf"
    for n in ["sword_1handed", "sword_2handed", "sword_2handed_color", "axe_1handed", "axe_2handed", "dagger",
              "crossbow_1handed", "crossbow_2handed", "staff", "wand", "shield_badge", "shield_badge_color",
              "shield_round", "shield_round_color", "shield_spikes", "shield_spikes_color", "shield_square",
              "spellbook_open", "spellbook_closed", "quiver", "arrow", "smokebomb", "mug_full"]:
        glb_from_repo(KK_ADV, f"{p}/{n}.gltf", f"{A}/weapons/{n}.glb")
    print("KayKit Skeletons (enemies + shared animation library)")
    p = "addons/kaykit_character_pack_skeletons/Characters/gltf"
    glb_from_repo(KK_SKEL, f"{p}/Skeleton_Minion.glb", f"{A}/characters/Skeleton_Minion.glb")
    for n in ["Skeleton_Warrior", "Skeleton_Rogue", "Skeleton_Mage"]:
        glb_from_repo(KK_SKEL, f"{p}/{n}.glb", f"{A}/characters/{n}.glb", strip_anims=True)
    p = "addons/kaykit_character_pack_skeletons/Assets/gltf"
    for n in ["Skeleton_Blade", "Skeleton_Axe", "Skeleton_Staff", "Skeleton_Crossbow", "Skeleton_Shield_Small_A",
              "Skeleton_Shield_Large_A", "Skeleton_Shield_Large_B"]:
        glb_from_repo(KK_SKEL, f"{p}/{n}.gltf", f"{A}/weapons/{n}.glb")
    print("Quaternius Ultimate Monsters")
    p = "Assets/Quaternius/Ultimate Monsters"
    for sub, n in [("Blob", "GreenBlob"), ("Blob", "PinkBlob"), ("Blob", "GreenSpikyBlob"), ("Big", "Orc"),
                   ("Big", "Orc_Skull"), ("Flying", "Dragon_Evolved"), ("Flying", "Dragon")]:
        glb_from_repo(Q_MON, f"{p}/{sub}/glTF/{n}.gltf", f"{A}/monsters/{n}.glb")
    print("OpenGameArt CC0 wolf")
    glb_from_repo(OGA, "files/converted/animated-animales-low-poly/wolf.glb", f"{A}/monsters/Wolf.glb")
    print("Quaternius Stylized Nature MegaKit")
    p = "quaternius/stylized-nature-megakit/glTF"
    for n in ["CommonTree_1", "CommonTree_2", "CommonTree_3", "Pine_1", "Pine_2", "Birch_2", "CherryBlossom_1",
              "TwistedTree_1", "DeadTree_1", "Bush_Common", "Bush_Common_Flowers", "Bush_Large_Flowers",
              "Flower_1_Group", "Flower_2_Group", "Flower_3_Group", "Flower_4_Group", "Grass_Common_Short",
              "Grass_Wispy_Tall", "Fern_1", "Clover_1", "Plant_1_Big", "Mushroom_RedCap", "Mushroom_Common",
              "Rock_Big_1", "Rock_Big_2", "Rock_Medium_1", "Rock_Medium_2", "Pebble_Round_1",
              "RockPath_Round_Wide", "RockPath_Round_Small_1"]:
        gltf_with_deps(Q_NAT, p, n, f"{A}/nature")
    print("KayKit Medieval buildings and village props")
    p = "addons/kaykit_medieval_hexagon_pack/Assets/gltf"
    for n in ["building_blacksmith_red", "building_tavern_red", "building_market_red", "building_home_A_red",
              "building_home_B_red", "building_windmill_red", "building_well_red", "building_church_red",
              "building_tower_A_red", "building_lumbermill_red", "building_watermill_red"]:
        gltf_with_deps(KK_HEX, f"{p}/buildings/red", n, f"{A}/buildings")
    for n in ["barrel", "crate_A_big", "crate_B_small", "sack", "tent", "weaponrack", "flag_red", "wheelbarrow",
              "target", "bucket_water", "resource_lumber"]:
        gltf_with_deps(KK_HEX, f"{p}/decoration/props", n, f"{A}/buildings")
    for n in ["fence_wood_straight", "fence_wood_straight_gate", "building_bridge_A"]:
        gltf_with_deps(KK_HEX, f"{p}/buildings/neutral", n, f"{A}/buildings")
    print("KayKit Dungeon props (chests, torches, arena)")
    p = "addons/kaykit_dungeon_remastered/Assets/gltf"
    for n in ["chest.glb", "chest_gold.glb", "torch_lit.gltf.glb", "torch_mounted.gltf.glb", "coin.gltf.glb",
              "coin_stack_small.gltf.glb", "bottle_A_green.gltf.glb", "bottle_A_brown.gltf.glb",
              "bottle_B_green.gltf.glb", "pillar.gltf.glb", "pillar_decorated.gltf.glb", "rubble_large.gltf.glb",
              "banner_patternA_red.gltf.glb", "barrel_large.gltf.glb", "crates_stacked.gltf.glb", "key.gltf.glb",
              "column.gltf.glb", "floor_tile_large.gltf.glb", "wall.gltf.glb", "stairs.gltf.glb"]:
        out = n.replace(".gltf.glb", ".glb")
        glb_from_repo(KK_DUN, f"{p}/{n}", f"{A}/dungeon/{out}")
    print("done")


if __name__ == "__main__":
    sys.exit(main())
