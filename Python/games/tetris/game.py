"""Start Tetris, run one frame, and report when the score goal is reached."""
from time import monotonic
import pygame
from settings import TETRIS_TARGET_SCORE
from .board import TetrisBoard
from .controls import read_controls, move_piece
from .draw import draw_game, draw_message


class TetrisGame:
    def __init__(self):
        pygame.display.init()
        pygame.font.init()
        self.screen = pygame.display.set_mode((600, 640))
        pygame.display.set_caption("Retro Mashup - Tetris")
        pygame.event.set_grab(False)
        pygame.mouse.set_visible(True)
        self.font = pygame.font.Font(None, 26)
        self.heading = pygame.font.Font(None, 44)
        self.reset()

    def reset(self):
        self.game = TetrisBoard(TETRIS_TARGET_SCORE)
        self.paused = False
        self.reported = False
        self.lost_at = None
        self.last_frame = monotonic()
        self.fall_elapsed = 0
        self.move_direction = 0
        self.repeat_at = 0
        self.previous_buttons = 0
        self.input_armed = False

    @property
    def scoreboard_value(self):
        return self.game.score

    def run_frame(self, events, buttons, action_pressed):
        now = monotonic()
        elapsed = min(0.1, max(0, now - self.last_frame))
        self.last_frame = now
        controls = read_controls(events, buttons, action_pressed, self.previous_buttons, self.input_armed)
        self.previous_buttons = buttons
        self.input_armed = True
        if controls["pause"]:
            self.paused = not self.paused

        if self.game.lost:
            if self.lost_at is None:
                self.lost_at = now
            self.draw()
            self.message("GAME OVER", "Starting again...")
            pygame.display.flip()
            if now - self.lost_at >= 1.2:
                self.reset()
            return False

        if self.paused and not self.game.won:
            self.draw()
            self.message("PAUSED", "Press F5 to continue")
            pygame.display.flip()
            return False

        if not self.game.won:
            move_piece(self, controls, now)
            if not controls["hard_drop"]:
                interval = max(0.12, 0.65 - self.game.lines * 0.025)
                if controls["soft_drop"]:
                    interval = 0.045
                self.fall_elapsed += elapsed
                while self.fall_elapsed >= interval and not self.game.won and not self.game.lost:
                    self.fall_elapsed -= interval
                    if not self.game.step_down():
                        self.fall_elapsed = 0
                        break
        self.draw()
        if self.game.won:
            self.message("TARGET REACHED!", "SW2 off / F4 in keyboard mode")
        pygame.display.flip()
        if self.game.won and not self.reported:
            self.reported = True
            return True
        return False

    def draw(self):
        draw_game(self.screen, self.game, self.font, self.heading)

    def message(self, title, subtitle):
        draw_message(self.screen, title, subtitle, self.font, self.heading)

    def close(self):
        pygame.event.set_grab(False)
        pygame.mouse.set_visible(True)
