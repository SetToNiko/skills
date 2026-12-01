# psx_tex.py — numpy "Photoshop" for PSX-style textures. Runs inside Blender (or plain Python for tests).
# Layout: a[y, x, rgba] float32 0..1, y=0 is the BOTTOM row → pixel coords match UV space (u→x, v→y)
# and Blender's image.pixels order. Every op takes a region r=(x0, y0, x1, y1) (end-exclusive) or None.
import os
import numpy as np

# --------------------------------------------------------------------------- helpers
def _gauss_kernel(radius):
    s = max(radius / 2.0, 0.5)
    k = np.arange(-int(3 * s), int(3 * s) + 1)
    g = np.exp(-(k ** 2) / (2 * s * s))
    return (g / g.sum()).astype(np.float32)

def blur_array(arr, radius):
    """Separable gaussian blur of an HxWxC array."""
    g = _gauss_kernel(radius); p = len(g) // 2
    a = np.pad(arr, ((p, p), (0, 0), (0, 0)), mode="edge")
    a = sum(g[i] * a[i:i + arr.shape[0]] for i in range(len(g)))
    a = np.pad(a, ((0, 0), (p, p), (0, 0)), mode="edge")
    return sum(g[i] * a[:, i:i + arr.shape[1]] for i in range(len(g))).astype(np.float32)

def polygon_mask(w, h, pts):
    """Even-odd polygon mask (polygonal lasso). pts in pixel coords, y from bottom."""
    yy, xx = np.mgrid[0:h, 0:w]; xx = xx + 0.5; yy = yy + 0.5
    m = np.zeros((h, w), bool); n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]; x1, y1 = pts[(i + 1) % n]
        m ^= ((y0 > yy) != (y1 > yy)) & (xx < (x1 - x0) * (yy - y0) / ((y1 - y0) or 1e-9) + x0)
    return m.astype(np.float32)

def regular_polygon(cx, cy, r, n, rot=0.0):
    """Vertices of an n-gon (octagonal lamp base / table top ring)."""
    a = rot + np.pi / n
    return [(cx + r * np.cos(a + 2 * np.pi * i / n), cy + r * np.sin(a + 2 * np.pi * i / n)) for i in range(n)]

def resize(src, w, h):
    """Area-average downscale (or nearest upscale) of an HxWxC array to (h, w)."""
    sh, sw = src.shape[:2]
    if sh >= h and sw >= w:
        ys = np.linspace(0, sh, h + 1).astype(int)[:-1]
        xs = np.linspace(0, sw, w + 1).astype(int)[:-1]
        rows = np.add.reduceat(src, ys, axis=0) / np.diff(np.append(ys, sh))[:, None, None]
        out = np.add.reduceat(rows, xs, axis=1) / np.diff(np.append(xs, sw))[None, :, None]
        return out.astype(np.float32)
    yi = np.minimum((np.arange(h) * sh / h).astype(int), sh - 1)
    xi = np.minimum((np.arange(w) * sw / w).astype(int), sw - 1)
    return src[yi][:, xi].astype(np.float32)

BLEND_MODES = ("mix", "multiply", "screen", "overlay", "soft_light", "hard_light", "darken", "lighten",
               "linear_dodge", "divide", "color_burn", "hard_mix")

def blend(base, top, mode):
    if mode == "mix": return top
    if mode == "multiply": return base * top
    if mode == "screen": return 1 - (1 - base) * (1 - top)
    if mode == "overlay": return np.where(base < 0.5, 2 * base * top, 1 - 2 * (1 - base) * (1 - top))
    if mode == "hard_light": return np.where(top < 0.5, 2 * base * top, 1 - 2 * (1 - base) * (1 - top))
    if mode == "soft_light": return (1 - 2 * top) * base * base + 2 * top * base
    if mode == "darken": return np.minimum(base, top)
    if mode == "lighten": return np.maximum(base, top)
    if mode == "linear_dodge": return np.clip(base + top, 0, 1)
    if mode == "divide": return np.clip(base / np.maximum(top, 1e-3), 0, 1)
    if mode == "color_burn": return np.clip(1 - (1 - base) / np.maximum(top, 1e-3), 0, 1)
    if mode == "hard_mix": return (base + top >= 1).astype(np.float32)
    raise ValueError(f"unknown blend mode {mode!r}; use one of {BLEND_MODES}")

