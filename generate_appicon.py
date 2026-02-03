#!/usr/bin/env python3
"""
DisplaySnooze AppIcon 生成器
设计：显示器 + 月亮休眠符号
"""

from PIL import Image, ImageDraw
import os
import sys

# macOS AppIcon 所需的尺寸
ICON_SIZES = [16, 32, 64, 128, 256, 512, 1024]

def create_display_icon(size):
    """
    创建指定尺寸的显示器图标

    设计元素：
    - 显示器外框（圆角矩形）
    - 屏幕区域（深色）
    - 月亮符号（休眠）
    """
    # 创建透明背景
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 计算各元素尺寸
    padding = size // 10
    display_width = size - 2 * padding
    display_height = int(display_width * 0.7)
    display_x = padding
    display_y = (size - display_height) // 2

    # 显示器外框（浅灰色渐变）
    frame_width = max(2, size // 32)
    frame_color = (180, 180, 180, 255)  # 浅灰色

    # 绘制显示器外框（圆角矩形）
    corner_radius = size // 10
    draw.rounded_rectangle(
        [display_x, display_y, display_x + display_width, display_y + display_height],
        radius=corner_radius,
        fill=(80, 80, 80, 255),  # 深灰色
        outline=frame_color,
        width=frame_width
    )

    # 屏幕区域（更深的颜色）
    screen_padding = frame_width + 2
    draw.rounded_rectangle(
        [display_x + screen_padding, display_y + screen_padding,
         display_x + display_width - screen_padding, display_y + display_height - screen_padding],
        radius=corner_radius // 2,
        fill=(30, 30, 30, 255)  # 很深的灰色
    )

    # 绘制月亮符号（休眠）
    moon_center_x = size // 2
    moon_center_y = size // 2
    moon_radius = size // 6

    # 月亮外圆（淡黄色）
    draw.ellipse(
        [moon_center_x - moon_radius, moon_center_y - moon_radius,
         moon_center_x + moon_radius, moon_center_y + moon_radius],
        fill=(100, 100, 100, 200)  # 灰色月亮（低透明度）
    )

    # 月亮内圆（更小的月亮形状）
    inner_radius = int(moon_radius * 0.7)
    offset_x = int(moon_radius * 0.3)
    draw.ellipse(
        [moon_center_x + offset_x - inner_radius, moon_center_y - inner_radius,
         moon_center_x + offset_x + inner_radius, moon_center_y + inner_radius],
        fill=(30, 30, 30, 255)  # 与屏幕同色，形成新月效果
    )

    # 添加显示器底座
    stand_width = display_width // 3
    stand_height = max(2, size // 20)
    stand_x = (size - stand_width) // 2
    stand_y = display_y + display_height

    draw.rounded_rectangle(
        [stand_x, stand_y, stand_x + stand_width, stand_y + stand_height],
        radius=1,
        fill=(120, 120, 120, 255)
    )

    return img

def create_appicon_assets(output_dir):
    """创建所有尺寸的 AppIcon"""

    # 创建 AppIcon.appiconset 目录结构
    appiconset_path = os.path.join(output_dir, 'AppIcon.appiconset')
    os.makedirs(appiconset_path, exist_ok=True)

    # 生成各尺寸图标
    for size in ICON_SIZES:
        # 创建图标
        icon = create_display_icon(size)

        # 保存为 PNG
        icon_path = os.path.join(appiconset_path, f'icon_{size}x{size}.png')
        icon.save(icon_path, 'PNG')
        print(f"✓ 生成 {size}x{size} 图标")

    # 创建 Contents.json（macOS Big Sur 及以上版本）
    contents_json = '''{
  "images" : [
    {
      "filename" : "icon_16x16.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "16x16"
    },
    {
      "filename" : "icon_32x32.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "16x16"
    },
    {
      "filename" : "icon_32x32.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "32x32"
    },
    {
      "filename" : "icon_64x64.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "32x32"
    },
    {
      "filename" : "icon_128x128.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "128x128"
    },
    {
      "filename" : "icon_256x256.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "128x128"
    },
    {
      "filename" : "icon_256x256.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "256x256"
    },
    {
      "filename" : "icon_512x512.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "256x256"
    },
    {
      "filename" : "icon_512x512.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "512x512"
    },
    {
      "filename" : "icon_1024x1024.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "512x512"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
'''

    with open(os.path.join(appiconset_path, 'Contents.json'), 'w') as f:
        f.write(contents_json)

    print(f"\n✓ AppIcon 已生成到: {appiconset_path}")
    return appiconset_path

def main():
    output_dir = '/Users/hzg115/Documents/DisplaySnooze/DisplaySnooze/Assets.xcassets'

    print("=== DisplaySnooze AppIcon 生成器 ===")
    print("设计：显示器 + 月亮休眠符号")
    print()

    appiconset_path = create_appicon_assets(output_dir)

    print()
    print("=== 预览 ===")
    # 显示 1024x1024 图标的信息
    icon_1024 = create_display_icon(256)  # 使用 256 作为预览
    preview_path = '/tmp/DisplaySnooze_Icon_Preview.png'
    icon_1024.save(preview_path)
    print(f"预览图已保存到: {preview_path}")
    print("可以用以下命令查看: open " + preview_path)

    print()
    print("=== 完成 ===")
    print(f"AppIcon 资源已创建在: {appiconset_path}")
    print("下次构建时会自动包含新图标")

if __name__ == '__main__':
    main()
