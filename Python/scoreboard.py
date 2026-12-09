"""Encode the active game's seven-segment display update."""

SCORE_HEADERS = (0xC1, 0xC2, 0xC4)
BLANK_SCORE = b"\xC0"
MAX_SCORE = 99_999_999


def score_packet(game_number, value=0):
    if game_number is None:
        return BLANK_SCORE

    value = min(MAX_SCORE, max(0, int(value)))
    # The padded decimal text contains only digits, so bytes.fromhex packs
    # each pair as BCD. For example, 100 is sent as 00 00 01 00.
    return bytes((SCORE_HEADERS[game_number],)) + bytes.fromhex(f"{value:08d}")