# 4x5 pixel font (rows top→bottom) for keypads, labels, logos, numbers
FONT = {
    "0": "1111 1001 1001 1001 1111", "1": "0110 1110 0110 0110 1111", "2": "1111 0001 1111 1000 1111",
    "3": "1111 0001 0111 0001 1111", "4": "1001 1001 1111 0001 0001", "5": "1111 1000 1111 0001 1111",
    "6": "1111 1000 1111 1001 1111", "7": "1111 0001 0010 0100 0100", "8": "1111 1001 1111 1001 1111",
    "9": "1111 1001 1111 0001 1111", "*": "1001 0110 1111 0110 1001", "#": "0101 1111 0101 1111 1010",
    "-": "0000 0000 1111 0000 0000", " ": "0000 0000 0000 0000 0000", ".": "0000 0000 0000 0000 0100",
    "A": "0110 1001 1111 1001 1001", "B": "1110 1001 1110 1001 1110", "C": "0111 1000 1000 1000 0111",
    "D": "1110 1001 1001 1001 1110", "E": "1111 1000 1110 1000 1111", "F": "1111 1000 1110 1000 1000",
    "G": "0111 1000 1011 1001 0111", "H": "1001 1001 1111 1001 1001", "I": "0111 0010 0010 0010 0111",
    "J": "0001 0001 0001 1001 0110", "K": "1001 1010 1100 1010 1001", "L": "1000 1000 1000 1000 1111",
    "M": "1001 1111 1111 1001 1001", "N": "1001 1101 1011 1001 1001", "O": "0110 1001 1001 1001 0110",
    "P": "1110 1001 1110 1000 1000", "Q": "0110 1001 1001 1011 0111", "R": "1110 1001 1110 1010 1001",
    "S": "0111 1000 0110 0001 1110", "T": "1111 0110 0110 0110 0110", "U": "1001 1001 1001 1001 0110",
    "V": "1001 1001 1001 0110 0110", "W": "1001 1001 1111 1111 1001", "X": "1001 0110 0110 0110 1001",
    "Y": "1001 1001 0110 0110 0110", "Z": "1111 0010 0100 1000 1111",
}

