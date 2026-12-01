class_name PsxPixelText
extends RefCounted
## Tiny pixel text for in-world labels (psx-pipeline 1.12): price tags, counters, LED digits.
## A 3 x 5 pixel glyph set is drawn into an Image, shown by a Sprite3D with nearest filtering.
## One glyph pixel = pixel_m metres, so the text matches the texel size of the asset texture
## (1 / 128 m for a class l asset at loss 2).

const GLYPHS := {
	"0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "111", "001", "111"],
	"4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "001", "001", "001"],
	"8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
	".": ["000", "000", "000", "000", "010"], ",": ["000", "000", "000", "010", "100"],
	"-": ["000", "000", "111", "000", "000"], " ": ["000", "000", "000", "000", "000"],
	"$": ["011", "110", "010", "011", "110"], "c": ["000", "011", "100", "100", "011"],
	"x": ["000", "101", "010", "101", "000"], "/": ["001", "001", "010", "100", "100"],
}


## The text as an Image: glyph pixels in fg, the rest transparent. Unknown characters are blank.
static func image(text: String, fg: Color) -> Image:
	var w: int = maxi(1, text.length() * 4 - 1)
	var img := Image.create(w, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in text.length():
		var g: Array = GLYPHS.get(text[i], GLYPHS[" "])
		for y in 5:
			for x in 3:
				if String(g[y])[x] == "1":
					img.set_pixel(i * 4 + x, y, fg)
	return img


## A Sprite3D that shows the text, centred on its origin, facing +Z. Change it later with set_text().
static func sprite(text: String, pixel_m: float, fg: Color) -> Sprite3D:
	var s := Sprite3D.new()
	s.pixel_size = pixel_m
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PsxPixelText.set_text(s, text, fg)
	return s


static func set_text(s: Sprite3D, text: String, fg: Color) -> void:
	s.texture = ImageTexture.create_from_image(PsxPixelText.image(text, fg))
	s.set_meta("psx_text", text)
