#!/usr/bin/env python3
"""Make assets/font.png, the 16x16 placeholder texture bios_demo.lua
declares (a BIOS build needs exactly one --#texture).  Needs Pillow."""
import os
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(os.path.join(here, "assets"), exist_ok=True)
Image.new("RGBA", (16, 16), (255, 255, 255, 255)).save(
    os.path.join(here, "assets", "font.png"))
print("wrote assets/font.png")
