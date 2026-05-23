#!/usr/bin/env python3
"""Mac Cleaner 앱 아이콘 생성 스크립트"""

from PIL import Image, ImageDraw, ImageFont
import math
import os

def create_icon(size):
    """지정된 크기의 앱 아이콘을 생성한다."""
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    # 스케일 팩터
    s = size / 512.0
    
    # 배경: 둥근 사각형 (macOS 스타일)
    margin = int(20 * s)
    corner_radius = int(90 * s)
    
    # 그라데이션 배경 (파란색 → 청록색)
    for y in range(margin, size - margin):
        ratio = (y - margin) / (size - 2 * margin)
        r = int(30 + ratio * 10)
        g = int(120 + ratio * 60)
        b = int(220 - ratio * 40)
        for x in range(margin, size - margin):
            # 둥근 모서리 체크
            if is_inside_rounded_rect(x, y, margin, margin, size - margin, size - margin, corner_radius):
                img.putpixel((x, y), (r, g, b, 255))
    
    # 중앙 원형 게이지 (디스크/메모리 사용률 표현)
    center_x = int(size * 0.5)
    center_y = int(size * 0.45)
    gauge_radius = int(130 * s)
    gauge_width = int(22 * s)
    
    # 게이지 배경 (어두운 원)
    draw_circle_ring(draw, center_x, center_y, gauge_radius, gauge_width, (255, 255, 255, 50))
    
    # 게이지 프로그레스 (밝은 초록 → 파랑, 75% 채움)
    draw_arc_ring(img, center_x, center_y, gauge_radius, gauge_width, -90, 180, s)
    
    # 중앙 체크마크 / 반짝임
    draw_sparkle(draw, center_x, center_y, int(50 * s), (255, 255, 255, 230))
    
    # 하단 텍스트 영역: 빗자루 아이콘 표현
    broom_y = int(size * 0.75)
    draw_broom(draw, center_x, broom_y, s)
    
    return img


