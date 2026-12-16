# psx_job.py — tiny helper so Blender-side code can read/write the shared asset plan (<asset dir>/job/plan.json).
import json, os

# Portable paths (2026-12-16): plan.json / pack.json / family.json / kit.json store paths RELATIVE TO THE PACK
# (the folder that holds pack.json), "~/..." for files outside the pack, and "$PSX_HOME/..." for the skill folder.
# load() resolves them to absolute paths in memory, save() writes them back relative, so callers always see
# absolute paths and the files work on any machine.
_PSX_HOME_DEFAULT = "~/.claude/skills/psx-pipeline/psx"

def pack_root(path):
    """The pack folder of a json file: the nearest folder upward that holds pack.json (None if there is none)."""
    d = os.path.dirname(os.path.abspath(os.path.expanduser(path)))
    while True:
        if os.path.isfile(os.path.join(d, "pack.json")):
            return d
        up = os.path.dirname(d)
        if up == d:
            return None
        d = up

def _psx_home():
    return os.path.abspath(os.path.expanduser(os.environ.get("PSX_HOME", _PSX_HOME_DEFAULT)))

def _looks_relative_path(s, root):
    if not s or s.startswith(("/", "~", "$", "res://", "http")) or any(c.isspace() for c in s) or ":" in s:
        return False
    head = s.split("/")[0]
    return "/" in s and os.path.isdir(os.path.join(root, head)) or s == "pack.json"

def _resolve(o, root):
    if isinstance(o, dict):
        return {k: _resolve(v, root) for k, v in o.items()}
    if isinstance(o, list):
        return [_resolve(v, root) for v in o]
    if isinstance(o, str):
        if o.startswith("$PSX_HOME"):
            return _psx_home() + o[len("$PSX_HOME"):]
        if o.startswith("~/"):
            return os.path.expanduser(o)
        if root and _looks_relative_path(o, root):
            return os.path.join(root, o)
    return o

def _relativize(o, root, home, psx):
    if isinstance(o, dict):
        return {k: _relativize(v, root, home, psx) for k, v in o.items()}
    if isinstance(o, list):
        return [_relativize(v, root, home, psx) for v in o]
    if isinstance(o, str) and (any(c.isspace() for c in o) or not o.startswith("/")):
        # free text (notes, logs): mark embedded paths readably; these are never resolved back
        if root and root + "/" in o:
            o = o.replace(root + "/", "<pack>/")
        if psx + "/" in o:
            o = o.replace(psx + "/", "$PSX_HOME/")
        return o.replace(home + "/", "~/")
    if isinstance(o, str) and o.startswith("/"):
        if root and (o == root or o.startswith(root + "/")):
            return os.path.relpath(o, root)
        if o == psx or o.startswith(psx + "/"):
            return "$PSX_HOME" + o[len(psx):]
        if o.startswith(home + "/"):
            return "~/" + o[len(home) + 1:]
    return o

def resolve(path_or_str, json_path):
    """Resolve one stored path string (relative to the pack of json_path, ~/..., $PSX_HOME/...) to an absolute path."""
    return _resolve(path_or_str, pack_root(json_path))

def load(path):
    with open(os.path.expanduser(path)) as f:
        data = json.load(f)
    return _resolve(data, pack_root(path))

def save(path, plan):
    path = os.path.expanduser(path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    root = pack_root(path) or os.path.dirname(os.path.abspath(path))
    data = _relativize(plan, root, os.path.expanduser("~"), _psx_home())
    with open(path, "w") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)

def rects(plan):
    """UV rect dict {name: (u0,v0,u1,v1)} from the plan."""
    return {k: tuple(v) for k, v in plan.get("uv", {}).get("rects", {}).items()}

def mark(path, stage, status="done", note=None):
    p = load(path); p.setdefault("status", {})[stage] = status
    if note: p.setdefault("log", []).append(f"{stage}: {note}")
    save(path, p); return p


# --------------------------------------------------------------------------- asset packs (pipeline 1.1)
# A pack is <root>/<pack>/ with pack.json. root = $PSX_ASSETS_ROOT, else ~/game-assets.
# The pack root holds pack.json and one folder per asset (pipeline 1.13):
#   <pack>/<class>/<size class>/<asset>/  <asset>.blend, textures/, export/, renders/, reference/, job/
# job/ holds plan.json, paint.py, uv.py, scripts/ and the 8x previews. A family or a kit core is an asset folder too
# (family.json / kit.json at its top). asset_paths() gives every path.
import datetime

