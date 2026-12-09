"""Apply the board buttons to Doom movement."""
import math
import pygame
from controls import UP, DOWN, LEFT, RIGHT
from .settings import PLAYER_SPEED, PLAYER_ROT_SPEED

def apply_controller(game, buttons):
    player = game.player
    elapsed = game.delta_time
    turn = bool(buttons & RIGHT) - bool(buttons & LEFT)
    player.angle = (player.angle + turn * PLAYER_ROT_SPEED * elapsed) % math.tau

    keys = pygame.key.get_pressed()
    # The game already handles W and S in Player.movement().
    forward = bool(buttons & UP) and not keys[pygame.K_w]
    backward = bool(buttons & DOWN) and not keys[pygame.K_s]
    distance = (forward - backward) * PLAYER_SPEED * elapsed
    if distance:
        player.check_wall_collision(
            math.cos(player.angle) * distance,
            math.sin(player.angle) * distance,
        )
