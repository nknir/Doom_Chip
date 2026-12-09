"""Jump input from the FPGA (buttons or a loud sound) and the keyboard."""
import pygame
from controls import UP, CENTER

JUMP_KEYS = (pygame.K_SPACE, pygame.K_UP, pygame.K_w)


class JumpInput:
    def __init__(self):
        self.previous = False

    def read(self, events, buttons, action_pressed):
        """Return (held, pressed). The FPGA sends a sound jump as UP."""
        keys = pygame.key.get_pressed()
        held = (
            bool(buttons & (UP | CENTER))
            or any(keys[key] for key in JUMP_KEYS)
            or pygame.mouse.get_pressed()[0]
        )
        pressed = (held and not self.previous) or action_pressed
        for event in events:
            if event.type == pygame.KEYDOWN and event.key in JUMP_KEYS:
                pressed = True
            if event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                pressed = True
        self.previous = held
        return held, pressed
