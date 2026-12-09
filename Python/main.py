"""Start here. The other files do the work."""
import sys
from serial import SerialException
from arcade import run_arcade


if __name__ == "__main__":
    keyboard_mode = "--keyboard" in sys.argv
    try:
        run_arcade(keyboard_mode)
    except SerialException as error:
        print("Check COM_PORT in settings.py and close other serial programs.")
        print(error)
        sys.exit(1)
