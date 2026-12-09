"""Create the game selected by a switch or function key."""


def start_game(game_number):
    if game_number == 0:
        from games.doom.game import DoomGame
        return DoomGame()
    if game_number == 1:
        from games.geometry_dash.game import GeometryDashGame
        return GeometryDashGame()
    if game_number == 2:
        from games.tetris.game import TetrisGame
        return TetrisGame()
    return None
