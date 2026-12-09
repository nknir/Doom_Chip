"""The seven Tetris shapes and one falling piece."""
SHAPES = {
    "I": ((0, 1), (1, 1), (2, 1), (3, 1)),
    "O": ((1, 0), (2, 0), (1, 1), (2, 1)),
    "T": ((1, 0), (0, 1), (1, 1), (2, 1)),
    "S": ((1, 0), (2, 0), (0, 1), (1, 1)),
    "Z": ((0, 0), (1, 0), (1, 1), (2, 1)),
    "J": ((0, 0), (0, 1), (1, 1), (2, 1)),
    "L": ((2, 0), (0, 1), (1, 1), (2, 1)),
}


def shape_cells(kind, rotation=0):
    cells = SHAPES[kind]
    if kind == "O":
        return cells
    size = 3
    if kind == "I":
        size = 4
    for turn in range(rotation % 4):
        rotated = []
        for x, y in cells:
            rotated.append((size - 1 - y, x))
        cells = rotated
    return cells


class Piece:
    def __init__(self, kind, x=3, y=-1, rotation=0):
        self.kind = kind
        self.x = x
        self.y = y
        self.rotation = rotation

    def cells(self):
        result = []
        for x, y in shape_cells(self.kind, self.rotation):
            result.append((self.x + x, self.y + y))
        return result
