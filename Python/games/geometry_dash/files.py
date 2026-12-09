"""Find this game's files, regardless of the working folder."""
from pathlib import Path

FOLDER = Path(__file__).resolve().parent


def asset_path(name):
    return str(FOLDER / name)
