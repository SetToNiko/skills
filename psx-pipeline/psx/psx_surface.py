# psx_surface.py - surface data layers: height -> normal map, material -> ORM / emissive (pipeline 1.14).
#
# Design: psx-pipeline:texture-base, "Surface layers: height and material" (user decision 2026-12-16).
# Each texture source (.aseprite) has two HIDDEN data layers, never part of the colour merge:
#   height    grey, light = raised. Code seeds it from the colour texture (height_seed).
#   material  one flat id_colour per material type of the pack library (pack.json "materials").
# Code writes a data layer only while it is empty or still code-made. The marker is a sidecar json
# <source>.surface.json with the sha1 of the pixels code wrote last. Once the user edits a layer the
# hash differs, and code leaves it alone (same rule as "hand"); the bake then uses the user's pixels.
#
# Bakes, all at the texture's pixel size, nearest, no blur:
#   <tex>_n.png    tangent-space normal map, OpenGL convention (green = +V / up), as glTF expects.
#                  Strength is NOT in the file: the material uses the library bump (Normal Map Strength,
#                  Godot normal_scale). The file is baked at a fixed slope (DEPTH px per full height step).
#   <tex>_orm.png  R = occlusion 1, G = roughness, B = metallic (glTF metallicRoughness + occlusion packing).
#   <tex>_e.png    emissive colour (colour x emission), only when a pixel has emission > 0.
#
# Arrays are bottom-up float HxWx4 (psx_tex convention, y = 0 is the bottom row). Runs in Blender (numpy);
# the read/write parts use psx_ase (Aseprite live or batch).
import hashlib, json, os, shutil, tempfile
import numpy as np

DEPTH = 4.0            # baked slope: a height step of 1.0 across one pixel = DEPTH (normal tilt ~76 deg at strength 1)
LAYERS = ("height", "material")


# ------------------------------------------------------------------------------------------ library
def load_library(pack):
    """The pack material library: pack.json path or loaded pack dict -> {type: entry} (no "notes")."""
    if isinstance(pack, str):
        with open(os.path.expanduser(pack), encoding="utf-8") as f:
            pack = json.load(f)
    return {k: v for k, v in pack.get("materials", {}).items() if isinstance(v, dict)}


def value(lib, mtype, key, state="pristine"):
    """One library value, e.g. value(lib, "render", "bump") -> 0.6."""
    return float(lib[mtype][key][state])


# ------------------------------------------------------------------------------------------ height
def _box_mean(a, r, wrap):
    """Mean over a (2r+1)^2 box. wrap=True for tiling textures (edges wrap), else edge clamp."""
    if r <= 0:
        return a.copy()
    p = a if wrap else np.pad(a, r, mode="edge")
    acc = np.zeros_like(p)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            acc += np.roll(np.roll(p, dy, 0), dx, 1)
    acc /= (2 * r + 1) ** 2
    return acc if wrap else acc[r:-r, r:-r]


def height_seed(colour, tiling=True, strength=1.0, invert=False, radius=2, w_lum=0.35, w_contrast=1.0,
                mask=None, clip_pct=98.0, min_relief=0.02):
    """Start height (HxW, 0..1, 0.5 = flat) from a colour array: luminance + local contrast, so dark gaps,
    grooves and pores read as recessed and light specks as raised.
    - strength: 0..1+ scale of the relief around 0.5 (per-texture hint).
    - invert: dark = raised (rare: e.g. dark raised paint blobs).
    - mask (HxW 0..1): only where mask > 0 (e.g. leave dark paint on a light sign flat: mask it out, the material
      layer or a hand edit carries it). Transparent pixels (alpha < 0.5) stay flat.
    The relief is normalised by the clip_pct percentile of |d| (at least min_relief), so strength means the same on dark
    and light textures and an almost flat area is not blown up to full relief."""
    c = np.asarray(colour, np.float32)
    lum = 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]
    m = np.ones_like(lum) if mask is None else np.asarray(mask, np.float32)
    if c.shape[-1] == 4:
        m = m * (c[..., 3] >= 0.5)
    ref = lum[m > 0].mean() if (m > 0).any() else 0.5
    lum_f = np.where(m > 0, lum, ref)                       # transparent/masked pixels do not pull neighbours
    d = w_lum * (lum_f - ref) + w_contrast * (lum_f - _box_mean(lum_f, radius, tiling))
    if invert:
        d = -d
    s = np.percentile(np.abs(d[m > 0]), clip_pct) if (m > 0).any() else 1.0
    h = 0.5 + 0.5 * strength * np.clip(d / max(s, min_relief), -1, 1)     # floor: a flat area stays flat (no noise blow-up)
    return np.where(m > 0, 0.5 + (h - 0.5) * m, 0.5).astype(np.float32)


