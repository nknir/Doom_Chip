"""Draw a plain Tetris board, score, and next piece."""
import pygame
from .pieces import shape_cells

CELL = 26
BOARD_X, BOARD_Y = 28, 72
COLORS = {
    "I": (85, 220, 235), "O": (245, 215, 85), "T": (170, 115, 235),
    "S": (100, 220, 130), "Z": (240, 100, 125),
    "J": (100, 150, 235), "L": (245, 165, 80),
}


def draw_block(screen, kind, x, y, size=CELL, outline=False):
    rect = pygame.Rect(x + 1, y + 1, size - 2, size - 2)
    if outline:
        pygame.draw.rect(screen, COLORS[kind], rect, 1)
    else:
        pygame.draw.rect(screen, COLORS[kind], rect)
        pygame.draw.rect(screen, (230, 235, 245), rect, 1)


def draw_game(screen, game, font, heading):
    screen.fill((14, 17, 27))
    screen.blit(heading.render("TETRIS", True, (110, 240, 160)), (28, 16))
    screen.blit(font.render("Goal: " + str(game.target), True, (210, 220, 235)), (330, 26))

    for row in range(20):
        for column in range(10):
            x = BOARD_X + column * CELL
            y = BOARD_Y + row * CELL
            pygame.draw.rect(screen, (35, 40, 53), (x, y, CELL, CELL), 1)
            kind = game.board[row][column]
            if kind is not None:
                draw_block(screen, kind, x, y)

    if game.active is not None and not game.lost:
        ghost = game.ghost()
        for x, y in ghost.cells():
            if y >= 0:
                draw_block(screen, ghost.kind, BOARD_X + x * CELL, BOARD_Y + y * CELL, outline=True)
        for x, y in game.active.cells():
            if y >= 0:
                draw_block(screen, game.active.kind, BOARD_X + x * CELL, BOARD_Y + y * CELL)

    labels = ["Score: " + str(game.score), "Lines: " + str(game.lines), "Next:"]
    for index in range(len(labels)):
        screen.blit(font.render(labels[index], True, (230, 235, 245)), (330, 94 + index * 42))
    for x, y in shape_cells(game.next_kind):
        draw_block(screen, game.next_kind, 338 + x * 24, 224 + y * 24, 24)

    hints = ["Left / Right: move", "Up: rotate", "Down: soft drop", "Center / Space:", "hard drop", "F5: pause", "", "SW2 off: leave", "F4: keyboard menu"]
    for index in range(len(hints)):
        screen.blit(font.render(hints[index], True, (165, 180, 200)), (330, 330 + index * 25))


def draw_message(screen, title, subtitle, font, heading):
    panel = pygame.Rect(25, 235, 550, 150)
    pygame.draw.rect(screen, (20, 26, 39), panel)
    pygame.draw.rect(screen, (110, 240, 160), panel, 2)
    title_image = heading.render(title, True, (110, 240, 160))
    body_image = font.render(subtitle, True, (230, 235, 245))
    screen.blit(title_image, (300 - title_image.get_width() // 2, 260))
    screen.blit(body_image, (300 - body_image.get_width() // 2, 327))
