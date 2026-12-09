"""The main loop: read input, choose a game, update it, and draw."""
import pygame
from controller import Controller
from game_select import start_game
from graphics.style import RetroStyle
from menu import draw_menu
from progress import mark_complete, clear_progress
from settings import MENU_SIZE, FPS


def run_arcade(keyboard_mode=False):
    controller = None
    game = None
    selected = None
    completed = [False, False, False]
    running = True

    pygame.display.init()
    pygame.font.init()
    screen = pygame.display.set_mode(MENU_SIZE)
    pygame.display.set_caption("Retro Mashup")
    style = RetroStyle()
    clock = pygame.time.Clock()

    try:
        if not keyboard_mode:
            controller = Controller()

        while running:
            events = pygame.event.get()
            requested = selected
            buttons = 0
            action_pressed = False

            for event in events:
                if event.type == pygame.QUIT:
                    running = False
                if event.type == pygame.KEYDOWN:
                    if event.key == pygame.K_ESCAPE:
                        running = False
                    if event.key == pygame.K_F6:
                        clear_progress(completed, controller)
                    if keyboard_mode:
                        if event.key == pygame.K_F1:
                            requested = 0
                        elif event.key == pygame.K_F2:
                            requested = 1
                        elif event.key == pygame.K_F3:
                            requested = 2
                        elif event.key == pygame.K_F4:
                            requested = None

            if not running:
                break
            if controller is not None:
                requested, buttons, action_pressed = controller.read()

            if requested != selected:
                if game is not None:
                    game.close()
                game = None
                selected = requested
                game = start_game(selected)
                events = []
                action_pressed = False
                if game is None:
                    screen = pygame.display.set_mode(MENU_SIZE)
                    pygame.display.set_caption("Retro Mashup")

            if game is None:
                connected = False
                if controller is not None:
                    connected = controller.received
                draw_menu(screen, style, keyboard_mode, connected, completed)
            else:
                if game.run_frame(events, buttons, action_pressed):
                    mark_complete(completed, selected, controller)
            if controller is not None:
                if game is None:
                    controller.publish_score(None)
                else:
                    controller.publish_score(selected, game.scoreboard_value)

            clock.tick(FPS)
    finally:
        if game is not None:
            game.close()
        if controller is not None:
            controller.close()
        pygame.quit()
