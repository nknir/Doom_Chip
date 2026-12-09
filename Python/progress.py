"""Remember completed games and send the LED commands."""

COMPLETE_BYTES = [0xA1, 0xA2, 0xA4]
CLEAR_BYTE = 0xB0


def mark_complete(completed, game_number, controller):
    if completed[game_number]:
        return
    if controller is not None:
        controller.send(COMPLETE_BYTES[game_number])
    completed[game_number] = True


def clear_progress(completed, controller):
    if controller is not None:
        controller.send(CLEAR_BYTE)
    for game_number in range(3):
        completed[game_number] = False
