#!/usr/bin/env python3
"""Yunagi's sounds, computed here: soft sines with a few partials and gentle fades.
make.py writes critical, notify-low, notify-wood, notify-piano, eyes, rest, top, plug and screenshot.oga beside it (needs ffmpeg with libvorbis); commit them."""
import math
import os
import random
import struct
import subprocess
import tempfile
import wave

RATE = 48000
here = os.path.dirname(os.path.abspath(__file__))


def note(freq, length, partials=((1, 1.0),), decay=4.0, attack=0.006):
    """A tone: partials (ratio, level), a short attack and an exponential fade."""
    n = int(RATE * length)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / attack) * math.exp(-decay * t)
        v = sum(level * math.sin(2 * math.pi * freq * ratio * t) * math.exp(-decay * (ratio - 1) * 0.6 * t)
                for ratio, level in partials)
        out.append(v * env)
    return out




def swell(freq, length, rise=0.35):
    """A tone that grows in slowly and fades out, like a soft pad."""
    n = int(RATE * length)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.sin(math.pi * min(t / rise, 1) / 2) ** 2 * math.exp(-1.2 * max(0.0, t - rise))
        out.append(env * (math.sin(2 * math.pi * freq * t) + 0.04 * math.sin(4 * math.pi * freq * t)))
    return out








def rhodes(freq, length, decay=3.0, depth=1.2):
    """An electric piano: a sine bent by another at the same pitch, softening as it fades."""
    n = int(RATE * length)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.006) * math.exp(-decay * t)
        index = depth * math.exp(-5 * t)
        out.append(env * math.sin(2 * math.pi * freq * t + index * math.sin(2 * math.pi * freq * t)))
    return out


WOOD = ((1, 1.0), (4.0, 0.05), (9.2, 0.015))


def mix(*parts):
    """parts: (start in seconds, samples, gain)"""
    end = max(int(s * RATE) + len(p) for s, p, _ in parts)
    out = [0.0] * end
    for s, p, g in parts:
        o = int(s * RATE)
        for i, v in enumerate(p):
            out[o + i] += v * g
    return out




def ring_click(length, freq, q=0.995, seed=1, bright=0.6):
    """A mechanical click: a short burst of noise through a resonance, like metal parts meeting."""
    rnd = random.Random(seed)
    n = int(RATE * length)
    w = 2 * math.pi * freq / RATE
    a1, a2 = 2 * q * math.cos(w), -q * q
    y1 = y2 = lo = 0.0
    out = []
    for i in range(n):
        t = i / RATE
        x = rnd.uniform(-1, 1) * math.exp(-t * 900)
        y = x + a1 * y1 + a2 * y2
        y2, y1 = y1, y
        lo += bright * (x - lo)
        out.append((y * 0.04 + lo * 0.8) * math.exp(-t * 60))
    return out








def smooth(samples, amount=0.25):
    """Round off the top: a gentle low-pass, so clicks lose their edge."""
    out, lo = [], 0.0
    for v in samples:
        lo += amount * (v - lo)
        out.append(lo)
    return out


def room(samples, size=1.0, wet=0.25, tail=0.4):
    """A small soft room: a few feedback echoes, darkened, mixed under the sound."""
    delays = [int(RATE * d * size) for d in (0.0297, 0.0371, 0.0411, 0.0437)]
    out = samples + [0.0] * int(RATE * tail)
    wetbuf = [0.0] * len(out)
    for d in delays:
        buf = [0.0] * len(out)
        lo = 0.0
        for i in range(len(out)):
            x = out[i] if i < len(samples) else 0.0
            fb = buf[i - d] if i >= d else 0.0
            lo += 0.35 * (fb - lo)
            buf[i] = x + 0.72 * lo
            wetbuf[i] += buf[i] / len(delays)
    return [(out[i] if i < len(samples) else 0.0) * (1 - wet) + wetbuf[i] * wet for i in range(len(out))]




def write(name, samples, peak=0.4):
    top = max(abs(v) for v in samples) or 1
    # A short fade at the end, so nothing clicks
    tail = int(RATE * 0.02)
    for i in range(tail):
        samples[-1 - i] *= i / tail
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "s.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in samples))
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                        os.path.join(here, name + ".oga")], check=True)


SOFT = ((1, 1.0), (2.0, 0.12))                     # almost a pure sine




def build(only=()):
    # The ones bob picked 2026-11-28, out of some forty tries
    sounds = {
        # A critical notification: two low tones, the second higher, ringing a little
        # (ordinary ones keep freedesktop's dialog-warning, which bob liked best)
        "critical": (lambda: mix((0, note(392, 1.5, ((1, 1.0), (2.0, 0.04)), 2.8, 0.06), 0.8),
                                 (0.18, note(587.33, 1.6, ((1, 1.0),), 2.6, 0.06), 0.55)), 0.3),
        # More for notifications, the others bob liked: lower, on wood, on electric piano
        "notify-low": (lambda: mix((0, note(349.23, 1.6, ((1, 1.0), (2.0, 0.04)), 2.6, 0.06), 0.8),
                                   (0.2, note(523.25, 1.7, ((1, 1.0),), 2.4, 0.06), 0.55)), 0.3),
        "notify-wood": (lambda: mix((0, note(392, 1.5, WOOD, 3.2, 0.02), 0.8), (0.18, note(587.33, 1.6, WOOD, 2.8, 0.02), 0.55)), 0.3),
        "notify-piano": (lambda: mix((0, rhodes(440, 1.4, 2.6, 0.9), 0.8), (0.16, rhodes(659.25, 1.5, 2.4, 0.8), 0.55)), 0.3),
        # The start of an eye break: two soft notes, a fifth apart, rising gently
        "eyes": (lambda: mix((0, swell(493.88, 1.8, 0.12), 0.6), (0.3, swell(739.99, 1.8, 0.15), 0.4)), 0.25),
        # The end of an eye break: a fifth that swells in and fades
        "rest": (lambda: mix((0, swell(329.63, 3.0, 0.45), 0.7), (0.0, swell(493.88, 3.0, 0.5), 0.45)), 0.3),
        # Volume or brightness at the top: a short soft tick (not in use; the bar keeps
        # freedesktop's audio-volume-change until a choice in the menu, see TODO)
        "top": (lambda: note(1760, 0.12, SOFT, 30, 0.002), 0.5),
        # The charger plugged in: two quick soft notes rising a fifth, like power coming on
        "plug": (lambda: mix((0, note(523.25, 0.6, SOFT, 6, 0.004), 0.7), (0.09, note(783.99, 0.8, SOFT, 5, 0.004), 0.6)), 0.3),
        # A screenshot (Utsu ships it as utsu/shutter.oga): two rounded clicks, a faint
        # high tone, in a small soft room; a camera, but smooth
        "screenshot": (lambda: room(mix((0.0, smooth(ring_click(0.05, 1400, seed=117, bright=0.3), 0.3), 1.0),
                                        (0.06, smooth(ring_click(0.05, 1100, seed=118, bright=0.3), 0.3), 0.8),
                                        (0.07, note(1046.5, 0.5, ((1, 1.0),), 7, 0.01), 0.12)), 1.0, 0.3), 0.27),
    }
    for name, (make, peak) in sounds.items():
        if not only or name in only:
            write(name, make(), peak)


if __name__ == "__main__":
    import sys
    build(sys.argv[1:])
