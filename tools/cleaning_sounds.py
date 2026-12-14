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
    # A short, soft brush with an uneven succession of little ridges.
    out, low, body = [], 0., 0.
    for i in range(int(RATE*.125)):
        t = i/RATE
        noise = rng.uniform(-1, 1)
        low += .56*(noise-low)
        body += .14*(low-body)
        ridges = .38 + .62 * max(0, math.sin(math.tau*(52*t+110*t*t)))**3
        env = min(1,t/.008) * (1-t/.125)**1.45
        out.append((low-body*.75)*ridges*env*1.25)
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
    # A rounded wooden pop with a faint higher overtone as the scale lifts.
    out, low = [], 0.
    for i in range(int(RATE*.085)):
        t = i/RATE
        low += .55*(rng.uniform(-1,1)-low)
        pop = math.sin(math.tau*(920*t+1.4*(1-math.exp(-t/.004))))
        glint = math.sin(math.tau*2070*t)
        env = min(1,t/.0015)*math.exp(-t/.015)
        out.append(env*(.48*pop+.19*glint+.46*low))
    save('flick.wav', out)


if __name__ == '__main__':
    scrape()
    slice_()
    flick()
