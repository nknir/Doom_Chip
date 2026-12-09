"""Draw the level, the cube, particles, and the HUD."""
import math
import random
import pygame
from graphics.colors import WHITE, MUTED, GOLD, GREEN, CYAN, PINK

SIZE = (960, 540)
BLOCK = 48
GROUND_Y = 440          # screen y of the top of the ground
PLAYER_COLUMN = 4.5     # where the cube sits on screen, in blocks from the left

# Background color travels through these as the level goes on.
COLOR_STOPS = [(32, 84, 214), (92, 46, 200), (178, 40, 160), (214, 70, 60), (40, 150, 120)]


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def level_color(progress):
    p = max(0.0, min(0.999, progress)) * (len(COLOR_STOPS) - 1)
    i = int(p)
    return mix(COLOR_STOPS[i], COLOR_STOPS[i + 1], p - i)


def brighten(color, amount):
    return tuple(min(255, int(c + (255 - c) * amount)) for c in color)


def darken(color, amount):
    return tuple(int(c * (1 - amount)) for c in color)


class Painter:
    def __init__(self):
        self.shade = pygame.Surface(SIZE, pygame.SRCALPHA)
        for y in range(SIZE[1]):
            pygame.draw.line(self.shade, (0, 0, 20, int(150 * y / SIZE[1])), (0, y), (SIZE[0], y))
        rng = random.Random(9)
        self.squares = [(rng.randrange(0, 1920), rng.randrange(20, GROUND_Y - 60), rng.choice((60, 90, 130)))
                        for _ in range(14)]
        self.cube = self._make_cube()
        self.font_big = pygame.font.Font(None, 64)
        self.font_small = pygame.font.Font(None, 28)

    def _make_cube(self):
        cube = pygame.Surface((BLOCK, BLOCK), pygame.SRCALPHA)
        cube.fill((20, 20, 20))
        pygame.draw.rect(cube, (125, 255, 70), (3, 3, BLOCK - 6, BLOCK - 6))
        pygame.draw.rect(cube, (20, 20, 20), (13, 13, BLOCK - 26, BLOCK - 26))
        pygame.draw.rect(cube, (70, 230, 255), (16, 16, BLOCK - 32, BLOCK - 32))
        pygame.draw.rect(cube, (20, 20, 20), (9, 9, 7, 7))
        pygame.draw.rect(cube, (20, 20, 20), (BLOCK - 16, 9, 7, 7))
        return cube

    # ---- coordinates ---------------------------------------------------
    @staticmethod
    def screen_x(world_x, camera_x):
        return round((world_x - camera_x) * BLOCK)

    @staticmethod
    def screen_y(world_y):
        return round(GROUND_Y - world_y * BLOCK)

    # ---- world ---------------------------------------------------------
    def background(self, screen, color, camera_x, pulse):
        screen.fill(brighten(color, 0.08 * pulse))
        light = brighten(color, 0.18)
        offset = camera_x * BLOCK * 0.25
        for x, y, size in self.squares:
            sx = (x - offset) % 1920 - 480
            pygame.draw.rect(screen, light, (sx, y, size, size), 3)
        screen.blit(self.shade, (0, 0))

    def ground(self, screen, color, camera_x):
        ground = darken(color, 0.45)
        pygame.draw.rect(screen, ground, (0, GROUND_Y, SIZE[0], SIZE[1] - GROUND_Y))
        tile = BLOCK * 2
        start = -((camera_x * BLOCK) % tile)
        line = darken(color, 0.25)
        x = start
        while x < SIZE[0]:
            pygame.draw.rect(screen, line, (x, GROUND_Y + 4, tile, SIZE[1] - GROUND_Y), 2)
            x += tile
        pygame.draw.line(screen, brighten(color, 0.75), (0, GROUND_Y), (SIZE[0], GROUND_Y), 3)

    def level(self, screen, level, columns, camera_x, color, now, used_orbs):
        first = int(camera_x) - 1
        last = first + SIZE[0] // BLOCK + 3
        edge = brighten(color, 0.55)
        for column in range(first, last):
            for kind, row in columns.get(column, ()):
                sx = self.screen_x(column, camera_x)
                sy = self.screen_y(row + 1)
                if kind == "B":
                    pygame.draw.rect(screen, (8, 8, 16), (sx, sy, BLOCK, BLOCK))
                    pygame.draw.rect(screen, edge, (sx, sy, BLOCK, BLOCK), 2)
                    pygame.draw.rect(screen, darken(edge, 0.55), (sx + 8, sy + 8, BLOCK - 16, BLOCK - 16), 1)
                elif kind in "^v":
                    if kind == "^":
                        points = [(sx + 2, sy + BLOCK), (sx + BLOCK // 2, sy + 4), (sx + BLOCK - 2, sy + BLOCK)]
                    else:
                        points = [(sx + 2, sy), (sx + BLOCK // 2, sy + BLOCK - 4), (sx + BLOCK - 2, sy)]
                    pygame.draw.polygon(screen, (6, 6, 10), points)
                    pygame.draw.polygon(screen, WHITE, points, 2)
                elif kind == "P":
                    glow = 0.5 + 0.5 * math.sin(now * 10)
                    pad = pygame.Rect(sx + 4, sy + BLOCK - 12, BLOCK - 8, 12)
                    pygame.draw.ellipse(screen, brighten((255, 200, 0), 0.4 * glow), pad)
                    pygame.draw.ellipse(screen, (120, 80, 0), pad, 2)
                elif kind == "O":
                    center = (sx + BLOCK // 2, sy + BLOCK // 2)
                    if (column, row) in used_orbs:
                        pygame.draw.circle(screen, (110, 100, 60), center, 13, 3)
                    else:
                        ring = 20 + 4 * math.sin(now * 8)
                        pygame.draw.circle(screen, (255, 225, 40), center, 14)
                        pygame.draw.circle(screen, (255, 255, 200), center, 7)
                        pygame.draw.circle(screen, (255, 240, 120), center, int(ring), 2)

    def finish_line(self, screen, level_width, camera_x, now):
        sx = self.screen_x(level_width, camera_x)
        if sx > SIZE[0] + 10:
            return
        for i in range(6):
            shade = 120 + int(120 * (0.5 + 0.5 * math.sin(now * 6 + i)))
            pygame.draw.line(screen, (shade, 255, shade), (sx + i * 8, 0), (sx + i * 8, GROUND_Y), 3)

    def attempt_label(self, screen, attempt, start_x, camera_x):
        sx = self.screen_x(start_x + 2.5, camera_x)
        if sx < -400:
            return
        text = self.font_big.render(f"Attempt {attempt}", True, WHITE)
        shadow = self.font_big.render(f"Attempt {attempt}", True, (0, 0, 0))
        screen.blit(shadow, (sx + 3, 153))
        screen.blit(text, (sx, 150))

    def player(self, screen, player, camera_x):
        image = pygame.transform.rotate(self.cube, player.angle)
        cx = self.screen_x(player.x + 0.5, camera_x)
        cy = self.screen_y(player.y + 0.5)
        screen.blit(image, image.get_rect(center=(cx, cy)))

    def particles(self, screen, particles, camera_x):
        for p in particles:
            alpha = max(0.0, p["life"] / p["start"])
            size = max(1, int(p["size"] * (0.4 + 0.6 * alpha)))
            color = mix((0, 0, 0), p["color"], alpha)
            pygame.draw.rect(screen, color, (self.screen_x(p["x"], camera_x) - size // 2,
                                             self.screen_y(p["y"]) - size // 2, size, size))

    def death_ring(self, screen, player, camera_x, age):
        if age > 0.5:
            return
        cx = self.screen_x(player.x + 0.5, camera_x)
        cy = self.screen_y(player.y + 0.5)
        pygame.draw.circle(screen, WHITE, (cx, cy), int(20 + age * 260), max(1, int(8 - age * 14)))

    # ---- HUD -----------------------------------------------------------
    def hud(self, screen, theme, progress, best, practice, voice_hint, checkpoints, camera_x):
        bar = pygame.Rect(280, 18, 400, 14)
        pygame.draw.rect(screen, (0, 0, 0), bar.inflate(6, 6))
        pygame.draw.rect(screen, (40, 40, 60), bar)
        fill = bar.copy()
        fill.width = int(bar.width * max(0.0, min(1.0, progress)))
        pygame.draw.rect(screen, GREEN if not practice else CYAN, fill)
        theme.text(screen, f"{int(progress * 100)}%", (bar.right + 14, 17), WHITE, 2)
        theme.text(screen, f"BEST {best}%", (24, 18), MUTED, 1)
        if practice:
            theme.text(screen, "PRACTICE / F7 OFF", (24, 34), CYAN, 1)
            for x in checkpoints:
                sx = self.screen_x(x + 0.5, camera_x)
                if -20 < sx < SIZE[0] + 20:
                    pygame.draw.polygon(screen, GREEN, [(sx, GROUND_Y - 30), (sx + 8, GROUND_Y - 20),
                                                        (sx, GROUND_Y - 10), (sx - 8, GROUND_Y - 20)])
        theme.text(screen, voice_hint, (24, SIZE[1] - 28), WHITE, 1)
        theme.text(screen, "F5 PAUSE / F7 PRACTICE", (SIZE[0] - 24, SIZE[1] - 28), MUTED, 1, right=True)


def spawn_burst(particles, x, y, count, color, speed, life, size, rng):
    for _ in range(count):
        angle = rng.uniform(0, 2 * math.pi)
        s = rng.uniform(0.3, 1.0) * speed
        particles.append({"x": x, "y": y, "vx": math.cos(angle) * s, "vy": math.sin(angle) * s,
                          "life": life, "start": life, "color": color, "size": size})


def update_particles(particles, dt):
    for p in particles:
        p["x"] += p["vx"] * dt
        p["y"] += p["vy"] * dt
        p["vy"] -= 6 * dt
        p["life"] -= dt
    particles[:] = [p for p in particles if p["life"] > 0]
