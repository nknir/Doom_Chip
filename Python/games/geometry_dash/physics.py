"""Cube movement and collisions. No drawing here, so it can be tested alone.

Distances are in blocks (1 block = one square of the level) and time is in
seconds. y = 0 is the top of the ground and y grows upward.
"""
from dataclasses import dataclass, field
from math import hypot

GRAVITY = 80.0          # blocks / s^2
JUMP_SPEED = 18.8       # about 2.2 blocks high, 0.47 s in the air
PAD_SPEED = 28.0        # yellow pad: about 4.9 blocks high
ORB_SPEED = 18.8        # yellow orb: a fresh jump in mid-air
MAX_FALL = 30.0
STEP = 1 / 240          # physics step; drawing happens every 1/60 s
LAND_TOLERANCE = 0.25   # land on a block even if slightly below its top
CRASH_INSET = 0.22      # forgiving inner box for hitting block sides
HAZARD_INSET = 0.12     # forgiving box for spikes
JUMP_BUFFER = 0.12      # a press this early still jumps on landing
ROTATE_SPEED = 380.0    # degrees per second in the air


@dataclass
class Level:
    width: int
    height: int
    blocks: set = field(default_factory=set)     # (column, row)
    spikes: list = field(default_factory=list)   # (column, row, up)
    pads: list = field(default_factory=list)
    orbs: list = field(default_factory=list)

    def solid(self, column, row):
        return row < 0 or (column, row) in self.blocks


def load_level(text):
    rows = [line.rstrip("\n") for line in text.splitlines()
            if line.strip() and not line.startswith(";")]
    width = max(len(row) for row in rows)
    level = Level(width, len(rows))
    for index, line in enumerate(rows):
        row = len(rows) - 1 - index   # the last line sits on the ground
        for column, code in enumerate(line):
            if code == "B":
                level.blocks.add((column, row))
            elif code == "^":
                level.spikes.append((column, row, True))
            elif code == "v":
                level.spikes.append((column, row, False))
            elif code == "P":
                level.pads.append((column, row))
            elif code == "O":
                level.orbs.append((column, row))
    return level


def overlaps(a, b):
    return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]


class Player:
    def __init__(self, x=0.0, y=0.0):
        self.x, self.y = x, y
        self.vy = 0.0
        self.grounded = True
        self.angle = 0.0
        self.dead = False
        self.used_orbs = set()
        self.buffer = 0.0          # time left on a buffered press
        self.just_jumped = False   # for sound and particles
        self.just_landed = False

    def snapshot(self):
        return (self.x, self.y, self.vy, self.grounded, self.angle, frozenset(self.used_orbs))

    def restore(self, snap):
        self.x, self.y, self.vy, self.grounded, self.angle, used = snap
        self.used_orbs = set(used)
        self.dead = False
        self.buffer = 0.0

    def step(self, level, speed, held, pressed):
        """Advance one physics step. held: jump is down; pressed: new press."""
        if self.dead:
            return
        self.just_jumped = self.just_landed = False
        if pressed:
            self.buffer = JUMP_BUFFER
        want = held or self.buffer > 0
        self.buffer = max(0.0, self.buffer - STEP)

        # Orbs: a press while touching one gives a new jump in the air.
        if self.buffer > 0:
            cx, cy = self.x + 0.5, self.y + 0.5
            for orb in level.orbs:
                if orb not in self.used_orbs and hypot(cx - orb[0] - 0.5, cy - orb[1] - 0.5) < 1.3:
                    self.used_orbs.add(orb)
                    self.vy = ORB_SPEED
                    self.grounded = False
                    self.buffer = 0.0
                    self.just_jumped = True
                    break

        if self.grounded and want:
            self.vy = JUMP_SPEED
            self.grounded = False
            self.buffer = 0.0
            self.just_jumped = True

        prev_bottom, prev_top = self.y, self.y + 1
        self.x += speed * STEP
        self.vy = max(self.vy - GRAVITY * STEP, -MAX_FALL)
        self.y += self.vy * STEP
        was_grounded = self.grounded
        self.grounded = False

        if self.y <= 0:
            self.y, self.vy, self.grounded = 0.0, 0.0, True

        box = (self.x, self.y, 1.0, 1.0)
        inner = (self.x + CRASH_INSET, self.y + CRASH_INSET, 1 - 2 * CRASH_INSET, 1 - 2 * CRASH_INSET)
        left, right = int(self.x) - 1, int(self.x + 1) + 1
        bottom, top = int(self.y) - 1, int(self.y + 1) + 1
        for column in range(left, right + 1):
            for row in range(max(0, bottom), top + 1):
                if (column, row) not in level.blocks:
                    continue
                block = (column, row, 1.0, 1.0)
                if not overlaps(box, block):
                    continue
                if self.vy <= 0 and prev_bottom >= row + 1 - LAND_TOLERANCE:
                    self.y, self.vy, self.grounded = row + 1.0, 0.0, True
                    box = (self.x, self.y, 1.0, 1.0)
                    inner = (self.x + CRASH_INSET, self.y + CRASH_INSET, 1 - 2 * CRASH_INSET, 1 - 2 * CRASH_INSET)
                elif overlaps(inner, block):
                    self.dead = True
                    return

        hazard = (self.x + HAZARD_INSET, self.y + HAZARD_INSET, 1 - 2 * HAZARD_INSET, 1 - 2 * HAZARD_INSET)
        for column, row, up in level.spikes:
            if abs(column - self.x) > 2:
                continue
            spike = (column + 0.35, row, 0.3, 0.45) if up else (column + 0.35, row + 0.55, 0.3, 0.45)
            if overlaps(hazard, spike):
                self.dead = True
                return

        for column, row in level.pads:
            if abs(column - self.x) > 2:
                continue
            if self.vy <= 0 and overlaps(box, (column + 0.1, row, 0.8, 0.3)):
                self.vy = PAD_SPEED
                self.grounded = False
                self.just_jumped = True

        if self.grounded:
            if not was_grounded:
                self.just_landed = True
            self.angle = round(self.angle / 90) * 90 % 360
        else:
            self.angle = (self.angle - ROTATE_SPEED * STEP) % 360
