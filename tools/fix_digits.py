"""Redraws 2, 3, 5 and 8 of Pixelify Sans (SIL OFL) so they are not mistaken for each other or for S. Safe to run again."""
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.boundsPen import BoundsPen

for weight in ("400", "700"):
    path = "assets/fonts/pixelify-sans-latin-%s-normal.woff2" % weight
    font = TTFont(path)
    glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
    box = BoundsPen(glyphs)
    glyphs[cmap[ord("S")]].draw(box)
    left, bottom, right, top = box.bounds
    wide, high = (right - left) / 4.0, (top - bottom) / 5.0
    # Cells of a 4 x 5 grid, top row first. 2 has a slanted neck, 3 is open on the left, 5 has a square top.
    for char, rows in {"2": [".##.", "#..#", "..#.", ".#..", "####"],
                       "3": ["###.", "...#", ".##.", "...#", "###."],
                       "5": ["####", "#...", "###.", "...#", "###."],
                       "8": [".##.", "#..#", ".##.", "#..#", ".##."]}.items():
        pen = TTGlyphPen(None)
        for r, row in enumerate(rows):
            c = 0
            while c < 4:
                if row[c] != "#":
                    c += 1
                    continue
                end = c
                while end < 4 and row[end] == "#":
                    end += 1
                x0, x1 = round(left + c * wide), round(left + end * wide)
                y1, y0 = round(top - r * high), round(top - (r + 1) * high)
                pen.moveTo((x0, y0)); pen.lineTo((x0, y1)); pen.lineTo((x1, y1)); pen.lineTo((x1, y0)); pen.closePath()
                c = end
        name = cmap[ord(char)]
        font["glyf"][name] = pen.glyph()
        font["hmtx"][name] = (font["hmtx"][name][0], int(left))
    font.flavor = "woff2"
    font.save(path)
