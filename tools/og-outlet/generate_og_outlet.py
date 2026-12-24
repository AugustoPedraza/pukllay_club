#!/usr/bin/env python3
"""Bake `priv/static/images/og-outlet.webp`, the Outlet share card.

Same 1200x630 brand canvas as the site fallback: purple `--pk-ramp-800`,
white isologo, Pukllay Club wordmark. The extra OUTLET line and sale
description are what a WhatsApp preview needs so the shared link reads
as the sale section.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
ISOLOGO_PATH = REPO_ROOT / "priv" / "static" / "images" / "isologo-dark.png"
BEBAS_FONT_PATH = REPO_ROOT / "priv" / "static" / "fonts" / "bebas-neue-400-latin.woff2"
INTER_FONT_PATH = REPO_ROOT / "priv" / "static" / "fonts" / "inter-400-latin.woff2"
OUT_PATH = REPO_ROOT / "priv" / "static" / "images" / "og-outlet.webp"

CANVAS_W, CANVAS_H = 1200, 630
BACKGROUND = (0x4A, 0x18, 0x7F)
TAGLINE = (0xDE, 0xD4, 0xF3)
MARK_W = 150
GAP = 16


def tracked_width(draw, text, font, tracking):
    width = 0.0
    for index, char in enumerate(text):
        width += draw.textlength(char, font=font)
        if index < len(text) - 1:
            width += tracking
    return width


def draw_tracked(draw, xy, text, font, fill, tracking):
    x, y = xy
    for char in text:
        draw.text((x, y), char, font=font, fill=fill)
        x += draw.textlength(char, font=font) + tracking


def main():
    canvas = Image.new("RGB", (CANVAS_W, CANVAS_H), BACKGROUND)
    draw = ImageDraw.Draw(canvas)

    isologo = Image.open(ISOLOGO_PATH).convert("RGBA")
    mark_h = round(isologo.height * (MARK_W / isologo.width))
    isologo = isologo.resize((MARK_W, mark_h), Image.LANCZOS)

    brand_font = ImageFont.truetype(str(BEBAS_FONT_PATH), 42)
    outlet_font = ImageFont.truetype(str(BEBAS_FONT_PATH), 92)
    tagline_font = ImageFont.truetype(str(INTER_FONT_PATH), 28)
    description_font = ImageFont.truetype(str(INTER_FONT_PATH), 24)

    brand = "PUKLLAY CLUB"
    outlet = "OUTLET"
    tagline = "Juegos en venta"
    description = "Mirá precios y consultá por WhatsApp."

    brand_h, outlet_h, tagline_h, description_h = 42, 92, 36, 32
    total_h = (
        mark_h + GAP + brand_h + GAP + outlet_h + GAP + tagline_h + GAP + description_h
    )
    top = (CANVAS_H - total_h) // 2

    canvas.paste(isologo, ((CANVAS_W - MARK_W) // 2, top), isologo)

    brand_tracking = 0.08 * 42
    brand_w = tracked_width(draw, brand, brand_font, brand_tracking)
    brand_y = top + mark_h + GAP
    draw_tracked(draw, ((CANVAS_W - brand_w) / 2, brand_y), brand, brand_font, (255, 255, 255), brand_tracking)

    outlet_tracking = 0.08 * 92
    outlet_w = tracked_width(draw, outlet, outlet_font, outlet_tracking)
    outlet_y = brand_y + brand_h + GAP
    draw_tracked(draw, ((CANVAS_W - outlet_w) / 2, outlet_y), outlet, outlet_font, (255, 255, 255), outlet_tracking)

    tagline_w = draw.textlength(tagline, font=tagline_font)
    tagline_y = outlet_y + outlet_h + GAP
    draw.text(((CANVAS_W - tagline_w) / 2, tagline_y), tagline, font=tagline_font, fill=TAGLINE)

    description_w = draw.textlength(description, font=description_font)
    description_y = tagline_y + tagline_h + GAP
    draw.text(
        ((CANVAS_W - description_w) / 2, description_y),
        description,
        font=description_font,
        fill=TAGLINE,
    )

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT_PATH, "WEBP", lossless=True, method=6)
    print(f"Wrote {OUT_PATH} ({OUT_PATH.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