def assets_root():
    return os.path.expanduser(os.environ.get("PSX_ASSETS_ROOT", "~/game-assets"))

def list_packs(root=None):
    """[(pack name, abs path of pack.json, description, mtime)], newest first."""
    root = root or assets_root(); out = []
    if os.path.isdir(root):
        for d in os.listdir(root):
            p = os.path.join(root, d, "pack.json")
            if os.path.isfile(p):
                try: spec = load(p)
                except (OSError, ValueError): continue
                out.append((spec.get("pack", d), p, spec.get("description", ""), os.path.getmtime(p)))
    return sorted(out, key=lambda t: -t[3])

def new_pack(name, description="", colors=16, light_from="top-left", grime="light", lighting="hybrid",
             export=None, notes=None, root=None):
    """Make <root>/<name>/ with pack.json and the sub-folders. Never overwrites a pack.json that exists."""
    root = root or assets_root(); base = os.path.join(root, name); p = os.path.join(base, "pack.json")
    if os.path.exists(p):
        raise FileExistsError(p)
    os.makedirs(base, exist_ok=True)
    spec = {"pack": name, "description": description, "created": datetime.date.today().isoformat(),
            "base_style": "psx",
            "style": {"palette": {}, "palette_lock": False, "colors": colors, "light_from": light_from,
                      "grime": grime, "lighting": lighting, "tri_scale": 1.0, "texel_density": 256, "max_texture": 256,
                      "texture_step": 8, "texel_tolerance": 0.15, "texture_pot_classes": ["xs", "s"],
                      "family_atlas": 256, "size_classes": {}, "notes": list(notes or [])},
            "export": export or {"engine": None, "format": None, "collision": None, "naming": None},
            "assets": [], "families": [], "kits": [],
            "layout": {"version": 1, "pattern": "<class>/<size_class>/<asset>/", "folders": list(LAYOUT_FOLDERS)}}
    save(p, spec); return p

LAYOUT_FOLDERS = ("textures", "export", "renders", "reference", "job")

def asset_dir(pack_path, cls, size_class, name, make=False):
    """<pack>/<class>/<size class>/<asset>/ (absolute). make=True creates it and its sub-folders."""
    base = os.path.dirname(os.path.abspath(os.path.expanduser(pack_path)))
    d = os.path.join(base, cls, size_class, name)
    if make:
        for sub in LAYOUT_FOLDERS:
            os.makedirs(os.path.join(d, sub), exist_ok=True)
        os.makedirs(os.path.join(d, "job", "scripts"), exist_ok=True)
    return d

def asset_paths(pack_path, cls, size_class, name, texture_name=None, make=False):
    """Every standard path of an asset (absolute): dir, blend, job, plan, scripts, textures, export (GLB),
    render, reference, and with texture_name: texture (.png) and source (.aseprite)."""
    d = asset_dir(pack_path, cls, size_class, name, make)
    p = {"dir": d, "blend": os.path.join(d, name + ".blend"), "job": os.path.join(d, "job"),
         "plan": os.path.join(d, "job", "plan.json"), "scripts": os.path.join(d, "job", "scripts"),
         "textures": os.path.join(d, "textures"), "export": os.path.join(d, "export", name + ".glb"),
         "render": os.path.join(d, "renders", name + ".png"), "reference": os.path.join(d, "reference")}
    if texture_name:
        p["texture"] = os.path.join(d, "textures", texture_name + ".png")
        p["source"] = os.path.join(d, "textures", texture_name + ".aseprite")
    return p

def pack(plan):
    """The pack spec of a plan, or {} if the plan has no pack."""
    p = plan.get("pack")
    return load(p) if p and os.path.exists(os.path.expanduser(p)) else {}

def style(plan, key, default=None):
    """Value from the plan "paint" section, else the pack "style" section, else default (plan > pack > default)."""
    v = plan.get("paint", {}).get(key)
    return v if v is not None else pack(plan).get("style", {}).get(key, default)

def register_asset(pack_path, entry):
    """Add or replace (by "name") an asset entry in pack.json."""
    spec = load(pack_path); items = [a for a in spec.get("assets", []) if a.get("name") != entry["name"]]
    items.append(entry); spec["assets"] = items; save(pack_path, spec); return spec

