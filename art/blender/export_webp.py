"""Convert lossless PNG masters in art/masters/ to runtime WebPs in game/assets/art/."""

import os
from PIL import Image, ImageDraw

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MASTERS_DIR = os.path.join(REPO_ROOT, "art", "masters")
OUT_DIR = os.path.join(REPO_ROOT, "game", "assets", "art")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    total_bytes = 0
    sprite_thumbs: list[tuple[str, Image.Image]] = []

    for fname in sorted(os.listdir(MASTERS_DIR)):
        if not fname.endswith(".png") or fname.startswith("_"):
            continue
        src = os.path.join(MASTERS_DIR, fname)
        stem = os.path.splitext(fname)[0]
        dst = os.path.join(OUT_DIR, f"{stem}.webp")
        img = Image.open(src)
        if stem == "bench_backdrop":
            img.convert("RGB").save(dst, "WEBP", quality=90, method=6)
        else:
            img.convert("RGBA").save(dst, "WEBP", quality=95, method=6)
            sprite_thumbs.append((stem, img.convert("RGBA")))
        sz = os.path.getsize(dst)
        total_bytes += sz
        print(f"  {stem}.webp: {sz / 1024.0:.1f} KiB ({img.size[0]}x{img.size[1]})")

    # Build a dark-background contact sheet of all sprites for visual inspection
    if sprite_thumbs:
        cols = 3
        cell_w, cell_h = 560, 210
        rows = (len(sprite_thumbs) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (34, 31, 27, 255))
        draw = ImageDraw.Draw(sheet)
        for idx, (stem, simg) in enumerate(sprite_thumbs):
            r = idx // cols
            c = idx % cols
            x0, y0 = c * cell_w, r * cell_h
            draw.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 4, y0 + cell_h - 4], outline=(85, 76, 62, 255))
            # Center sprite inside cell (below label)
            sx = x0 + (cell_w - simg.width) // 2
            sy = y0 + 28 + (cell_h - 32 - simg.height) // 2
            sheet.alpha_composite(simg, (sx, sy))
            draw.text((x0 + 12, y0 + 8), f"{stem} ({simg.width}x{simg.height})", fill=(235, 220, 195, 255))
        sheet.save(os.path.join(MASTERS_DIR, "_parts_sheet.png"))

    print(f"Total runtime WebP size: {total_bytes / 1024.0:.1f} KiB ({total_bytes / (1024*1024):.3f} MiB)")


if __name__ == "__main__":
    main()
