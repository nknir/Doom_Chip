"""Start, update, and close the single Doom level."""
from time import monotonic
import pygame
from controls import CENTER
from graphics.style import RetroStyle
from .engine import Game
from .controls import apply_controller


class DoomGame:
    def __init__(self):
        self.game = Game()
        self.game.clock.tick()
        self.completed = False
        self.failure_started = None
        self.theme = RetroStyle()

    @property
    def scoreboard_value(self):
        return self.game.player.health

    def run_frame(self, events, buttons, fire_pressed):
        game = self.game
        if self.completed:
            self.theme.draw_message(game.screen, "LEVEL CLEAR!", "SW0 OFF TO LEAVE / F4 KEYBOARD MENU", "DOOM / ARENA COMPLETE")
            pygame.display.flip()
            return False
        if self.failure_started is not None:
            self.theme.draw_message(game.screen, "TRY AGAIN", "RESTARTING THE ARENA...", "DOOM / PLAYER ONE")
            pygame.display.flip()
            if monotonic() - self.failure_started >= 1.0:
                game.new_game()
                game.delta_time = 1
                game.clock.tick()
                self.failure_started = None
                self.theme.reset_message()
            return False
        self.theme.reset_message()
        game.global_trigger = False
        for event in events:
            if event.type == game.global_event:
                game.global_trigger = True
            game.player.single_fire_event(event)

        game.delta_time = min(50, max(1, game.delta_time))
        apply_controller(game, buttons)
        if fire_pressed:
            game.player.single_fire_event(pygame.event.Event(pygame.MOUSEBUTTONDOWN, button=1))
        game.update()
        game.draw()
        if game.failed:
            game.object_renderer.game_over()
            pygame.mixer.music.stop()
            self.failure_started = monotonic()
            self.theme.draw_message(game.screen, "TRY AGAIN", "RESTARTING THE ARENA...", "DOOM / PLAYER ONE")
        elif game.completed:
            game.object_renderer.win()
            pygame.mixer.music.stop()
            self.completed = True
            self.theme.draw_message(game.screen, "LEVEL CLEAR!", "SW0 OFF TO LEAVE / F4 KEYBOARD MENU", "DOOM / ARENA COMPLETE")
            pygame.display.set_caption("Doom complete - SW0 off to leave; F4 in keyboard mode")
        pygame.display.flip()
        # One completion event; later frames stay on the win screen.
        return self.completed

    def close(self):
        pygame.time.set_timer(self.game.global_event, 0)
        pygame.event.clear(self.game.global_event)
        pygame.mixer.music.stop()
        pygame.mixer.stop()
        pygame.event.set_grab(False)
        pygame.mouse.set_visible(True)