def add_palette(pack_path, colours):
    """Add named colours to the pack palette. Existing names do not change. Does nothing if palette_lock is true."""
    spec = load(pack_path); st = spec.setdefault("style", {})
    if st.get("palette_lock"):
        return spec
    pal = st.setdefault("palette", {})
    for k, v in colours.items():
        pal.setdefault(k, list(v))
    save(pack_path, spec); return spec


# --------------------------------------------------------------------------- size classes and pixel size (pipeline 1.2)
# One pack-wide pixel size: style.texel_density px per metre at loss 1 (256 px/m = 1 px is 3.9 mm).
# Each size class (xs to xl, by the largest real dimension) has a maximum "loss": the pixel-size
# multiplier that the class may use if the texture does not fit max_texture at loss 1. Losses are
# powers of two (1, 2, 4), so a pixel of a larger asset is exactly 2x2 or 4x4 pixels of a smaller
# asset, and the pixel grid stays consistent across the pack.
import math

DEFAULT_SIZE_CLASSES = {
    "xs": {"max_m": 0.15, "max_loss": 1, "tris": [12, 60],    "min_px": 1, "examples": "can, pack, key"},
    "s":  {"max_m": 0.5,  "max_loss": 1, "tris": [30, 150],   "min_px": 1, "examples": "phone, radio, lamp"},
    "m":  {"max_m": 1.5,  "max_loss": 2, "tris": [50, 300],   "min_px": 1, "examples": "nightstand, chair, TV"},
    "l":  {"max_m": 3.0,  "max_loss": 2, "tris": [100, 500],  "min_px": 2, "examples": "bed, wardrobe, door"},
    "xl": {"max_m": None, "max_loss": 4, "tris": [300, 1500], "min_px": 2, "examples": "vehicle, room, building"},
}
DEFAULT_PIXEL_STYLE = {"texel_density": 256, "max_texture": 256, "texture_step": 8, "texture_pot_classes": ["xs", "s"],
                       "texel_tolerance": 0.15, "size_classes": DEFAULT_SIZE_CLASSES}

def pixel_style(pack_spec=None):
    """Pixel-size settings of a pack (style keys), with defaults for missing keys."""
    st = dict(DEFAULT_PIXEL_STYLE)
    st.update({k: v for k, v in ((pack_spec or {}).get("style") or {}).items() if k in DEFAULT_PIXEL_STYLE})
    classes = {k: dict(v) for k, v in DEFAULT_SIZE_CLASSES.items()}
    for k, v in (st.get("size_classes") or {}).items():
        classes.setdefault(k, {}).update(v)
    st["size_classes"] = classes
    return st

def size_class(size_m, pack_spec=None):
    """Size class name ("xs" to "xl") from the largest real dimension in metres."""
    big = max(size_m) if hasattr(size_m, "__iter__") else float(size_m)
    order = sorted(pixel_style(pack_spec)["size_classes"].items(),
                   key=lambda kv: float("inf") if kv[1].get("max_m") is None else kv[1]["max_m"])
    for name, c in order:
        if c.get("max_m") is None or big < c["max_m"]:
            return name
    return order[-1][0]

def min_thickness(size_m, pack_spec=None, density=None):
    """Minimum thickness in metres of sheet-like parts (shells, seats, panels, doors, shades, lids, glass panes):
    a whole number of texture pixels at the asset's density (px/m, plan.texture.density), so the edge strip
    gets square pixels (texel_tolerance) and no sub-pixel UVs. 1 px for xs, s and m, 2 px for l and xl
    (style.size_classes.<class>.min_px). Without a density, the class density at its maximum loss.
    Thicker parts use whole-pixel steps too: n / density.
    Lighting sets no floor: the Godot template has no real-time shadows, and an EEVEE test with the
    shadowed "main" preset showed no light leak down to 2 mm (pipeline 1.10)."""
    st = pixel_style(pack_spec)
    cls = st["size_classes"][size_class(size_m, pack_spec)]
    if density is None:
        density = st["texel_density"] / float(cls.get("max_loss", 1))
    return float(cls.get("min_px", 1)) / float(density)

def open_edges(bm):
    """Number of boundary edges (1 face) and non-manifold edges (3+ faces) of a bmesh. Closed shapes have 0 and 0."""
    b = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    n = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    return b, n

