"""Reproducible original synthesized ambience; no third-party recordings."""
import math
import random
import struct
import wave
from pathlib import Path

random.seed(1994)
root = Path(__file__).resolve().parents[2] / 'assets/audio/environment'
root.mkdir(parents=True, exist_ok=True)
rate, seconds = 22050, 8
for name in ('creek', 'crickets'):
    samples = []
    filtered = 0.0
    for i in range(rate * seconds):
        t = i / rate
        if name == 'creek':
            filtered = filtered * .92 + random.uniform(-1, 1) * .08
            value = filtered * .55 + math.sin(t * 2 * math.pi * 550) * .008
        else:
            phrase = t % 2.0
            gate = max(0, math.sin(phrase * math.pi * 12)) ** 8 if phrase < .8 else 0
            value = math.sin(t * 2 * math.pi * 3600) * gate * .10
        # Quiet loop seam; the creek is local and intentionally subdued.
        fade = min(1.0, t / .15, (seconds - t) / .15)
        samples.append(struct.pack('<h', int(value * fade * 32767)))
    with wave.open(str(root / (name + '_v001.wav')), 'wb') as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(rate)
        output.writeframes(b''.join(samples))
