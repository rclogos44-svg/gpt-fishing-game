"""Short sounds for the fish house bench, synthesised so they're our own: a crisp scale scrape and a knife slice.
Run: python3 tools/cleaning_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'audio'
RATE = 22050
rng = random.Random(5)


def save(name, samples):
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, s)) * 32000)) for s in samples))


def scrape():
    # A rasp: bright noise in quick ticks, as the blade's edge catches row after row of scales.
    n = int(RATE * .14)
    out, low, prev = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        high = noise - prev
        prev = noise
        low += .35 * (high - low)
        ticks = .55 + .45 * max(0, math.sin(2 * math.pi * 95 * t)) ** 6
        env = min(1, t / .006) * math.exp(-t / .07)
        out.append(.75 * low * ticks * env)
    save('scrape.wav', out)


def slice_():
    # A clean swish through flesh that ends on a soft knock on the board.
    n = int(RATE * .32)
    out, low = [], 0.0
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        cut = .08 + .5 * (1 - t / .32)
        low += cut * (noise - low)
        env = math.sin(math.pi * min(1, t / .22)) ** 2 if t < .22 else 0
        knock = math.exp(-(t - .22) / .025) * math.sin(2 * math.pi * 140 * (t - .22)) if t >= .22 else 0
        out.append(.6 * low * env + .5 * knock)
    save('slice.wav', out)


def flick():
    # One scale popping off under the blade: a tiny dry click with a short glassy ping, played many times a stroke.
    n = int(RATE * .06)
    out, prev = [], 0.0
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        click = (noise - prev) * math.exp(-t / .0025)
        prev = noise
        ping = math.sin(2 * math.pi * 3400 * t) * math.exp(-t / .012) + .5 * math.sin(2 * math.pi * 5150 * t) * math.exp(-t / .007)
        out.append(.55 * click + .35 * ping)
    save('flick.wav', out)


if __name__ == '__main__':
    scrape()
    slice_()
    flick()
