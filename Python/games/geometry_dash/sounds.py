"""Music and sound effects made in code, so the game needs no audio files.

Everything stays below about 2 kHz on purpose. Bright hiss-like sounds
(hi-hats, cymbals) from the speakers could look like the "j" in "jump" to the
FPGA microphone. Headphones are still the safest choice when playing by voice.
"""
import math
import random
import threading
from array import array
import pygame

RATE = 22050
BPM = 128
BEAT = 60 / BPM

_music_cache = None


def _note(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def _to_sound(samples, volume):
    """Convert mono floats at RATE to a Sound in the mixer's own format."""
    freq, size, channels = pygame.mixer.get_init()
    if size not in (-16, 16):
        return None
    step = RATE / freq
    count = int(len(samples) / step)
    out = array("h")
    for i in range(count):
        value = int(max(-1.0, min(1.0, samples[int(i * step)] * volume)) * 32000)
        for _ in range(channels):
            out.append(value)
    return pygame.mixer.Sound(buffer=out.tobytes())


def _add_tone(buffer, start, length, freq, amp, decay, harmonic=0.0, sweep=0.0):
    first = int(start * RATE)
    phase = 0.0
    for i in range(int(length * RATE)):
        j = first + i
        if j >= len(buffer):
            break
        t = i / RATE
        f = freq + sweep * math.exp(-t * 30)
        phase += 2 * math.pi * f / RATE
        env = amp * math.exp(-t * decay) * min(1.0, i / 40)
        buffer[j] += env * (math.sin(phase) + harmonic * math.sin(2 * phase))


def build_music():
    """Four bars of A minor at 128 BPM: kick, bass, and a soft arpeggio."""
    total = int(16 * BEAT * RATE)
    buffer = [0.0] * total
    chords = ((57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62))  # Am F C G
    for bar, chord in enumerate(chords):
        for beat in range(4):
            start = (bar * 4 + beat) * BEAT
            _add_tone(buffer, start, 0.28, 48, 0.9, 9, sweep=95)                       # kick
            _add_tone(buffer, start + BEAT / 2, 0.22, _note(chord[0] - 24), 0.35, 7, 0.35)  # bass
            for sixteenth in range(4):
                tone = chord[(beat * 4 + sixteenth) % 3] + 12
                _add_tone(buffer, start + sixteenth * BEAT / 4, 0.14, _note(tone), 0.12, 18, 0.15)
    peak = max(abs(v) for v in buffer) or 1.0
    return [v / peak for v in buffer]


class Sounds:
    def __init__(self, music_on, music_volume):
        self.ok = False
        self.music = None
        self.music_volume = music_volume
        self.channel = None
        try:
            if not pygame.mixer.get_init():
                pygame.mixer.init(44100, -16, 2, 512)
            self.ok = True
        except pygame.error:
            return
        self.death = _to_sound(self._death_samples(), 0.6)
        self.win = _to_sound(self._win_samples(), 0.5)
        if music_on:
            threading.Thread(target=self._load_music, daemon=True).start()

    def _load_music(self):
        global _music_cache
        try:
            if _music_cache is None:
                _music_cache = build_music()
            self.music = _to_sound(_music_cache, self.music_volume)
        except pygame.error:
            self.music = None

    @staticmethod
    def _death_samples():
        rng = random.Random(4)
        out, low = [], 0.0
        for i in range(int(0.35 * RATE)):
            t = i / RATE
            low += 0.25 * (rng.uniform(-1, 1) - low)       # muffled noise
            out.append(math.exp(-t * 10) * (0.7 * low + 0.5 * math.sin(2 * math.pi * (180 - 300 * t) * t)))
        return out

    @staticmethod
    def _win_samples():
        buffer = [0.0] * int(0.9 * RATE)
        for k, midi in enumerate((69, 72, 76, 81)):
            _add_tone(buffer, k * 0.11, 0.5, _note(midi), 0.3, 5, 0.2)
        return buffer

    def start_music(self):
        """Start (or restart) the loop. Returns False until the music is ready."""
        if not self.ok or self.music is None:
            return False
        if self.channel is not None:
            self.channel.stop()
        self.channel = self.music.play(loops=-1)
        return True

    def stop_music(self):
        if self.channel is not None:
            self.channel.stop()
            self.channel = None

    def play_death(self):
        if self.ok and self.death is not None:
            self.death.play()

    def play_win(self):
        if self.ok and self.win is not None:
            self.win.play()
