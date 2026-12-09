"""Small pictures for the game menu."""
import pygame
from .colors import INK, WHITE, CYAN, PINK, GOLD, PURPLE, ORANGE, GREEN

def draw_icon(screen, slot, x, y):
    if slot == 0:
        rows = [
            "R............R", "RR..........RR", ".RR.RRRRRR.RR.", "..RRRRRRRRRR..",
            "..RRRRRRRRRR..", "..RYYRRRRYYR..", "..RYYRRRRYYR..", "..RRRRRRRRRR..",
            "...RR.WW.RR...", "...RRWWWWRR...", "....RRRRRR....", ".....RRRR.....",
        ]
        palette = {"R": ORANGE, "Y": GOLD, "W": WHITE}
    elif slot == 1:
        # Geometry Dash cube next to a spike.
        rows = [
            "..............", "GGGGGGGG......", "GKKKKKKG......", "GKCCCCKG......",
            "GKCKKCKG...W..", "GKCKKCKG...W..", "GKCCCCKG..WWW.", "GKKKKKKG..WWW.",
            "GGGGGGGG.WWWWW", "WWWWWWWWWWWWWW", "..............", "..............",
        ]
        palette = {"G": GREEN, "C": CYAN, "K": INK, "W": WHITE}
    else:
        for column, row, color in ((0, 3, CYAN), (1, 3, CYAN), (2, 3, CYAN), (3, 3, CYAN), (0, 2, GOLD), (1, 2, GOLD), (0, 1, GOLD), (1, 1, GOLD), (2, 2, PURPLE), (3, 2, PURPLE), (4, 2, PURPLE), (3, 1, PURPLE)):
            pygame.draw.rect(screen, color, (x + column * 12, y + row * 12, 10, 10))
        for column in range(2, 6):
            pygame.draw.rect(screen, PINK, (x + column * 10, y - 4, 8, 8))
        return
    for row, line in enumerate(rows):
        for column, code in enumerate(line):
            if code in palette:
                pygame.draw.rect(screen, palette[code], (x + column * 4, y + row * 4, 4, 4))
