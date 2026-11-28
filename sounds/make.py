#!/usr/bin/env python3
"""Yunagi's sounds, computed here: soft sines with a few partials and gentle fades.
make.py writes notify, critical, rest, login, top and screenshot.oga beside it (needs ffmpeg with libvorbis); commit them."""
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






def pad(freq, length, rise=0.5):
    """Two sines a little apart, swelling slowly: warm and wide."""
    a = swell(freq * 0.998, length, rise)
    b = swell(freq * 1.002, length, rise)
    return [x + y for x, y in zip(a, b)]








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


def noise_click(length, decay, tone=0.35, seed=1):
    """A soft click: low-passed noise that fades fast."""
    rnd = random.Random(seed)
    n = int(RATE * length)
    out, last = [], 0.0
    for i in range(n):
        last += tone * (rnd.uniform(-1, 1) - last)
        out.append(last * math.exp(-decay * i / RATE))
    return out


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




def build():
    # The ones bob picked 2026-11-28, out of some forty tries
    sounds = {
        # A notification: two low tones, the second higher, ringing a little
        "notify": (lambda: mix((0, note(392, 1.5, ((1, 1.0), (2.0, 0.04)), 2.8, 0.06), 0.8),
                               (0.18, note(587.33, 1.6, ((1, 1.0),), 2.6, 0.06), 0.55)), 0.3),
        # A critical one: three soft knocks on wood, the last lower
        "critical": (lambda: mix((0, note(261.63, 0.6, WOOD, 7, 0.004), 1), (0.18, note(261.63, 0.6, WOOD, 7, 0.004), 1),
                                 (0.36, note(220, 1.0, WOOD, 5, 0.004), 1)), 0.3),
        # The end of an eye break: a fifth that swells in and fades
        "rest": (lambda: mix((0, swell(329.63, 3.0, 0.45), 0.7), (0.0, swell(493.88, 3.0, 0.5), 0.45)), 0.3),
        # Logging in: four wide tones opening upward
        "login": (lambda: mix((0, pad(220, 3.6, 0.5), 0.5), (0.25, pad(329.63, 3.4, 0.6), 0.4),
                              (0.5, pad(440, 3.2, 0.7), 0.3), (0.75, pad(554.37, 3.0, 0.8), 0.22)), 0.3),
        # Volume or brightness at the top: a short soft tick
        "top": (lambda: note(1760, 0.12, SOFT, 30, 0.002), 0.5),
        # A screenshot (Utsu ships it as utsu/shutter.oga): one soft click with a faint tone
        "screenshot": (lambda: mix((0, noise_click(0.06, 80, 0.05, 8), 0.7),
                                   (0.01, note(660, 0.3, ((1, 1.0),), 14, 0.02), 0.25)), 0.3),
    }
    for name, (make, peak) in sounds.items():
        write(name, make(), peak)


if __name__ == "__main__":
    build()