# --------------------------------------------------------------------------- canvas
class Tex:
    """A canvas or a layer. Tex(w, h, bg) is opaque; Tex.layer_new(w, h) is transparent (alpha 0)."""

    def __init__(self, w=128, h=128, bg=(0.5, 0.5, 0.5), transparent=False):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.float32)
        self.a[..., :3] = bg
        self.a[..., 3] = 0.0 if transparent else 1.0
        self.transparent = transparent

    @classmethod
    def layer_new(cls, w, h):
        return cls(w, h, (0, 0, 0), transparent=True)

    # ---------- regions
    def uv_rect(self, u0, v0, u1, v1, bleed=1):
        """UV rect → pixel rect, expanded by `bleed` px. Always bleed ≥1 when painting islands (no white seams)."""
        x0 = int(np.floor(min(u0, u1) * self.w)) - bleed; y0 = int(np.floor(min(v0, v1) * self.h)) - bleed
        x1 = int(np.ceil(max(u0, u1) * self.w)) + bleed; y1 = int(np.ceil(max(v0, v1) * self.h)) + bleed
        return (max(0, x0), max(0, y0), min(self.w, x1), min(self.h, y1))

    def _sl(self, r):
        if r is None: return np.s_[:, :]
        x0, y0, x1, y1 = r
        return np.s_[max(0, y0):min(self.h, y1), max(0, x0):min(self.w, x1)]

    # ---------- core compositing (every other op goes through here)
    def paint(self, r, rgb, mode="mix", opacity=1.0, mask=None):
        """Composite rgb (colour or HxWx3 array) over region r with a blend mode, opacity and optional HxW mask.
        On a transparent layer, empty pixels take the colour itself and alpha accumulates."""
        s = self._sl(r)
        base = self.a[s][..., :3]
        top = np.broadcast_to(np.asarray(rgb, np.float32), base.shape)
        res = blend(base, top, mode)
        alpha = opacity if mask is None else opacity * np.asarray(mask, np.float32)[s if mask.shape == (self.h, self.w) else np.s_[:, :]][..., None]
        alpha = np.broadcast_to(np.asarray(alpha, np.float32), base.shape[:2] + (1,))
        old_a = self.a[s][..., 3:4]
        if self.transparent:
            res = np.where(old_a > 0, res, top)
        # Straight-alpha "over": the colour of an empty pixel (alpha 0) does not count. On an opaque canvas
        # (old_a 1) this is base * (1 - alpha) + res * alpha. On a transparent layer, a partial opacity
        # lowers the alpha but keeps the colour (before 1.8.1 it also darkened the colour by the opacity).
        out_a = alpha + old_a * (1 - alpha)
        rgb = (res * alpha + base * old_a * (1 - alpha)) / np.maximum(out_a, 1e-6)
        self.a[s[0], s[1], :3] = np.clip(np.where(out_a > 0, rgb, base), 0, 1)
        self.a[s[0], s[1], 3:4] = out_a

    def merge(self, lay, mode="mix", opacity=1.0):
        """Merge a layer down (its alpha is the mask)."""
        was, self.transparent = self.transparent, False
        self.paint(None, lay.a[..., :3], mode, opacity, mask=lay.a[..., 3])
        self.transparent = was

    def clear_alpha(self, r):
        """Make a region transparent (cut-outs, e.g. the gaps of a lampshade fringe)."""
        s = self._sl(r); self.a[s[0], s[1], 3] = 0

    # ---------- fills
    def fill(self, r, color, mode="mix", opacity=1.0):
        self.paint(r, color, mode, opacity)

    def gradient(self, r, c0, c1, axis="y", mode="multiply", opacity=1.0, power=1.0):
        """Linear gradient: c0 at left/bottom → c1 at right/top."""
        x0, y0, x1, y1 = r
        n = (y1 - y0) if axis == "y" else (x1 - x0)
        t = np.linspace(0, 1, max(n, 1), dtype=np.float32) ** power
        g = (1 - t)[:, None] * np.asarray(c0, np.float32) + t[:, None] * np.asarray(c1, np.float32)
        arr = g[:, None, :].repeat(x1 - x0, 1) if axis == "y" else g[None, :, :].repeat(y1 - y0, 0)
        self.paint(r, arr, mode, opacity)

    def alpha_gradient(self, r, color=(0, 0, 0), a0=0.6, a1=0.0, axis="y"):
        """Colour fading to transparent — for painting on a separate shadow layer (Part 2 armchair)."""
        x0, y0, x1, y1 = r
        n = (y1 - y0) if axis == "y" else (x1 - x0)
        t = np.linspace(a0, a1, max(n, 1), dtype=np.float32)
        m = np.zeros((self.h, self.w), np.float32)
        if axis == "y": m[y0:y1, x0:x1] = t[:, None]
        else: m[y0:y1, x0:x1] = t[None, :]
        self.paint(None, color, "mix", 1.0, mask=m)

    def edge_shadow(self, r, side="top", width=4, dark=0.35, opacity=0.8):
        """Painted AO strip on one side of a region (under overhangs, tops of legs)."""
        x0, y0, x1, y1 = r; w = width
        spec = {"top": ((x0, y1 - w, x1, y1), (1, 1, 1), (dark,) * 3, "y"),
                "bottom": ((x0, y0, x1, y0 + w), (dark,) * 3, (1, 1, 1), "y"),
                "left": ((x0, y0, x0 + w, y1), (dark,) * 3, (1, 1, 1), "x"),
                "right": ((x1 - w, y0, x1, y1), (1, 1, 1), (dark,) * 3, "x")}[side]
        self.gradient(spec[0], spec[1], spec[2], spec[3], "multiply", opacity)

    def blob_shadow(self, cx, cy, rx, ry, dark=0.4, opacity=0.7):
        """Soft elliptical drop shadow (under handles, knobs, a plant in its pot)."""
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        m = np.clip(1 - (((xx - cx) / max(rx, 1e-3)) ** 2 + ((yy - cy) / max(ry, 1e-3)) ** 2), 0, 1)
        self.paint(None, (dark,) * 3, "multiply", opacity, mask=m.astype(np.float32))

    def poly(self, pts, color, mode="mix", opacity=1.0, soft=0.0):
        """Polygon fill (polygonal lasso). soft>0 feathers the edge like a soft brush."""
        m = polygon_mask(self.w, self.h, pts)
        if soft > 0: m = blur_array(m[..., None], soft)[..., 0]
        self.paint(None, color, mode, opacity, mask=m)

    # ---------- surfaces
    def noise(self, r=None, amount=0.15, mode="overlay", seed=0, mono=True):
        rng = np.random.default_rng(seed)
        x0, y0, x1, y1 = r if r else (0, 0, self.w, self.h)
        n = rng.random((y1 - y0, x1 - x0, 1 if mono else 3), dtype=np.float32)
        self.paint(r, np.repeat(n, 3, 2) if mono else n, mode, amount)

    def grain(self, r, color, dark=0.75, stretch=8, axis="x", seed=1, opacity=1.0):
        """Procedural wood/fabric streaks along `axis` when no photo is available."""
        rng = np.random.default_rng(seed)
        x0, y0, x1, y1 = r; h, w = y1 - y0, x1 - x0
        if axis == "x":
            b = rng.random((h, max(w // stretch + 2, 2)), dtype=np.float32)
            xs = np.linspace(0, b.shape[1] - 1, w)
            n = np.stack([np.interp(xs, np.arange(b.shape[1]), row) for row in b])
        else:
            b = rng.random((max(h // stretch + 2, 2), w), dtype=np.float32)
            ys = np.linspace(0, b.shape[0] - 1, h)
            n = np.stack([np.interp(ys, np.arange(b.shape[0]), col) for col in b.T], 1)
        self.paint(r, (dark + (1 - dark) * n)[..., None] * np.asarray(color, np.float32), "mix", opacity)

    def paste(self, r, src, rotate90=0, crop=None, opacity=1.0, mode="mix", tile=None):
        """Photo reference (HxWx3/4 array, bottom-up) downscaled into r. crop=(x0,y0,x1,y1) in src pixels.
        tile=(nx, ny) repeats the source (duplicate the wood to fill a tall wardrobe texture)."""
        if crop:
            cx0, cy0, cx1, cy1 = crop; src = src[cy0:cy1, cx0:cx1]
        src = np.rot90(src[..., :3], rotate90)
        x0, y0, x1, y1 = r
        if tile:
            nx, ny = tile
            piece = resize(src, max(1, (x1 - x0) // nx), max(1, (y1 - y0) // ny))
            big = np.tile(piece, (ny + 1, nx + 1, 1))[: y1 - y0, : x1 - x0]
            self.paint(r, big, mode, opacity)
        else:
            self.paint(r, resize(src, x1 - x0, y1 - y0), mode, opacity)

    def folds(self, r, count=5, depth=0.6, dark=(0.25, 0.2, 0.2), radius=2.5, hem="bottom", opacity=0.6, width=0.3):
        """Hanging-fabric folds: dark triangles widening toward the hem, blurred, multiplied (bedspread, curtains)."""
        x0, y0, x1, y1 = r
        lay = Tex.layer_new(self.w, self.h); step = (x1 - x0) / count
        for i in range(count):
            cx = x0 + step * (i + 0.5)
            base_y, tip_y = (y1, y1 - (y1 - y0) * depth) if hem == "top" else (y0, y0 + (y1 - y0) * depth)
            lay.poly([(cx - step * width, base_y), (cx + step * width, base_y), (cx, tip_y)], dark)
        lay.a = blur_array(lay.a, radius)
        self.merge(lay, "multiply", opacity)

    # ---------- colour adjust / filters
    def adjust(self, r, brightness=1.0, saturation=1.0, tint=None, contrast=1.0, hue_to=None, hue_amount=0.0):
        """Hue/Sat & Brightness/Contrast. hue_to=(r,g,b) recolours toward a target hue (red curtains → dark green)."""
        s = self._sl(r); c = self.a[s][..., :3]
        lum = c.mean(-1, keepdims=True)
        if hue_to is not None and hue_amount:
            target = lum * np.asarray(hue_to, np.float32) / max(np.mean(hue_to), 1e-3)
            c = c * (1 - hue_amount) + target * hue_amount
        c = lum + (c - lum) * saturation
        c = (c - 0.5) * contrast + 0.5
        c = c * brightness
        if tint is not None: c = c * np.asarray(tint, np.float32)
        self.a[s[0], s[1], :3] = np.clip(c, 0, 1)

    def sharpen(self, r=None, opacity=0.4):
        """Filter > Other > Custom sharpen on a duplicate at `opacity` (40% wood, 15% soft materials)."""
        c = self.a[..., :3]; p = np.pad(c, ((1, 1), (1, 1), (0, 0)), mode="edge")
        sharp = np.clip(5 * c - p[:-2, 1:-1] - p[2:, 1:-1] - p[1:-1, :-2] - p[1:-1, 2:], 0, 1)
        s = self._sl(r)
        self.a[s[0], s[1], :3] = c[s] * (1 - opacity) + sharp[s] * opacity

    def blur(self, r=None, radius=2.5):
        s = self._sl(r); self.a[s[0], s[1]] = blur_array(self.a[s].copy(), radius)

    # ---------- 1-px pencil
    def px(self, x, y, color, opacity=1.0):
        if 0 <= x < self.w and 0 <= y < self.h:
            if self.transparent and self.a[y, x, 3] == 0: self.a[y, x, :3] = color
            else: self.a[y, x, :3] = self.a[y, x, :3] * (1 - opacity) + np.asarray(color) * opacity
            self.a[y, x, 3] += opacity * (1 - self.a[y, x, 3])

    def line(self, x0, y0, x1, y1, color, opacity=1.0, width=1):
        """Pencil line (Shift-straight). width=2 for door/drawer dividers."""
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), -abs(y1 - y0); sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            for k in range(width):
                if dx >= -dy: self.px(x0, y0 - k, color, opacity)
                else: self.px(x0 + k, y0, color, opacity)
            if x0 == x1 and y0 == y1: break
            e2 = 2 * err
            if e2 >= dy: err += dy; x0 += sx
            if e2 <= dx: err += dx; y0 += sy

    def polyline(self, pts, color, opacity=1.0, closed=True):
        """Click-to-click 1-px outline (decorative ring on a coffee table following its octagon)."""
        n = len(pts)
        for i in range(n if closed else n - 1):
            (a, b), (c, d) = pts[i], pts[(i + 1) % n]
            self.line(round(a), round(b), round(c), round(d), color, opacity)

    def outline(self, r, color, opacity=1.0, width=1):
        x0, y0, x1, y1 = r; x1 -= 1; y1 -= 1
        for k in range(width):
            for a, b, c, d in ((x0, y0 + k, x1, y0 + k), (x0, y1 - k, x1, y1 - k),
                               (x0 + k, y0, x0 + k, y1), (x1 - k, y0, x1 - k, y1)):
                self.line(a, b, c, d, color, opacity)

    def bevel_rect(self, r, light, dark, opacity=1.0):
        """Raised panel lit from above: light top/left edge, dark bottom/right edge."""
        x0, y0, x1, y1 = r; x1 -= 1; y1 -= 1
        self.line(x0, y1, x1, y1, light, opacity); self.line(x0, y0, x0, y1, light, opacity)
        self.line(x0, y0, x1, y0, dark, opacity); self.line(x1, y0, x1, y1, dark, opacity)

    def inset_rect(self, r, light, dark, opacity=1.0):
        """Recessed panel / groove (inverse lighting)."""
        self.bevel_rect(r, dark, light, opacity)

    def recessed_panel(self, r, shade_op=0.20, light_op=0.06, inner_light_op=0.03, inner_shade_op=0.12, light_from="top-left"):
        """Classic door/cabinet panel (Part 3 door): outer dark lines on two sides + faint white on the opposite two,
        then a second inner ring with reversed, fainter values. Flip light_from to match the scene light."""
        x0, y0, x1, y1 = r; x1 -= 1; y1 -= 1
        K, W = (0, 0, 0), (1, 1, 1)
        tl = light_from == "top-left"
        top_c, left_c = (K, K) if tl else (W, W)
        bot_c, right_c = (W, W) if tl else (K, K)
        def ring(a0, b0, a1, b1, dark_op, white_op, invert=False):
            tc, lc, bc, rc = (bot_c, right_c, top_c, left_c) if invert else (top_c, left_c, bot_c, right_c)
            op = lambda c: dark_op if c == K else white_op
            self.line(a0, b1, a1, b1, tc, op(tc)); self.line(a0, b0, a0, b1, lc, op(lc))
            self.line(a0, b0, a1, b0, bc, op(bc)); self.line(a1, b0, a1, b1, rc, op(rc))
        ring(x0, y0, x1, y1, shade_op, light_op)
        ring(x0 + 2, y0 + 2, x1 - 2, y1 - 2, inner_shade_op, inner_light_op, invert=True)

    def emboss_line(self, x0, y0, x1, y1, dark=(0, 0, 0), light=(1, 1, 1), opacity=0.5, raised=False):
        """Carved (default) or raised 1-px line lit from above: dark line + light line 1 px below/above."""
        off = 1 if raised else -1
        self.line(x0, y0 + off, x1, y1 + off, light, opacity * 0.5)
        self.line(x0, y0, x1, y1, dark, opacity)

    def soft_line(self, x0, y0, x1, y1, color, width=5, opacity=0.6, mode="multiply"):
        """Soft-brush straight stroke (shadow separating parts painted on one face)."""
        m = np.zeros((self.h, self.w), np.float32); n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x = int(round(x0 + (x1 - x0) * i / n)); y = int(round(y0 + (y1 - y0) * i / n))
            if 0 <= x < self.w and 0 <= y < self.h: m[y, x] = 1
        m = np.clip(blur_array(m[..., None], width)[..., 0] * width, 0, 1)
        self.paint(None, color, mode, opacity, mask=m)

    def hole_pattern(self, r, step=2, color=(0, 0, 0), opacity=0.4, highlight=None):
        """Speaker grille / vents: 1-px dots every `step` px; highlight adds a lit pixel 1 below."""
        x0, y0, x1, y1 = r
        for y in range(y1 - 1, y0 - 1, -step):
            for x in range(x0, x1, step):
                if highlight is not None: self.px(x, y - 1, highlight, opacity * 0.6)
                self.px(x, y, color, opacity)

    def repeat_marks(self, x0, y_top, glyph_rows, count, spacing, color, opacity=0.7, rows=1, row_gap=4):
        """Repeat a tiny glyph (list of '0101' strings, top→bottom) — radio dial frequency marks, fringe tassels."""
        for rr in range(rows):
            for i in range(count):
                gx = x0 + i * spacing; gy = y_top - rr * (len(glyph_rows) + row_gap)
                for ry, bits in enumerate(glyph_rows):
                    for cx, b in enumerate(bits):
                        if b == "1": self.px(gx + cx, gy - ry, color, opacity)

    def pill(self, x0, y0, w, h, rim=(0.75, 0.7, 0.55), rim2=(0.45, 0.4, 0.3), hole=(0.06, 0.05, 0.04), shadow=0.5):
        """Painted drawer/door pull (no geometry): metal-rim pill, dark recess, shadow below."""
        self.paint((x0 + 1, y0 - 1, x0 + w, y0), (0, 0, 0), "multiply", shadow * 0.6)
        self.fill((x0 + 1, y0 + 1, x0 + w - 1, y0 + h - 1), hole)
        self.line(x0 + 1, y0 + h - 1, x0 + w - 2, y0 + h - 1, rim)
        self.line(x0 + 1, y0, x0 + w - 2, y0, rim2)
        for yy in range(y0 + 1, y0 + h - 1):
            self.px(x0, yy, rim2); self.px(x0 + w - 1, yy, rim2)
        self.px(x0 + 1, y0 + h - 2, rim2, 0.4); self.px(x0 + w - 2, y0 + 1, rim, 0.4)

    def text(self, x, y_top, s, color, opacity=1.0, spacing=1):
        """4×5 pixel text; (x, y_top) = top-left pixel."""
        for ch in s.upper():
            for row, bits in enumerate(FONT.get(ch, FONT[" "]).split()):
                for col, b in enumerate(bits):
                    if b == "1": self.px(x + col, y_top - row, color, opacity)
            x += 4 + spacing

    def stroke(self, lay, color=(0, 0, 0), opacity=0.2, size=1):
        """Layer style > Stroke (outside) around the opaque pixels of `lay` (remote control, lamp base plate)."""
        m = lay.a[..., 3] > 0.5; d = m.copy()
        for _ in range(size):
            e = d.copy()
            e[1:] |= d[:-1]; e[:-1] |= d[1:]; e[:, 1:] |= d[:, :-1]; e[:, :-1] |= d[:, 1:]
            d = e
        self.paint(None, color, "mix", opacity, mask=(d & ~m).astype(np.float32))

    # ---------- copy / transform (exact, never resampled)
    def crop(self, r):
        x0, y0, x1, y1 = r; return self.a[y0:y1, x0:x1].copy()

    def stamp(self, src, x0, y0, opacity=1.0, flip_x=False, flip_y=False, rot90=0, mode="mix"):
        """Paste a small RGBA array 1:1 with exact flips/rotations (Edit>Transform, not free transform)."""
        s = src
        if flip_x: s = s[:, ::-1]
        if flip_y: s = s[::-1]
        if rot90: s = np.rot90(s, rot90)
        h, w = s.shape[:2]
        mask = None
        if s.shape[-1] == 4:
            mask = np.zeros((self.h, self.w), np.float32)
            ys, xs = self._sl((x0, y0, x0 + w, y0 + h))
            mask[ys, xs] = s[: ys.stop - ys.start, : xs.stop - xs.start, 3]
        self.paint((x0, y0, x0 + w, y0 + h), s[..., :3][: min(h, self.h - y0), : min(w, self.w - x0)], mode, opacity, mask=mask)

    # ---------- I/O
    def to_blender(self, name, filepath=None, alpha=None, relative=True):
        """Write into a Blender image (alpha=True keeps transparency, e.g. fringe cut-outs) and optionally save PNG.
        relative=True: after the save, the image keeps a path relative to the .blend file (//textures/...),
        so the project folder can move. If the .blend file is not saved, the path stays absolute."""
        import bpy, os
        use_alpha = self.transparent or bool((self.a[..., 3] < 1).any()) if alpha is None else alpha
        img = bpy.data.images.get(name)
        if img is None or tuple(img.size) != (self.w, self.h):
            if img: bpy.data.images.remove(img)
            img = bpy.data.images.new(name, self.w, self.h, alpha=use_alpha)
        img.alpha_mode = "STRAIGHT"
        img.pixels.foreach_set(self.a.ravel())
        img.update()
        if filepath:
            filepath = os.path.abspath(os.path.expanduser(filepath))
            os.makedirs(os.path.dirname(filepath), exist_ok=True)
            img.filepath_raw = filepath; img.file_format = "PNG"; img.save()
            if relative and bpy.data.filepath:
                img.filepath_raw = bpy.path.relpath(filepath)
        return img

    def save_png(self, path):
        """Save the canvas as a PNG. Works in Blender and in plain Python."""
        _save_png(self.a, path)

    # ---------- finishing (pipeline 1.1)
    def apply_hand_layer(self, path):
        """Merge a hand-drawn RGBA PNG over the canvas. The PNG must have the canvas size. Its alpha is the mask.
        Use it for logos and lettering that a person draws in a pixel editor (Pixelorama, Aseprite, LibreSprite).
        If the file does not exist, nothing changes and the result is False. The file is read fresh each time."""
        import os
        path = os.path.expanduser(path) if path else path
        if not path or not os.path.exists(path):
            return False
        src = _load_png(path)
        if src.shape[:2] != (self.h, self.w):
            raise ValueError(f"hand layer is {src.shape[1]}x{src.shape[0]} px, canvas is {self.w}x{self.h} px")
        if src.shape[-1] == 3:
            src = np.concatenate([src, np.ones(src.shape[:2] + (1,), np.float32)], -1)
        self.stamp(src, 0, 0)
        return True

    def quantize(self, n=16, palette=None, r=None, iters=16):
        """Reduce the colours of region r (None = all) to n colours, like a PS1 4-bit CLUT (n=16).
        palette=[(r, g, b), ...] snaps to those colours instead. Only pixels with alpha > 0 count.
        Alpha does not change. Returns the palette that was used, as a list of RGB tuples."""
        s = self._sl(r)
        reg = self.a[s]
        m = reg[..., 3] > 0
        if not m.any():
            return []
        rgb = reg[..., :3][m]
        q = np.round(rgb * 255).astype(np.int32)
        cols, inv, cnt = np.unique(q, axis=0, return_inverse=True, return_counts=True)
        inv = inv.reshape(-1)
        cols = cols.astype(np.float32) / 255.0
        if palette is not None:
            cent = np.asarray(palette, np.float32).reshape(-1, 3)
        elif len(cols) <= n:
            cent = cols
        else:
            # Deterministic start: the most frequent colour, then the farthest colours (k-means++ without random).
            order = np.argsort(-cnt, kind="stable")
            cent = [cols[order[0]]]
            d = ((cols - cent[0]) ** 2).sum(1)
            for _ in range(1, n):
                i = int(np.argmax(d * np.sqrt(cnt)))
                cent.append(cols[i]); d = np.minimum(d, ((cols - cols[i]) ** 2).sum(1))
            cent = np.asarray(cent, np.float32)
            w = cnt.astype(np.float32)[:, None]
            for _ in range(iters):
                lab = ((cols[:, None, :] - cent[None]) ** 2).sum(2).argmin(1)
                new = cent.copy()
                for k in range(len(cent)):
                    sel = lab == k
                    if sel.any():
                        new[k] = (cols[sel] * w[sel]).sum(0) / w[sel].sum()
                if np.allclose(new, cent, atol=1e-4):
                    cent = new; break
                cent = new
        lab = ((cols[:, None, :] - cent[None]) ** 2).sum(2).argmin(1)
        out = reg[..., :3].copy()
        out[m] = cent[lab[inv]]
        self.a[s[0], s[1], :3] = out
        used = np.unique(lab)
        return [tuple(round(float(c), 4) for c in cent[k]) for k in used]

    def count_colours(self, r=None):
        """Number of distinct RGB colours among pixels with alpha > 0."""
        reg = self.a[self._sl(r)]
        rgb = reg[..., :3][reg[..., 3] > 0]
        return int(len(np.unique(np.round(rgb * 255).astype(np.int32), axis=0))) if len(rgb) else 0

    def preview(self, path, scale=8):
        """Save a copy enlarged scale x with nearest-neighbour pixels, for review (a 64 px texture → 512 px).
        Read this file to judge small details such as 4 px letters. It is not a texture: do not assign it."""
        big = np.repeat(np.repeat(self.a, scale, axis=0), scale, axis=1)
        _save_png(big, path)
        return path


# Backwards-compatible alias
def new_layer(w, h):
    return Tex.layer_new(w, h)

def load_blender_image(path_or_name):
    """Image file/datablock → bottom-up float array HxWx4 (reuse a texture from another asset in the set)."""
    import bpy, os
    img = bpy.data.images.get(path_or_name) or bpy.data.images.load(os.path.abspath(path_or_name), check_existing=True)
    w, h = img.size; a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
    return a.reshape(h, w, 4)

def uv_island_bounds(obj, face_indices=None, uv_layer=None):
    """UV bbox (u0,v0,u1,v1) of faces (all if None). Object mode."""
    me = obj.data; uvl = me.uv_layers[uv_layer] if uv_layer else me.uv_layers.active
    faces = me.polygons if face_indices is None else [me.polygons[i] for i in face_indices]
    us, vs = [], []
    for p in faces:
        for li in p.loop_indices:
            u, v = uvl.data[li].uv; us.append(u); vs.append(v)
    return (min(us), min(vs), max(us), max(vs))

Tex.layer = Tex.paint      # alias (older scripts)
Tex.resize = staticmethod(resize)


# --------------------------------------------------------------------------- file I/O and guides (pipeline 1.1)
def _save_png(arr, path):
    """Save a bottom-up float HxWx4 array as an 8-bit PNG. Uses PIL if it exists, else a temporary Blender image."""
    import os
    path = os.path.abspath(os.path.expanduser(path))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    try:
        from PIL import Image
    except ImportError:
        Image = None
    if Image is not None:
        out = (np.flipud(np.clip(arr, 0, 1)) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(out, "RGBA").save(path)
        return path
    import bpy
    h, w = arr.shape[:2]
    img = bpy.data.images.new("_psx_tmp_save", w, h, alpha=True)
    try:
        img.alpha_mode = "STRAIGHT"
        img.pixels.foreach_set(np.ascontiguousarray(arr, np.float32).ravel())
        img.filepath_raw = path; img.file_format = "PNG"; img.save()
    finally:
        bpy.data.images.remove(img)
    return path

def _load_png(path):
    """Read a PNG fresh from disk (no cached datablock) as a bottom-up float HxWx4 array."""
    import os
    path = os.path.abspath(os.path.expanduser(path))
    try:
        import bpy
    except ImportError:
        bpy = None
    if bpy is not None:
        img = bpy.data.images.load(path, check_existing=False)
        try:
            w, h = img.size; a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
        finally:
            bpy.data.images.remove(img)
        return a.reshape(h, w, 4)
    from PIL import Image
    im = Image.open(path).convert("RGBA")
    return np.flipud(np.asarray(im, np.float32) / 255.0).copy()

def uv_guide(objs, w, h, path, scale=1, color=(1.0, 0.0, 1.0), opacity=0.6):
    """Draw the UV edges of the objects on a transparent w x h canvas (scaled by `scale`) and save it as a PNG.
    Load it as a reference layer in a pixel editor to draw the hand layer. Object mode only."""
    t = Tex.layer_new(w * scale, h * scale)
    for obj in objs:
        me = obj.data
        if not me.uv_layers:
            continue
        uvl = me.uv_layers.active
        for p in me.polygons:
            pts = [tuple(uvl.data[li].uv) for li in p.loop_indices]
            for (u0, v0), (u1, v1) in zip(pts, pts[1:] + pts[:1]):
                x0 = min(int(u0 * w * scale), w * scale - 1); y0 = min(int(v0 * h * scale), h * scale - 1)
                x1 = min(int(u1 * w * scale), w * scale - 1); y1 = min(int(v1 * h * scale), h * scale - 1)
                t.line(x0, y0, x1, y1, color, opacity)
    _save_png(t.a, path)
    return path


# --------------------------------------------------------------------------- layer stack (pipeline 1.4)
class Stack:
    """Named layers of one texture, for the layered .aseprite source (psx_ase.sync).
    Standard order, bottom to top: code:base, code:details, hand, code:ao, code:light, code:grime, ref:uvguide
    (code:shadows is the legacy name of code:ao, pipeline 1.4).
    paint.py paints each stage into its own layer. The hand layer exists only in the .aseprite file:
    code never writes it."""
    ORDER = ["code:base", "code:details", "hand", "code:ao", "code:shadows", "code:light", "code:grime", "ref:uvguide"]

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.layers = {}            # name -> dict(tex, blend, opacity, visible, file)

    def layer(self, name, blend="normal", opacity=255, visible=True, bg=None):
        """New layer. bg=None: transparent. bg=(r, g, b): opaque fill (white for a multiply layer)."""
        if name == "hand":
            raise ValueError("the hand layer is not written by code")
        t = Tex.layer_new(self.w, self.h) if bg is None else Tex(self.w, self.h, bg)
        self.layers[name] = {"tex": t, "blend": blend, "opacity": int(opacity), "visible": bool(visible), "file": None}
        return t

    def add_file(self, name, path, blend="normal", opacity=255, visible=True):
        """Layer from an image file (for example ref:uvguide)."""
        self.layers[name] = {"tex": None, "blend": blend, "opacity": int(opacity), "visible": bool(visible),
                             "file": os.path.abspath(os.path.expanduser(path))}

    def save_pngs(self, folder):
        """Write each layer as an RGBA PNG. Returns the layer list for psx_ase.sync, in ORDER."""
        os.makedirs(folder, exist_ok=True); out = []
        names = [n for n in self.ORDER if n in self.layers] + [n for n in self.layers if n not in self.ORDER]
        for n in names:
            L = self.layers[n]
            path = L["file"] or os.path.join(folder, n.replace(":", "_") + ".png")
            if L["file"] is None:
                _save_png(L["tex"].a, path)
            out.append({"name": n, "png": path, "blend": L["blend"], "opacity": L["opacity"], "visible": L["visible"]})
        return out
