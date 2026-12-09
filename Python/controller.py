"""Open the serial port, read controls, and send a reply."""
from time import monotonic
import serial
from settings import COM_PORT, BAUD_RATE, INPUT_TIMEOUT
from controls import CENTER, selected_game
from scoreboard import score_packet

SCORE_REFRESH = 0.25


class Controller:
    def __init__(self, port=COM_PORT):
        self.port = serial.Serial(port, BAUD_RATE, timeout=0, write_timeout=0.5)
        self.selected = None
        self.buttons = 0
        self.last_input = None
        self.received = False
        self.last_score_packet = None
        self.last_score_sent = 0

    def read(self):
        now = monotonic()
        if self.last_input is not None:
            if now - self.last_input > INPUT_TIMEOUT:
                self.buttons = 0

        action_pressed = False
        packets = self.port.read(self.port.in_waiting)
        for value in packets:
            game = selected_game(value)
            buttons = value & 248

            if game != self.selected:
                action_pressed = False
            elif buttons & CENTER and not self.buttons & CENTER:
                action_pressed = True

            self.selected = game
            self.buttons = buttons
            self.last_input = now
            self.received = True

        return self.selected, self.buttons, action_pressed

    def send(self, value):
        self.port.write(bytes([value]))

    def publish_score(self, game_number, value=0):
        packet = score_packet(game_number, value)
        now = monotonic()
        refresh = game_number is not None and now - self.last_score_sent >= SCORE_REFRESH
        if packet != self.last_score_packet or refresh:
            self.port.write(packet)
            self.last_score_packet = packet
            self.last_score_sent = now

    def close(self):
        self.port.close()
