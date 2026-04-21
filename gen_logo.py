from PIL import Image, ImageOps

src = "D:\\Downloads\\ECOSort_MobileApp\\assets\\images\\logoECOMeSort1.png"
im = Image.open(src).convert("RGBA")

SIZE = 1024
# tỉ lệ logo trong khung (0.55–0.75): càng nhỏ càng “icon-like”
SCALE = 0.67

# 1) app_icon_1024: có nền (dùng cho iOS/Android fallback)
bg = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 255))  # nền trắng
logo = ImageOps.contain(im, (int(SIZE*SCALE), int(SIZE*SCALE)))
x = (SIZE - logo.size[0]) // 2
y = (SIZE - logo.size[1]) // 2
bg.paste(logo, (x, y), logo)
bg.save("D:\\Downloads\\ECOSort_MobileApp\\assets\\images\\app_icon_1024.png")

# 2) app_icon_foreground: nền trong suốt (dùng cho Android adaptive icon)
fg = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
fg.paste(logo, (x, y), logo)
fg.save("D:\\Downloads\\ECOSort_MobileApp\\assets\\images\\app_icon_foreground.png")

print("Done")