def is_inside_rounded_rect(x, y, x1, y1, x2, y2, radius):
    """둥근 사각형 내부인지 확인"""
    if x1 + radius <= x <= x2 - radius:
        return y1 <= y <= y2
    if y1 + radius <= y <= y2 - radius:
        return x1 <= x <= x2
    # 모서리 체크
    corners = [
        (x1 + radius, y1 + radius),
        (x2 - radius, y1 + radius),
        (x1 + radius, y2 - radius),
        (x2 - radius, y2 - radius),
    ]
    for cx, cy in corners:
        if (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2:
            return True
    # 모서리 영역 밖
    if x < x1 + radius and y < y1 + radius:
        return (x - (x1 + radius)) ** 2 + (y - (y1 + radius)) ** 2 <= radius ** 2
    if x > x2 - radius and y < y1 + radius:
        return (x - (x2 - radius)) ** 2 + (y - (y1 + radius)) ** 2 <= radius ** 2
    if x < x1 + radius and y > y2 - radius:
        return (x - (x1 + radius)) ** 2 + (y - (y2 - radius)) ** 2 <= radius ** 2
    if x > x2 - radius and y > y2 - radius:
        return (x - (x2 - radius)) ** 2 + (y - (y2 - radius)) ** 2 <= radius ** 2
    return False


def draw_circle_ring(draw, cx, cy, radius, width, color):
    """원형 링을 그린다."""
    draw.ellipse(
        [cx - radius, cy - radius, cx + radius, cy + radius],
        outline=color, width=width
    )


def draw_arc_ring(img, cx, cy, radius, width, start_angle, end_angle, scale):
    """호 형태의 링을 그린다 (그라데이션)."""
    draw = ImageDraw.Draw(img)
    # PIL의 arc 사용
    bbox = [cx - radius, cy - radius, cx + radius, cy + radius]
    # 밝은 초록에서 시안으로
    draw.arc(bbox, start_angle, end_angle, fill=(100, 255, 180, 255), width=width)


def draw_sparkle(draw, cx, cy, size, color):
    """반짝임(별) 모양을 그린다."""
    # 4방향 다이아몬드
    points = [
        (cx, cy - size),      # 위
        (cx + size // 4, cy), # 오른쪽
        (cx, cy + size),      # 아래
        (cx - size // 4, cy), # 왼쪽
    ]
    draw.polygon(points, fill=color)
    
    # 가로 다이아몬드
    points2 = [
        (cx - size, cy),      # 왼쪽
        (cx, cy - size // 4), # 위
        (cx + size, cy),      # 오른쪽
        (cx, cy + size // 4), # 아래
    ]
    draw.polygon(points2, fill=color)
    
    # 중앙 원
    dot_size = size // 5
    draw.ellipse(
        [cx - dot_size, cy - dot_size, cx + dot_size, cy + dot_size],
        fill=(255, 255, 255, 255)
    )


def draw_broom(draw, cx, cy, scale):
    """간단한 빗자루/청소 아이콘을 그린다."""
    s = scale
    # 빗자루 손잡이 (대각선)
    handle_width = int(6 * s)
    x1 = int(cx - 40 * s)
    y1 = int(cy - 20 * s)
    x2 = int(cx + 40 * s)
    y2 = int(cy + 20 * s)
    draw.line([(x1, y1), (x2, y2)], fill=(255, 255, 255, 200), width=handle_width)
    
    # 빗자루 머리 (부채꼴 모양의 선들)
    head_x = int(cx - 40 * s)
    head_y = int(cy - 20 * s)
    for i in range(-3, 4):
        angle = math.radians(-30 + i * 10)
        end_x = head_x + int(30 * s * math.cos(angle))
        end_y = head_y + int(30 * s * math.sin(angle))
        draw.line(
            [(head_x, head_y), (end_x, end_y)],
            fill=(255, 255, 255, 180),
            width=int(3 * s)
        )


def main():
    output_dir = "/Volumes/SanDisk/kiro_project/MacCleaner/MacCleaner/Resources/Assets.xcassets/AppIcon.appiconset"
    
    # 필요한 크기들
    sizes = [16, 32, 64, 128, 256, 512, 1024]
    
    for size in sizes:
        icon = create_icon(size)
        filename = f"icon_{size}x{size}.png"
        filepath = os.path.join(output_dir, filename)
        icon.save(filepath, 'PNG')
        print(f"  생성: {filename}")
    
    # Contents.json 업데이트
    contents = {
        "images": [
            {"filename": "icon_16x16.png", "idiom": "mac", "scale": "1x", "size": "16x16"},
            {"filename": "icon_32x32.png", "idiom": "mac", "scale": "2x", "size": "16x16"},
            {"filename": "icon_32x32.png", "idiom": "mac", "scale": "1x", "size": "32x32"},
            {"filename": "icon_64x64.png", "idiom": "mac", "scale": "2x", "size": "32x32"},
            {"filename": "icon_128x128.png", "idiom": "mac", "scale": "1x", "size": "128x128"},
            {"filename": "icon_256x256.png", "idiom": "mac", "scale": "2x", "size": "128x128"},
            {"filename": "icon_256x256.png", "idiom": "mac", "scale": "1x", "size": "256x256"},
            {"filename": "icon_512x512.png", "idiom": "mac", "scale": "2x", "size": "256x256"},
            {"filename": "icon_512x512.png", "idiom": "mac", "scale": "1x", "size": "512x512"},
            {"filename": "icon_1024x1024.png", "idiom": "mac", "scale": "2x", "size": "512x512"},
        ],
        "info": {"author": "xcode", "version": 1}
    }
    
    import json
    contents_path = os.path.join(output_dir, "Contents.json")
    with open(contents_path, 'w') as f:
        json.dump(contents, f, indent=2)
    print("  Contents.json 업데이트 완료")
    print("\n✅ 아이콘 생성 완료!")


if __name__ == "__main__":
    main()
