import os
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib.tables._s_b_i_x import table__s_b_i_x
from fontTools.ttLib.tables import sbixGlyph, sbixStrike
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString

os.makedirs("Fonts", exist_ok=True)

DIGITS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
GLYPHS = [".notdef", "colon"] + DIGITS + ["frame0", "frame1", "frame2", "frame3"]

FEA = """
@D = [zero one two three four five six seven eight nine];
@E_TENS = [zero two four];
@O_TENS = [one three five];

feature rlig {
  lookup LAST_DIGIT {
  ignore sub @D' @D;
  ignore sub @D' colon;
  sub @E_TENS zero'  by frame0;
  sub @E_TENS four'  by frame0;
  sub @E_TENS eight' by frame0;
  sub @E_TENS one'   by frame1;
  sub @E_TENS five'  by frame1;
  sub @E_TENS nine'  by frame1;
  sub @E_TENS two'   by frame2;
  sub @E_TENS six'   by frame2;
  sub @E_TENS three' by frame3;
  sub @E_TENS seven' by frame3;
  sub @O_TENS two'   by frame0;
  sub @O_TENS six'   by frame0;
  sub @O_TENS three' by frame1;
  sub @O_TENS seven' by frame1;
  sub @O_TENS zero'  by frame2;
  sub @O_TENS four'  by frame2;
  sub @O_TENS eight' by frame2;
  sub @O_TENS one'   by frame3;
  sub @O_TENS five'  by frame3;
  sub @O_TENS nine'  by frame3;
  } LAST_DIGIT;
} rlig;
"""

def build_sbix_font(prefix, idx, img_w, img_h, family_name):
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(GLYPHS)
    cmap = {ord(":"): "colon"}
    for d, gname in enumerate(DIGITS):
        cmap[ord(str(d))] = gname
    fb.setupCharacterMap(cmap)

    pen = TTGlyphPen(None)
    empty_glyph = pen.glyph()
    fb.setupGlyf({g: empty_glyph for g in GLYPHS})

    adv_w = int(round(1000.0 * img_w / img_h))
    metrics = {g: (0, 0) for g in GLYPHS}
    for f in range(4):
        metrics[f"frame{f}"] = (adv_w, 0)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=1000, descent=0)
    fb.setupNameTable({"familyName": family_name, "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=1000, sTypoDescender=0, usWinAscent=1000, usWinDescent=0)
    fb.setupPost()
    fb.setupMaxp()

    sbix_table = table__s_b_i_x()
    strike = sbixStrike.Strike()
    strike.ppem = img_h
    strike.resolution = 72

    for g in GLYPHS:
        if g.startswith("frame"):
            f_idx = int(g.replace("frame", ""))
            png_path = os.path.join("BuildAssets", f"{prefix}{idx}_f{f_idx}.png")
            with open(png_path, "rb") as fp:
                data = fp.read()
            sg = sbixGlyph.Glyph(glyphName=g, graphicType="png ", originOffsetX=0, originOffsetY=0, imageData=data)
        else:
            sg = sbixGlyph.Glyph(glyphName=g)
        strike.glyphs[g] = sg

    sbix_table.strikes[img_h] = strike
    fb.font["sbix"] = sbix_table
    addOpenTypeFeaturesFromString(fb.font, FEA)

    out_path = os.path.join("Fonts", f"{prefix}{idx}.ttf")
    fb.save(out_path)
    print(f"Built {out_path} ({family_name})")

for i in range(7):
    build_sbix_font("stop", i, 352, 100, f"PixelStop{i}")
    build_sbix_font("avatar", i, 24, 24, f"PixelAvatar{i}")