def height_rgba(h):
    """Height HxW -> grey opaque HxWx4 (for the 'height' layer)."""
    h = np.clip(np.asarray(h, np.float32), 0, 1)
    return np.dstack([h, h, h, np.ones_like(h)])


def height_from_rgba(a):
    """'height' layer pixels -> HxW (transparent pixels = 0.5 flat)."""
    a = np.asarray(a, np.float32)
    g = a[..., :3].mean(-1)
    return np.where(a[..., 3] > 0.5, g, 0.5).astype(np.float32)


# ------------------------------------------------------------------------------------------ normal
def normal_from_height(h, tiling=True, depth=DEPTH):
    """Height HxW -> tangent-space normal map HxWx4 (0..1 encoded), OpenGL / glTF convention: R = +U (right),
    G = +V (up; the array is bottom-up, so row y+1 is 'up'), B = out. Central differences, no blur; tiling
    textures wrap at the edges (seamless), others clamp. tiling: True/"xy" both axes, "x" or "y" one axis, False none."""
    h = np.asarray(h, np.float32)
    wx = tiling in (True, "x", "xy"); wy = tiling in (True, "y", "xy")      # tiling="x": strips that repeat along u only
    p = np.pad(h, ((0 if wy else 1, 0 if wy else 1), (0 if wx else 1, 0 if wx else 1)), mode="edge")
    if wx:
        dx = (np.roll(p, -1, 1) - np.roll(p, 1, 1)) * 0.5
    else:
        dx = np.pad((p[:, 2:] - p[:, :-2]) * 0.5, ((0, 0), (1, 1)))
    if wy:
        dy = (np.roll(p, -1, 0) - np.roll(p, 1, 0)) * 0.5
    else:
        dy = np.pad((p[2:, :] - p[:-2, :]) * 0.5, ((1, 1), (0, 0)))
    sl = (slice(0 if wy else 1, None if wy else -1), slice(0 if wx else 1, None if wx else -1))
    dx, dy = dx[sl], dy[sl]
    n = np.dstack([-depth * dx, -depth * dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.dstack([n * 0.5 + 0.5, np.ones_like(h)]).astype(np.float32)


# ------------------------------------------------------------------------------------------ material
def material_fill(w, h, lib, mtype, mask=None, base=None):
    """'material' layer pixels: id_colour of mtype where mask > 0.5 (all if None), on top of base (or transparent)."""
    out = np.zeros((h, w, 4), np.float32) if base is None else np.array(base, np.float32)
    m = np.ones((h, w), bool) if mask is None else np.asarray(mask) > 0.5
    out[m, :3] = lib[mtype]["id_colour"]; out[m, 3] = 1.0
    return out


def decode_material(mat, lib, default):
    """'material' layer pixels -> (index map HxW, type names). Nearest id_colour per pixel (robust to 8-bit
    rounding and slightly-off hand paint); transparent pixels get `default`."""
    names = list(lib)
    ids = np.array([lib[n]["id_colour"] for n in names], np.float32)
    a = np.asarray(mat, np.float32)
    d = ((a[..., None, :3] - ids[None, None]) ** 2).sum(-1)
    idx = d.argmin(-1)
    idx[a[..., 3] < 0.5] = names.index(default)
    return idx, names


def bake_orm(mat, lib, default, state="pristine"):
    """'material' pixels -> (ORM HxWx4: R 1, G roughness, B metallic; emission HxW; types used)."""
    idx, names = decode_material(mat, lib, default)
    rough = np.array([value(lib, n, "roughness", state) for n in names], np.float32)[idx]
    metal = np.array([value(lib, n, "metallic", state) for n in names], np.float32)[idx]
    emis = np.array([value(lib, n, "emission", state) for n in names], np.float32)[idx]
    used = sorted({names[i] for i in np.unique(idx)})
    orm = np.dstack([np.ones_like(rough), rough, metal, np.ones_like(rough)])
    return orm, emis, used


def bake_emissive(colour, emission):
    """Emissive map = colour x emission (HxWx4), or None if no pixel emits."""
    if not (np.asarray(emission) > 0).any():
        return None
    c = np.asarray(colour, np.float32)
    return np.dstack([c[..., :3] * emission[..., None], np.ones(emission.shape, np.float32)])


def legend(lib, types=None):
    """[(type, id_colour)] for previews."""
    return [(n, tuple(lib[n]["id_colour"])) for n in (types or lib)]


# ------------------------------------------------------------------------------------------ .aseprite sync
_READ = r"""
local s = getSprite(PATH, 0, 0, false)
local out = {}
for i, n in ipairs(NAMES) do
  local l = findLayer(s, n)
  if l then
    local img = Image(s.width, s.height, s.colorMode)
    local c = l:cel(1)
    if c then img:drawImage(c.image, c.position) end
    if img:isEmpty() then out[#out + 1] = n .. "=empty" else img:saveAs(OUTS[i]); out[#out + 1] = n .. "=ok" end
  else out[#out + 1] = n .. "=none" end
end
return table.concat(out, ",")
"""


def _hash(a):
    return hashlib.sha1((np.clip(np.asarray(a, np.float32), 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()).hexdigest()


def read_layers(path, names=LAYERS):
    """Pixels of named layers of a .aseprite file -> {name: HxWx4 array, or None if missing or empty}."""
    import psx_ase, psx_tex
    path = os.path.abspath(os.path.expanduser(path))
    tmp = tempfile.mkdtemp(prefix="psx_surf_")
    try:
        outs = [os.path.join(tmp, "%d.png" % i) for i in range(len(names))]
        code = (psx_ase._PRELUDE + "local PATH = %s\nlocal NAMES = %s\nlocal OUTS = %s\n"
                % (psx_ase.lua_str(path), psx_ase.lua_value(list(names)), psx_ase.lua_value(outs)) + _READ)
        text, _ = psx_ase.run(code, path)
        st = dict(x.split("=") for x in text.split(",") if x)
        return {n: (psx_tex._load_png(o) if st.get(n) == "ok" else None) for n, o in zip(names, outs)}
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def marker_path(source):
    return os.path.splitext(os.path.abspath(source))[0] + ".surface.json"


def sync_data_layers(source, layers, force=False):
    """Write the code version of the hidden data layers into the .aseprite source, but only where allowed.
    layers: {"height": HxWx4, "material": HxWx4}. A layer is written if it is missing/empty, or its pixels
    still match the hash code stored last time (sidecar <source>.surface.json). A layer the user edited is
    kept. force=True overwrites (only when the user asks to reseed).
    Returns {name: (pixels to bake from, "code" | "user")}."""
    import psx_ase, psx_tex
    mk = marker_path(source)
    marks = json.load(open(mk)) if os.path.isfile(mk) else {}
    cur = read_layers(source, list(layers))
    st = psx_tex.Stack(*np.asarray(next(iter(layers.values()))).shape[1::-1])
    result, write = {}, []
    for n, arr in layers.items():
        c = cur.get(n)
        if force or c is None or marks.get(n) == _hash(c):
            L = st.layer(n, visible=False); L.a[...] = arr; write.append(n)
        else:
            result[n] = (c, "user")
    if write:
        st.layers = {k: v for k, v in st.layers.items() if k in write}
        psx_ase.sync(st, source)
        back = read_layers(source, write)
        for n in write:
            marks[n] = _hash(back[n]) if back[n] is not None else None
            result[n] = (back[n] if back[n] is not None else layers[n], "code")
        with open(mk, "w") as f:
            json.dump(marks, f, indent=1)
    return result


# ------------------------------------------------------------------------------------------ one-call bake
def bump_scale(h, mat, lib, default, state="pristine"):
    """Mixed atlases: one Normal Map strength per material, so the per-type bump ratio goes into the file.
    Relief around 0.5 is scaled by bump(type) / max bump of the types present. Returns (height, max bump).
    A texture with one type is unchanged (factor 1)."""
    idx, names = decode_material(mat, lib, default)
    b = np.array([value(lib, n, "bump", state) for n in names], np.float32)
    bmax = float(b[np.unique(idx)].max())
    return (0.5 + (h - 0.5) * (b[idx] / max(bmax, 1e-6))).astype(np.float32), bmax


def bake_texture(colour_png, source, height, material, lib, default, tiling=True, state="pristine", force=False,
                 orm_override=None):
    """Full step for one texture: sync the data layers (code-made or user-kept), then bake <tex>_n.png,
    <tex>_orm.png and (if emissive) <tex>_e.png next to colour_png. height: HxW 0..1; material: HxWx4.
    orm_override: optional [(mask HxW bool, {"roughness": r, "metallic": m})] applied after the library
    (e.g. an oil film on asphalt). The normal map carries the per-type bump ratio (bump_scale); the material
    strength is result["bump"] (max library bump of the types present).
    Returns a dict with the paths, the layer owners, the types used, bump, specular and the arrays."""
    import psx_tex
    colour = psx_tex._load_png(colour_png)
    res = sync_data_layers(source, {"height": height_rgba(height), "material": material}, force=force)
    h = height_from_rgba(res["height"][0])
    mat = res["material"][0]
    base = os.path.splitext(colour_png)[0]
    hb, bmax = bump_scale(h, mat, lib, default, state)
    nrm = normal_from_height(hb, tiling)
    orm, emis, used = bake_orm(mat, lib, default, state)
    for m_, vals in (orm_override or []):
        if "roughness" in vals: orm[m_, 1] = vals["roughness"]
        if "metallic" in vals: orm[m_, 2] = vals["metallic"]
    idx, names = decode_material(mat, lib, default)
    if colour.shape[-1] == 4 and (colour[..., 3] >= 0.5).any():
        idx = idx[colour[..., 3] >= 0.5]
    dom = names[int(np.bincount(idx.ravel(), minlength=len(names)).argmax())]
    psx_tex._save_png(nrm, base + "_n.png")
    psx_tex._save_png(orm, base + "_orm.png")
    e = bake_emissive(colour, emis)
    if e is not None:
        psx_tex._save_png(e, base + "_e.png")
    elif os.path.exists(base + "_e.png"):
        os.remove(base + "_e.png")
    return {"normal": base + "_n.png", "orm": base + "_orm.png", "emissive": base + "_e.png" if e is not None else None,
            "owners": {k: v[1] for k, v in res.items()}, "types": used, "colour": colour, "height": h,
            "normal_arr": nrm, "material_arr": mat, "orm_arr": orm, "bump": bmax, "dominant": dom,
            "specular": value(lib, dom, "specular", state), "name": os.path.basename(base)}


# ------------------------------------------------------------------------------------------ atlas helpers
def rect_px(r, W, H, bleed=0):
    """UV rect (u0, v0, u1, v1) 0..1 -> pixel rect (x0, y0, x1, y1), grown by bleed, clamped."""
    x0, y0 = int(np.floor(r[0] * W + 1e-6)) - bleed, int(np.floor(r[1] * H + 1e-6)) - bleed
    x1, y1 = int(np.ceil(r[2] * W - 1e-6)) + bleed, int(np.ceil(r[3] * H - 1e-6)) + bleed
    return max(x0, 0), max(y0, 0), min(x1, W), min(y1, H)


def rect_mask(W, H, rects, bleed=1, px=False):
    """Bool HxW mask of UV rects (or pixel rects with px=True), grown by bleed px."""
    m = np.zeros((H, W), bool)
    for r in rects:
        x0, y0, x1, y1 = ([max(int(r[0]) - bleed, 0), max(int(r[1]) - bleed, 0), min(int(r[2]) + bleed, W),
                           min(int(r[3]) + bleed, H)] if px else rect_px(r, W, H, bleed))
        m[y0:y1, x0:x1] = True
    return m


def material_from_masks(W, H, lib, default, layers, alpha=None):
    """'material' pixels: `default` everywhere, then each (type, mask) of `layers` painted in order (later wins).
    alpha (HxW bool): pixels outside stay transparent (decal sheets)."""
    out = material_fill(W, H, lib, default)
    for mtype, m in layers:
        out = material_fill(W, H, lib, mtype, mask=m, base=out)
    if alpha is not None:
        out[~alpha] = 0
    return out


def lum(colour):
    c = np.asarray(colour, np.float32)
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def tiled_noise(w, h, cell, seed):
    """Smooth value noise 0..1 that wraps on both axes (cell divides w and h); for soft 4-8 px bumps."""
    rng = np.random.default_rng(seed)
    gw, gh = max(w // cell, 1), max(h // cell, 1)
    g = rng.random((gh, gw)).astype(np.float32)
    x = np.arange(w) / cell; y = np.arange(h) / cell
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = x - x0; fy = y - y0; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    x0 %= gw; y0 %= gh; x1 = (x0 + 1) % gw; y1 = (y0 + 1) % gh
    a = g[np.ix_(y0, x0)]; b = g[np.ix_(y0, x1)]; c = g[np.ix_(y1, x0)]; d = g[np.ix_(y1, x1)]
    top = a + (b - a) * fx[None]; bot = c + (d - c) * fx[None]
    return top + (bot - top) * fy[:, None]


# ------------------------------------------------------------------------------------------ previews
def _png_u8(top_down_rgb, path):
    """Plain RGB 8-bit PNG writer (stdlib), for big preview sheets."""
    import zlib, struct
    h, w = top_down_rgb.shape[:2]
    raw = b"".join(b"\x00" + top_down_rgb[y].tobytes() for y in range(h))
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    return path


def contact_sheet(results, lib, path, max_panel=1024, gap=16, pad=32, max_w=4400, bg=(30, 30, 33)):
    """Surface review sheet: per texture colour | height | normal | material (| emissive), at 8x
    (4x when 8x would pass max_panel), plus a legend of all library type colours (* = used)."""
    import psx_tex
    def label(s, col=(0.9, 0.9, 0.85), sc=4):
        L = psx_tex.Tex.layer_new(6 * len(s) + 4, 7); L.text(1, 6, s, col)
        return np.repeat(np.repeat(np.flipud(L.a), sc, 0), sc, 1)
    groups = []
    for r in results:
        H, W = r["height"].shape; S = 8 if W * 8 <= max_panel and H * 8 <= max_panel * 1.5 else 4
        c = r["colour"]; a = c[..., 3:4]
        chk = ((np.indices((H, W)).sum(0) // 4) % 2)[..., None] * 0.08 + 0.18      # checker under transparency
        col = np.concatenate([c[..., :3] * a + chk * (1 - a), np.ones_like(a)], -1)
        m = r["material_arr"]; t = m[..., 3:4]
        mat = np.concatenate([m[..., :3] * t + 0.12 * (1 - t), np.ones_like(t)], -1)
        ps = [col, height_rgba(r["height"]), r["normal_arr"], mat]
        if r.get("emissive"):
            ps.append(psx_tex._load_png(r["emissive"]))
        ps = [np.repeat(np.repeat(np.flipud(p[..., :3]), S, 0), S, 1) for p in ps]
        cap = "%s  %dX%d  %dX  BUMP %.2f  %s" % (r["name"].upper(), W, H, S, r["bump"], " ".join(x.upper() for x in r["types"]))
        w = sum(p.shape[1] for p in ps) + gap * (len(ps) - 1)
        groups.append((ps, label(cap), w, ps[0].shape[0] + 44))
    rows, cur = [], []
    for g in groups:
        if cur and sum(x[2] for x in cur) + pad * len(cur) + g[2] > max_w:
            rows.append(cur); cur = []
        cur.append(g)
    rows.append(cur)
    head = label("COLOUR | HEIGHT (LIGHT = RAISED) | NORMAL (OPENGL Y+) | MATERIAL | EMISSIVE", (1, 0.85, 0.5))
    names = list(lib); used = {t for r in results for t in r["types"]}
    leg_h = 40 * ((len(names) + 3) // 4) + 40
    Wt = pad * 2 + max(max(sum(g[2] for g in row) + pad * (len(row) - 1) for row in rows), head.shape[1], 2800)
    Ht = pad * 2 + head.shape[0] + gap + sum(max(g[3] for g in row) + pad for row in rows) + leg_h
    out = np.empty((Ht, Wt, 3), np.uint8); out[...] = bg
    def put(a, x, y):
        h_, w_ = a.shape[:2]; rgb = (np.clip(a[..., :3], 0, 1) * 255 + 0.5).astype(np.uint8)
        if a.shape[-1] == 4:
            mm = a[..., 3] > 0.5; out[y:y + h_, x:x + w_][mm] = rgb[mm]
        else:
            out[y:y + h_, x:x + w_] = rgb
    put(head, pad, pad); y = pad + head.shape[0] + gap
    for row in rows:
        x = pad
        for ps, cap, w, hh in row:
            put(cap, x, y); px_ = x
            for p in ps:
                put(p, px_, y + 36); px_ += p.shape[1] + gap
            x += w + pad
        y += max(g[3] for g in row) + pad
    for i, n in enumerate(names):
        lx = pad + (i % 4) * 700; ly = y + (i // 4) * 40
        put(np.ones((28, 28, 3), np.float32) * np.asarray(lib[n]["id_colour"], np.float32), lx, ly)
        put(label(n.upper() + ("  *" if n in used else ""), (1, 1, 1) if n in used else (0.55, 0.55, 0.55)), lx + 40, ly)
    return _png_u8(out, path)


# ------------------------------------------------------------------------------------------ Blender wiring
def wire_material(mat, colour_image, maps, bump, specular, types, emission_strength=None):
    """Wire baked maps into a Blender material (re-runnable; old psx_surface nodes are removed first).
    colour_image: name prefix of the colour image node's image (that node stays as it is).
    maps: {"normal": path, "orm": path, "emissive": path or None}.
    Normal: Image (Non-Color, Closest, same extension as colour) -> Normal Map TANGENT (Strength = bump) -> Normal.
    ORM: Image (Non-Color) -> Separate Color RGB: G -> Roughness, B -> Metallic. Specular IOR Level = specular.
    Emissive: Image (sRGB) -> Emission Color, Emission Strength = emission_strength (keeps the current one if None).
    Sets custom props psx_material_types (list), psx_material_type (single type), psx_bump."""
    import bpy
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for n in [n for n in nt.nodes if n.get("psx_surface")]:
        nt.nodes.remove(n)
    col = next(n for n in nt.nodes if n.type == "TEX_IMAGE" and n.image and n.image.name.startswith(colour_image))
    uv = col.inputs["Vector"].links[0].from_socket if col.inputs["Vector"].is_linked else None
    def tex(path, role, y, cs="Non-Color"):
        img = bpy.data.images.load(path, check_existing=True); img.reload()
        img.colorspace_settings.name = cs; img.alpha_mode = "NONE"
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = img; n.interpolation = "Closest"; n.extension = col.extension
        n["psx_surface"] = role; n.label = role; n.location = (col.location.x, col.location.y + y)
        if uv: nt.links.new(uv, n.inputs["Vector"])
        return n
    ni = tex(maps["normal"], "normal", -320)
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm["psx_surface"] = "normal_map"; nm.space = "TANGENT"
    nm.inputs["Strength"].default_value = bump; nm.location = (ni.location.x + 300, ni.location.y)
    nt.links.new(ni.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    oi = tex(maps["orm"], "orm", -620)
    sp = nt.nodes.new("ShaderNodeSeparateColor"); sp["psx_surface"] = "orm_split"; sp.mode = "RGB"
    sp.location = (oi.location.x + 300, oi.location.y)
    nt.links.new(oi.outputs["Color"], sp.inputs["Color"])
    nt.links.new(sp.outputs[1], bsdf.inputs["Roughness"]); nt.links.new(sp.outputs[2], bsdf.inputs["Metallic"])
    bsdf.inputs["Specular IOR Level"].default_value = specular
    if maps.get("emissive"):
        ei = tex(maps["emissive"], "emissive", -920, "sRGB")
        for l in list(bsdf.inputs["Emission Color"].links): nt.links.remove(l)
        nt.links.new(ei.outputs["Color"], bsdf.inputs["Emission Color"])
        if emission_strength is not None: bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat["psx_material_types"] = list(types); mat["psx_bump"] = float(bump)
    if len(types) == 1: mat["psx_material_type"] = types[0]
    elif "psx_material_type" in mat: del mat["psx_material_type"]
    return {"material": mat.name, "bump": round(bump, 3), "specular": round(specular, 3), "types": list(types),
            "ext": col.extension, "blend": getattr(mat, "surface_render_method", None),
            "emissive": bool(maps.get("emissive"))}


def wire_core_kit(lib=None, pack=None):
    """Wire the shared core-kit materials (Kit_Render, Kit_Interior, Kit_Concrete, ...) present in the open
    file with the building_kit bakes. Library from pack (path) if lib is None. Returns the wired names."""
    import bpy
    lib = lib or load_library(pack or os.path.expanduser("~/game-assets/test-room/pack.json"))
    T = os.path.expanduser("~/game-assets/test-room/modular/xl/building_kit/textures/")
    core = {"Kit_Render": ("building_render_128", "render"), "Kit_Interior": ("building_interior_64", "render"),
            "Kit_Vinyl": ("building_vinyl_64", "vinyl"), "Kit_Ceiling": ("building_ceiling_64", "plastic"),
            "Kit_Concrete": ("building_concrete_64", "concrete"), "Kit_Metal": ("building_metal_64x16", "painted_metal"),
            "Kit_Skirting": ("building_skirting_64x8", "plastic"), "Kit_Decals": ("building_decals_128", "render")}
    out = []
    for mat in [m for m in bpy.data.materials if m.library is None and m.node_tree]:
        m = mat.name.split(".")[0]
        if m not in core: continue
        tex, t = core[m]
        if os.path.exists(T + tex + "_n.png"):
            out.append(wire_material(mat, tex, {"normal": T + tex + "_n.png", "orm": T + tex + "_orm.png"},
                                     value(lib, t, "bump"), value(lib, t, "specular"), [t]))
    return out


# ------------------------------------------------------------------------------------------ raking test render
def raking_render(objects, out, light, cam, target, energy=200, lens=35, res=720, ambient=0.04):
    """Bump check render in a temporary scene: linked duplicates of `objects` [(name, world offset (x, y, z))]
    placed at the source's world matrix moved by the offset (parents and rotations kept),
    one low warm point light at `light`, camera at `cam` aimed at `target`, pixelated EEVEE (psx_render),
    Standard view transform. Everything is removed afterwards; the open scene stays as it was."""
    import bpy, psx_render
    from mathutils import Vector, Matrix
    main = bpy.context.window.scene
    sc = bpy.data.scenes.new("SurfaceTest"); bpy.context.window.scene = sc
    made = []
    try:
        for it in objects:
            src = bpy.data.objects[it[0]]
            o = bpy.data.objects.new(it[0] + "_st", src.data); sc.collection.objects.link(o)
            o.matrix_world = Matrix.Translation(Vector(it[1] if len(it) > 1 else (0, 0, 0))) @ src.matrix_world
            made.append(o)
        psx_render.world_ambient(ambient)
        L = psx_render.point_light("ST_Rake", light, energy=energy, color=(1.0, 0.72, 0.45), shadow=True, radius=0.02)
        made.append(L)
        psx_render.pixel_render(sc, down=0.5, res=res)
        c = bpy.data.objects.new("ST_Cam", bpy.data.cameras.new("ST_Cam")); sc.collection.objects.link(c); made.append(c)
        c.location = cam; c.rotation_euler = (Vector(target) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
        c.data.lens = lens; sc.camera = c
        sc.view_settings.view_transform = "Standard"
        psx_render.render_to(out)
    finally:
        bpy.context.window.scene = main
        w = sc.world; ng = getattr(sc, "compositing_node_group", None)
        for o in made:
            d = o.data; bpy.data.objects.remove(o, do_unlink=True)
            if isinstance(d, bpy.types.Light): bpy.data.lights.remove(d)
            elif isinstance(d, bpy.types.Camera): bpy.data.cameras.remove(d)
        bpy.data.scenes.remove(sc)
        if w and w.users == 0: bpy.data.worlds.remove(w)
        if ng and ng.users == 0: bpy.data.node_groups.remove(ng)
    return out


# ------------------------------------------------------------------------------------------ per-asset driver
def texture_specs(plan):
    """{name: spec} of every texture of a plan (texture.set, or the single main texture)."""
    t = plan["texture"]; d = os.path.dirname(t["path"])
    out = {s["name"]: dict(s) for s in t.get("set") or [{"name": t["name"], "w": t["w"], "h": t["h"], "path": t["path"],
                                                          "source": t["source"], "repeat": t.get("tiling", False)}]}
    for n, s in out.items():                      # set entries without paths live next to the main texture
        s.setdefault("path", os.path.join(d, n + ".png")); s.setdefault("source", os.path.join(d, n + ".aseprite"))
    return out


def run_asset(plan, recipes, lib, sheet_path=None, state="pristine"):
    """Bake every texture of an asset. recipes: {texture name: {
         "default": type, "tiling": bool (default spec repeat),
         "material": fn(colour, W, H) -> HxWx4 material pixels (e.g. material_from_masks),
         "height":   fn(colour, W, H) -> HxW 0..1,
         "override": optional fn(colour, W, H) -> [(mask, {"roughness": r, "metallic": m})]}}.
    Colour PNGs are only read. Writes the contact sheet if sheet_path. Returns {name: bake result}."""
    specs = texture_specs(plan); out = {}
    import psx_tex
    for name, rc in recipes.items():
        sp = specs[name]; colour = psx_tex._load_png(sp["path"]); H, W = colour.shape[:2]
        tiling = rc.get("tiling", bool(sp.get("repeat")))
        r = bake_texture(sp["path"], sp["source"], rc["height"](colour, W, H), rc["material"](colour, W, H), lib,
                         rc["default"], tiling=tiling, state=state,
                         orm_override=rc["override"](colour, W, H) if rc.get("override") else None)
        out[name] = r
        print("surface", name, r["owners"], r["types"], "bump %.2f" % r["bump"], "emissive" if r["emissive"] else "")
    if sheet_path:
        contact_sheet(list(out.values()), lib, sheet_path)
    return out
