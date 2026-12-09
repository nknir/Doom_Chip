"""Common backgrounds, borders, and result messages."""
import random
import pygame
from .colors import INK, PANEL, WHITE, MUTED, CYAN, PINK, GOLD, GREEN, PURPLE, ORANGE
from .pixel_font import lettering


class RetroStyle:
    def __init__(self):
        self._backgrounds = {}
        self._scanlines = {}
        self.reset_message()

    def text(self, screen, text, pos, color=WHITE, scale=2, right=False, center=False):
        rendered = lettering(text, color, scale)
        x, y = pos
        if right:
            x -= rendered.get_width()
        elif center:
            x -= rendered.get_width() // 2
        screen.blit(rendered, (x, y))

    def background(self, size):
        if size not in self._backgrounds:
            width, height = size
            background = pygame.Surface(size)
            for y in range(height):
                t = y / height
                pygame.draw.line(background, (int(11 + 13 * t), int(10 + 2 * t), int(29 + 18 * t)), (0, y), (width, y))
            stars = random.Random(327)
            for _ in range(58):
                x, y = stars.randrange(30, width - 30), stars.randrange(30, height - 110)
                pygame.draw.rect(background, stars.choice([(50, 47, 82), (76, 61, 108), (77, 100, 123)]), (x, y, 2, 2))
            horizon = height - 140
            for endpoint in range(-width, width * 2, 115):
                pygame.draw.line(background, (56, 28, 79), (width // 2, horizon), (endpoint, height))
            for distance in (0, 15, 35, 62, 98, 139):
                pygame.draw.line(background, (58, 30, 85), (22, horizon + distance), (width - 22, horizon + distance))
            self._backgrounds[size] = background
        return self._backgrounds[size]

    def scanlines(self, screen, area=None):
        size = screen.get_size() if area is None else area.size
        if size not in self._scanlines:
            overlay = pygame.Surface(size, pygame.SRCALPHA)
            for y in range(0, size[1], 4):
                pygame.draw.line(overlay, (0, 0, 0, 35), (0, y), (size[0], y))
            self._scanlines[size] = overlay
        screen.blit(self._scanlines[size], (0, 0) if area is None else area.topleft)

    def frame(self, screen, rect, color, fill=PANEL):
        pygame.draw.rect(screen, fill, rect)
        pygame.draw.rect(screen, color, rect, 2)
        pygame.draw.rect(screen, (53, 45, 81), rect.inflate(-8, -8), 1)
        for x in (rect.left, rect.right - 6):
            for y in (rect.top, rect.bottom - 6):
                pygame.draw.rect(screen, color, (x, y, 6, 6))

    def reset_message(self):
        self._message_key = None
        self._message_background = None

    def draw_message(self, screen, title, subtitle, kicker="PLAYER ONE / STAGE 01", color=CYAN):
        key = title, subtitle, kicker, screen.get_size()
        if key != self._message_key:
            self._message_background = screen.copy()
            self._message_key = key
        screen.blit(self._message_background, (0, 0))
        shade = pygame.Surface(screen.get_size(), pygame.SRCALPHA)
        shade.fill((4, 3, 13, 155))
        screen.blit(shade, (0, 0))
        width, height = screen.get_size()
        rect = pygame.Rect(0, 0, min(760, width - 48), 214)
        rect.center = width // 2, height // 2
        self.frame(screen, rect, color)
        self.text(screen, kicker, (rect.centerx, rect.y + 22), MUTED, 1, center=True)
        scale = min(4, max(2, (rect.width - 46) // max(1, len(title) * 6)))
        self.text(screen, title, (rect.centerx + 3, rect.y + 52), PINK, scale, center=True)
        self.text(screen, title, (rect.centerx, rect.y + 49), color, scale, center=True)
        max_chars = (rect.width - 48) // 12
        words, lines, line = subtitle.upper().split(), [], ""
        for word in words:
            next_line = f"{line} {word}".strip()
            if line and len(next_line) > max_chars:
                lines.append(line)
                line = word
            else:
                line = next_line
        if line:
            lines.append(line)
        for index, line in enumerate(lines[:3]):
            self.text(screen, line, (rect.centerx, rect.y + 111 + index * 22), WHITE, 2, center=True)
        self.text(screen, "RETRO MASHUP", (rect.centerx, rect.bottom - 20), color, 1, center=True)
        self.scanlines(screen, rect)
