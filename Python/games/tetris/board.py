"""Tetris movement, row clearing, scoring, and game over."""
import random
from settings import TETRIS_TARGET_SCORE
from .pieces import Piece, SHAPES

WIDTH = 10
HEIGHT = 20
LINE_SCORES = (0, 100, 300, 500, 800)


class TetrisBoard:
    def __init__(self, target=TETRIS_TARGET_SCORE, seed=None):
        if not isinstance(target, int) or target <= 0:
            raise ValueError("TETRIS_TARGET_SCORE must be a positive integer in settings.py")
        self.target = target
        self.random = random.Random(seed)
        self.bag = []
        self.board = []
        for row in range(HEIGHT):
            self.board.append([None] * WIDTH)
        self.score = 0
        self.lines = 0
        self.last_clear = 0
        self.won = False
        self.lost = False
        self.active = None
        self.next_kind = self.take_piece()
        self.spawn()

    def take_piece(self):
        if not self.bag:
            self.bag = list(SHAPES)
            self.random.shuffle(self.bag)
        return self.bag.pop()

    def spawn(self):
        self.active = Piece(self.next_kind)
        self.next_kind = self.take_piece()
        if not self.fits(self.active):
            self.lost = True

    def fits(self, piece):
        for x, y in piece.cells():
            if x < 0 or x >= WIDTH or y >= HEIGHT:
                return False
            if y >= 0 and self.board[y][x] is not None:
                return False
        return True

    def move(self, dx, dy):
        if self.won or self.lost or self.active is None:
            return False
        active = self.active
        candidate = Piece(active.kind, active.x + dx, active.y + dy, active.rotation)
        if not self.fits(candidate):
            return False
        self.active = candidate
        return True

    def rotate(self, direction=1):
        if self.won or self.lost or self.active is None:
            return False
        active = self.active
        for dx, dy in ((0, 0), (-1, 0), (1, 0), (-2, 0), (2, 0), (0, -1), (0, -2)):
            candidate = Piece(active.kind, active.x + dx, active.y + dy, (active.rotation + direction) % 4)
            if self.fits(candidate):
                self.active = candidate
                return True
        return False

    def ghost(self):
        if self.active is None:
            return None
        active = self.active
        result = Piece(active.kind, active.x, active.y, active.rotation)
        while self.fits(Piece(result.kind, result.x, result.y + 1, result.rotation)):
            result.y += 1
        return result

    def step_down(self):
        if self.won or self.lost:
            return False
        if self.move(0, 1):
            return True
        self.lock()
        return False

    def hard_drop(self):
        if self.won or self.lost:
            return
        while self.move(0, 1):
            pass
        self.lock()

    def lock(self):
        if self.won or self.lost or self.active is None:
            return
        cells = self.active.cells()
        for x, y in cells:
            if y < 0:
                self.lost = True
                return
        for x, y in cells:
            self.board[y][x] = self.active.kind
        remaining = []
        for row in self.board:
            if None in row:
                remaining.append(row)
        self.last_clear = HEIGHT - len(remaining)
        self.board = []
        for row in range(self.last_clear):
            self.board.append([None] * WIDTH)
        self.board.extend(remaining)
        self.lines += self.last_clear
        self.score += LINE_SCORES[self.last_clear]
        self.active = None
        if self.score >= self.target:
            self.won = True
        else:
            self.spawn()