def estimate_extent(islands_m):
    """Rough shelf packing of UV islands [(w_m, h_m), ...] at real size. Returns (w_m, h_m) of the layout."""
    isl = sorted(((float(w), float(h)) for w, h in islands_m), key=lambda t: -t[1])
    if not isl:
        return (0.0, 0.0)
    width = max(max(w for w, _ in isl), math.sqrt(sum(w * h for w, h in isl)) * 1.15)
    x = y = row_h = used_w = 0.0
    for w, h in isl:
        if x > 0 and x + w > width:
            y += row_h; x = row_h = 0.0
        x += w; row_h = max(row_h, h); used_w = max(used_w, x)
    return (used_w, y + row_h)

def texel_plan(size_m, uv_extent_m, pack_spec=None, islands=1):
    """Choose the loss and the texture size for an asset.
    uv_extent_m: (w, h) in metres of the packed UV layout at real size (estimate_extent can make it).
    islands: number of UV islands, for padding (2 px around each island).
    Result: class, loss, density (px/m), tex_w, tex_h, min_detail_m (smallest paintable detail), fits,
    and textures_needed when even the class maximum loss does not fit one texture."""
    st = pixel_style(pack_spec); cls = size_class(size_m, pack_spec)
    c = st["size_classes"][cls]; step = max(1, int(st["texture_step"])); cap = int(st["max_texture"])
    pad = 2 * (int(math.sqrt(max(1, islands))) + 1)       # 2 px between island rows/columns and at the edges
    pot = cls in (st.get("texture_pot_classes") or [])    # xs and s: power-of-two sides, for atlas cells
    def size_at(loss):
        d = st["texel_density"] / loss
        w = math.ceil(uv_extent_m[0] * d) + pad; h = math.ceil(uv_extent_m[1] * d) + pad
        if pot:
            return d, 1 << max(3, (w - 1).bit_length()), 1 << max(3, (h - 1).bit_length())
        return d, int(math.ceil(w / step) * step), int(math.ceil(h / step) * step)
    loss = 1; best = None
    while loss <= int(c["max_loss"]):
        d, w, h = size_at(loss)
        best = (loss, d, w, h)
        if w <= cap and h <= cap:
            return {"class": cls, "loss": loss, "density": d, "tex_w": w, "tex_h": h,
                    "min_detail_m": round(1.0 / d, 4), "fits": True, "textures_needed": 1}
        loss *= 2
    loss, d, w, h = best
    need = math.ceil(w / cap) * math.ceil(h / cap)
    return {"class": cls, "loss": loss, "density": d, "tex_w": min(w, cap), "tex_h": min(h, cap),
            "min_detail_m": round(1.0 / d, 4), "fits": False, "textures_needed": need}

def density_ok(measured_high, measured_low, target, pack_spec=None):
    """Compare measured texel density (px/m, both directions) with the target. Returns (ok, reason)."""
    tol = pixel_style(pack_spec)["texel_tolerance"]
    if measured_high / max(measured_low, 1e-9) > 1 + tol:
        return False, f"pixels not square: {measured_high:.0f} x {measured_low:.0f} px/m (limit {1 + tol:.2f}:1)"
    for m in (measured_high, measured_low):
        if abs(m / target - 1) > tol:
            return False, f"density {m:.0f} px/m is not within {tol:.0%} of the target {target:.0f} px/m"
    return True, "ok"


# --------------------------------------------------------------------------- reference images (pipeline 1.6.1)
def import_references(pack_path, asset, paths, asset_dir=None):
    """Copy reference images into <asset dir>/reference/ (pipeline 1.13 layout; pass asset_dir from asset_paths),
    or into <pack>/reference/<asset>/ for an older pack without asset_dir. Returns the new absolute paths in order.
    The originals stay where they are. A file with the same name and the same content is reused. A file with the
    same name and a different content gets a numbered name (never overwritten)."""
    import shutil, filecmp
    pack_dir = os.path.dirname(os.path.abspath(os.path.expanduser(pack_path)))
    dst_dir = os.path.join(asset_dir, "reference") if asset_dir else os.path.join(pack_dir, "reference", asset)
    os.makedirs(dst_dir, exist_ok=True)
    out = []
    for src in paths:
        src = os.path.abspath(os.path.expanduser(src))
        name, ext = os.path.splitext(os.path.basename(src))
        dst, k = os.path.join(dst_dir, name + ext), 1
        while os.path.exists(dst) and not filecmp.cmp(src, dst, shallow=False):
            dst = os.path.join(dst_dir, "%s_%d%s" % (name, k, ext)); k += 1
        if not os.path.exists(dst):
            shutil.copy2(src, dst)
        out.append(dst)
    return out
