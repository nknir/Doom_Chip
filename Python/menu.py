"""Draw the three-game menu."""
import math
from time import monotonic
import pygame
from settings import GAME_NAMES, TETRIS_TARGET_SCORE
from graphics.colors import WHITE, MUTED, CYAN, PINK, GOLD, GREEN, PURPLE, ORANGE
from graphics.icons import draw_icon

def draw_menu(screen, theme, keyboard, connected, completed):
    width, height = screen.get_size()
    screen.blit(theme.background((width, height)), (0, 0))
    pygame.draw.rect(screen, (81, 53, 109), (20, 20, width - 40, height - 40), 2)
    theme.text(screen, "NO QUARTERS NEEDED", (46, 40), GOLD, 1)
    theme.text(screen, "PLAYER ONE / VOL. 01", (width - 46, 40), MUTED, 1, right=True)
    theme.text(screen, "RETRO MASHUP", (51, 84), PINK, 5)
    theme.text(screen, "RETRO MASHUP", (47, 80), CYAN, 5)
    theme.text(screen, "PICK A WORLD. CLEAR THE STAGE.", (48, 131), MUTED, 1)
    ready = [0, 1, 2]
    cleared = completed.count(True)
    theme.text(screen, f"{cleared:02}/{len(ready):02} CLEARED", (width - 48, 93), GREEN, 2, right=True)
    for index, slot in enumerate(ready):
        pygame.draw.rect(screen, GREEN if completed[slot] else (60, 51, 88), (width - 80 + index * 18, 124, 10, 6))

    blink = math.sin(monotonic() * 2) > -0.55
    pygame.draw.polygon(screen, GOLD if blink else (120, 89, 66), [(48, 172), (55, 176), (48, 180)])
    theme.text(screen, "SELECT YOUR GAME", (65, 173), GOLD, 1)
    theme.text(screen, "KEYBOARD MODE" if keyboard else "FPGA CONTROLLER", (width - 48, 173), MUTED, 1, right=True)

    colors = (ORANGE, CYAN, PURPLE)
    descriptions = ("ONE ARENA / ONE LAST STAND", "SAY JUMP. REACH THE END.", f"TETRIS / REACH {TETRIS_TARGET_SCORE} PTS")
    for slot in range(3):
        name = GAME_NAMES[slot]
        y = 201 + slot * 106
        color = GREEN if completed[slot] else colors[slot]
        rect = pygame.Rect(48, y, width - 96, 92)
        theme.frame(screen, rect, color)
        pygame.draw.rect(screen, color, (49, y + 2, 4, 88))
        theme.text(screen, f"0{slot + 1}", (67, y + 37), color, 2)
        pygame.draw.rect(screen, (12, 11, 28), (123, y + 12, 108, 68))
        draw_icon(screen, slot, 148, y + 23)
        theme.text(screen, name, (255, y + 21), WHITE, 3)
        theme.text(screen, descriptions[slot], (256, y + 59), MUTED, 1)
        key = f"F{slot + 1}" if keyboard else f"SW{slot}"
        pygame.draw.rect(screen, color, (width - 145, y + 18, 75, 27), 1)
        theme.text(screen, key, (width - 107, y + 25), color, 2, center=True)
        status = "CLEARED" if completed[slot] else "READY"
        theme.text(screen, status, (width - 107, y + 62), color, 1, center=True)

    if keyboard:
        status, light = "PRESS F1 / F2 / F3 TO START", CYAN
    elif connected:
        status, light = "CONTROLLER READY / SELECT SW0 / SW1 / SW2", GREEN
    else:
        status, light = "WAITING FOR CONTROLLER", GOLD
    pygame.draw.rect(screen, light, (49, 546, 6, 6))
    theme.text(screen, status, (67, 545), light, 1)
    pygame.draw.line(screen, (81, 53, 109), (48, 568), (width - 48, 568))
    hint = "F4 MENU / F6 RESET PROGRESS / ESC QUIT" if keyboard else "SWITCHES OFF: MENU / F6 RESET / ESC QUIT"
    theme.text(screen, hint, (48, 590), MUTED, 1)
    theme.text(screen, "PLAY. CLEAR. REPEAT.", (width - 48, 590), PINK, 1, right=True)
    theme.scanlines(screen)
    pygame.display.flip()
