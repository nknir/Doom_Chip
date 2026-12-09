"""Start, update, and close Geometry Dash."""
import random
from time import monotonic
import pygame
from graphics.style import RetroStyle
from graphics.colors import CYAN, GREEN, GOLD
from settings import GD_SPEED, GD_MUSIC, GD_MUSIC_VOLUME
from .files import asset_path
from .physics import Player, load_level, STEP
from .controls import JumpInput
from .draw import Painter, SIZE, PLAYER_COLUMN, level_color, spawn_burst, update_particles
from .sounds import Sounds, BEAT

RESTART_DELAY = 0.9
CHECKPOINT_EVERY = 2.0     # seconds between practice checkpoints


class GeometryDashGame:
    def __init__(self, voice_hint=True):
        pygame.display.init()
        pygame.font.init()
        self.screen = pygame.display.set_mode(SIZE)
        pygame.display.set_caption("Retro Mashup - Geometry Dash")
        pygame.event.set_grab(False)
        pygame.mouse.set_visible(True)
        self.theme = RetroStyle()
        self.painter = Painter()
        with open(asset_path("levels/level1.txt")) as file:
            self.level = load_level(file.read())
        self.columns = {}
        for column, row in self.level.blocks:
            self.columns.setdefault(column, []).append(("B", row))
        for column, row, up in self.level.spikes:
            self.columns.setdefault(column, []).append(("^" if up else "v", row))
        for column, row in self.level.pads:
            self.columns.setdefault(column, []).append(("P", row))
        for column, row in self.level.orbs:
            self.columns.setdefault(column, []).append(("O", row))
        self.sounds = Sounds(GD_MUSIC, GD_MUSIC_VOLUME)
        self.input = JumpInput()
        self.rng = random.Random()
        self.voice_hint = "CLAP / SPACE / UP / CLICK" if voice_hint else "SPACE / UP / CLICK"
        self.attempt = 0
        self.best = 0
        self.practice = False
        self.paused = False
        self.completed = False
        self.reported = False
        self.music_started = False
        self.start_attempt()

    @property
    def scoreboard_value(self):
        return self.attempt

    # ---- attempts and checkpoints --------------------------------------
    def start_attempt(self, keep_checkpoints=False):
        self.attempt += 1
        self.player = Player(0.0, 0.0)
        self.camera_x = self.player.x - PLAYER_COLUMN
        self.particles = []
        self.dead_at = None
        self.time = 0.0
        self.accumulator = 0.0
        self.last_frame = monotonic()
        if not keep_checkpoints:
            self.checkpoints = []
            self.music_started = self.sounds.start_music()
            self.music_clock = monotonic()
        self.theme.reset_message()

    def respawn(self):
        if self.practice and self.checkpoints:
            snap, when = self.checkpoints[-1]
            self.player.restore(snap)
            self.time = when
            self.dead_at = None
            self.particles = []
            self.attempt += 1
            self.last_frame = monotonic()
        else:
            self.start_attempt()

    def maybe_checkpoint(self):
        if not self.practice or not self.player.grounded:
            return
        if self.checkpoints and self.time - self.checkpoints[-1][1] < CHECKPOINT_EVERY:
            return
        # Do not save right in front of a spike or a wall at the cube's height.
        x, height = int(self.player.x), round(self.player.y)
        for column in range(x + 1, x + 4):
            for kind, row in self.columns.get(column, ()):
                if kind in "^v" or (kind == "B" and row == height):
                    return
        self.checkpoints.append((self.player.snapshot(), self.time))

    # ---- main frame ----------------------------------------------------
    def run_frame(self, events, buttons, action_pressed):
        now = monotonic()
        dt = min(0.05, max(0.0, now - self.last_frame))
        self.last_frame = now
        for event in events:
            if event.type == pygame.KEYDOWN:
                if event.key == pygame.K_F5 and not self.completed:
                    self.paused = not self.paused
                    if self.paused:
                        pygame.mixer.pause()
                    else:
                        pygame.mixer.unpause()
                if event.key == pygame.K_F7 and not self.completed:
                    self.practice = not self.practice
                    self.start_attempt()
        held, pressed = self.input.read(events, buttons, action_pressed)

        if not self.music_started:
            self.music_started = self.sounds.start_music()
            self.music_clock = monotonic()

        if self.completed:
            self.draw(now)
            self.finish_message()
            pygame.display.flip()
            return False
        if self.paused:
            self.draw(now)
            self.theme.draw_message(self.screen, "PAUSED", "F5 to continue",
                                    "GEOMETRY DASH / STAGE 01", CYAN)
            pygame.display.flip()
            return False

        if self.dead_at is None:
            self.accumulator += dt
            first = True
            while self.accumulator >= STEP:
                self.accumulator -= STEP
                self.player.step(self.level, GD_SPEED, held, pressed and first)
                first = False
                self.time += STEP
                if self.player.just_jumped:
                    spawn_burst(self.particles, self.player.x + 0.5, self.player.y, 6,
                                (200, 255, 200), 3, 0.3, 6, self.rng)
                if self.player.dead:
                    self.die(now)
                    break
                if self.player.x >= self.level.width:
                    self.finish()
                    break
            if self.dead_at is None and not self.completed:
                self.maybe_checkpoint()
                if self.player.grounded and self.rng.random() < 0.6:
                    self.particles.append({"x": self.player.x, "y": self.player.y + 0.05,
                                           "vx": -self.rng.uniform(1, 3), "vy": self.rng.uniform(0.2, 1.5),
                                           "life": 0.35, "start": 0.35,
                                           "color": (230, 255, 230), "size": 5})
        elif now - self.dead_at >= RESTART_DELAY:
            self.respawn()

        update_particles(self.particles, dt)
        self.camera_x = self.player.x - PLAYER_COLUMN
        progress = min(1.0, self.player.x / self.level.width)
        if not self.practice:
            self.best = max(self.best, int(progress * 100))
        self.draw(now)
        if self.completed:
            self.finish_message()
        pygame.display.flip()
        if self.completed and not self.practice and not self.reported:
            self.reported = True
            return True
        return False

    def die(self, now):
        self.dead_at = now
        self.sounds.play_death()
        spawn_burst(self.particles, self.player.x + 0.5, self.player.y + 0.5, 40,
                    (130, 255, 90), 9, 0.6, 9, self.rng)
        spawn_burst(self.particles, self.player.x + 0.5, self.player.y + 0.5, 20,
                    (90, 230, 255), 6, 0.5, 6, self.rng)
        if not self.practice:
            self.sounds.stop_music()

    def finish(self):
        self.completed = True
        self.sounds.stop_music()
        self.sounds.play_win()
        if not self.practice:
            self.best = 100

    def finish_message(self):
        if self.practice:
            self.theme.draw_message(self.screen, "PRACTICE CLEAR!",
                                    "Press F7 to turn practice off and clear it for real",
                                    "GEOMETRY DASH / STAGE 01", CYAN)
        else:
            self.theme.draw_message(self.screen, "LEVEL COMPLETE!",
                                    f"{self.attempt} attempt{'s' if self.attempt != 1 else ''} / SW1 off to leave / F4 keyboard menu",
                                    "GEOMETRY DASH / STAGE 01", GREEN)

    # ---- drawing ---------------------------------------------------------
    def draw(self, now):
        progress = min(1.0, self.player.x / self.level.width)
        color = level_color(progress)
        beat_phase = ((now - self.music_clock) / BEAT) % 1.0 if self.music_started else 1.0
        pulse = max(0.0, 1.0 - beat_phase * 4)
        p = self.painter
        p.background(self.screen, color, self.camera_x, pulse)
        p.level(self.screen, self.level, self.columns, self.camera_x, color, now, self.player.used_orbs)
        p.finish_line(self.screen, self.level.width, self.camera_x, now)
        p.ground(self.screen, color, self.camera_x)
        p.attempt_label(self.screen, self.attempt, 0.0, self.camera_x)
        p.particles(self.screen, self.particles, self.camera_x)
        if self.dead_at is None:
            p.player(self.screen, self.player, self.camera_x)
        else:
            p.death_ring(self.screen, self.player, self.camera_x, now - self.dead_at)
        p.hud(self.screen, self.theme, progress, self.best, self.practice, self.voice_hint,
              [snap[0][0] for snap in self.checkpoints], self.camera_x)

    def close(self):
        self.sounds.stop_music()
        pygame.mixer.stop()
        pygame.event.set_grab(False)
        pygame.mouse.set_visible(True)
