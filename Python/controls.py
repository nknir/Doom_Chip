"""Which bits in the FPGA byte represent each button."""

UP = 8
DOWN = 16
LEFT = 32
RIGHT = 64
CENTER = 128


def selected_game(value):
    # If several game switches are on, the lowest switch number wins.
    if value & 1:
        return 0
    if value & 2:
        return 1
    if value & 4:
        return 2
    return None
