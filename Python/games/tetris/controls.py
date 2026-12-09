"""Read the Tetris buttons and move the current piece."""
import pygame
from controls import UP, DOWN, LEFT, RIGHT, CENTER


def key_pressed(events, key):
    for event in events:
        if event.type == pygame.KEYDOWN and event.key == key:
            return True
    return False


def read_controls(events, buttons, action_pressed, previous_buttons, armed):
    pressed = 0
    if armed:
        pressed = buttons & ~previous_buttons
    keys = pygame.key.get_pressed()
    return {
        "left": bool(buttons & LEFT) or keys[pygame.K_LEFT],
        "right": bool(buttons & RIGHT) or keys[pygame.K_RIGHT],
        "rotate": bool(pressed & UP) or key_pressed(events, pygame.K_UP) or key_pressed(events, pygame.K_x),
        "reverse": key_pressed(events, pygame.K_z),
        "soft_drop": bool(buttons & DOWN) or keys[pygame.K_DOWN],
        "hard_drop": (armed and (bool(pressed & CENTER) or action_pressed)) or key_pressed(events, pygame.K_SPACE),
        "pause": key_pressed(events, pygame.K_F5),
    }


def move_piece(scene, controls, now):
    direction = 0
    if controls["left"] and not controls["right"]:
        direction = -1
    elif controls["right"] and not controls["left"]:
        direction = 1

    if direction != scene.move_direction:
        scene.move_direction = direction
        if direction != 0:
            scene.game.move(direction, 0)
        scene.repeat_at = now + 0.17
    elif direction != 0 and now >= scene.repeat_at:
        scene.game.move(direction, 0)
        scene.repeat_at = now + 0.075

    if controls["rotate"]:
        scene.game.rotate()
    if controls["reverse"]:
        scene.game.rotate(-1)
    if controls["hard_drop"]:
        scene.game.hard_drop()
        scene.fall_elapsed = 0
