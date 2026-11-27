"""生成轻账 App 图标（1024x1024），输出到 Resources/Assets.xcassets/AppIcon.appiconset/。

运行：python tools/make_icon.py
"""
from pathlib import Path
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SIZE = 1024
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"

FONT_CANDIDATES = [
    r"C:\Windows\Fonts\msyhbd.ttc",
    r"C:\Windows\Fonts\segoeuib.ttf",
    r"C:\Windows\Fonts\arialbd.ttf",
]


def background() -> Image.Image:
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / (SIZE - 1)
    t = np.clip(0.62 * x + 0.50 * y, 0, 1) ** 0.9

    top = np.array([30, 226, 170], dtype=np.float32)
    bottom = np.array([6, 40, 36], dtype=np.float32)
    rgb = top[None, None, :] * (1 - t[..., None]) + bottom[None, None, :] * t[..., None]

    glow = np.clip(1 - np.sqrt((x - 0.20) ** 2 + (y - 0.10) ** 2) / 0.72, 0, 1) ** 2
    rgb = rgb + glow[..., None] * np.array([28, 96, 74], dtype=np.float32)

    # 边缘压暗，让图标在桌面更有体量
    vignette = np.clip(1 - np.sqrt((x - 0.5) ** 2 + (y - 0.5) ** 2) / 0.78, 0, 1) ** 1.4
    rgb = rgb * (0.72 + 0.28 * vignette[..., None])

    # 细噪点，避免大面积渐变出现色带
    rng = np.random.default_rng(7)
    rgb = rgb + rng.normal(0, 3.2, (SIZE, SIZE, 1))

    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")


def load_font(size: int):
    for candidate in FONT_CANDIDATES:
        path = Path(candidate)
        if path.exists():
            try:
                return ImageFont.truetype(str(path), size)
            except OSError:
                continue
    return None


def main() -> None:
    image = background()
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    cx = cy = SIZE / 2

    # 大圆：磨砂玻璃底
    draw.ellipse((cx - 380, cy - 380, cx + 380, cy + 380), fill=(255, 255, 255, 22))
    draw.ellipse((cx - 380, cy - 380, cx + 380, cy + 380), outline=(255, 255, 255, 52), width=3)

    image = Image.alpha_composite(image, overlay)

    # 顶部弧形高光（模拟玻璃反光）
    sheen = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    sd.arc(
        (cx - 350, cy - 350, cx + 350, cy + 350),
        start=200,
        end=340,
        fill=(255, 255, 255, 70),
        width=10,
    )
    sheen = sheen.filter(ImageFilter.GaussianBlur(12))
    image = Image.alpha_composite(image, sheen)

    # 柔和高光
    light = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ld = ImageDraw.Draw(light)
    ld.ellipse((cx - 280, cy - 350, cx + 40, cy - 60), fill=(255, 255, 255, 34))
    light = light.filter(ImageFilter.GaussianBlur(70))
    image = Image.alpha_composite(image, light)

    # ￥ 符号
    font = load_font(430)
    text_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    td = ImageDraw.Draw(text_layer)

    if font is not None:
        bbox = td.textbbox((0, 0), "¥", font=font, anchor="lt")
        w = bbox[2] - bbox[0]
        h = bbox[3] - bbox[1]
        origin = (cx - w / 2 - bbox[0], cy - h / 2 - bbox[1] - 8)
        td.text(origin, "¥", font=font, fill=(255, 255, 255, 255), anchor="lt")
    else:
        # 无字体时手绘 ￥
        stroke = 58
        td.line([(cx, cy + 210), (cx, cy + 20)], fill="white", width=stroke, joint="curve")
        td.line([(cx - 200, cy - 230), (cx, cy + 20)], fill="white", width=stroke, joint="curve")
        td.line([(cx + 200, cy - 230), (cx, cy + 20)], fill="white", width=stroke, joint="curve")
        td.line([(cx - 210, cy + 60), (cx + 210, cy + 60)], fill="white", width=stroke)
        td.line([(cx - 210, cy + 150), (cx + 210, cy + 150)], fill="white", width=stroke)

    # 投影
    shadow = text_layer.filter(ImageFilter.GaussianBlur(26))
    shadow_alpha = shadow.split()[3].point(lambda v: int(v * 0.45))
    shadow.putalpha(shadow_alpha)
    shadow = shadow.point(lambda v: v)
    tinted = Image.new("RGBA", (SIZE, SIZE), (4, 46, 40, 255))
    tinted.putalpha(shadow.split()[3])
    image = Image.alpha_composite(image, tinted)

    image = Image.alpha_composite(image, text_layer)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    image.convert("RGB").save(OUT, "PNG")
    print(f"wrote {OUT} ({OUT.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
