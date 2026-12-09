"""The login chime: a small double-reed cadence, written dry and mono to the WAV file named.

An oboe holds F4 alone from the first sample. Bassoons come in beneath it on an F7 chord, and slur
to B-flat major around the oboe's F:

    bass      F2       ->  B-flat1   the bassoon's lowest note
    seventh   E-flat3  ->  D3
    leading   A3       ->  B-flat3
    tenor     C3       ->  D3

The oboe's F, alone, is for an S/PDIF receiver to swallow: it drops about the first half second
while it locks on, so the bassoons come in after that.

Each voice is additive: its harmonics, weighted by the instrument's formants, with a slow vibrato
and drift. The phases come from a fixed seed, so every build is the same. package.nix adds the
room.
"""

import sys
import wave

import numpy as np

# Time.
RATE = 48000
LENGTH = 3.15
t = np.arange(int(RATE * LENGTH)) / RATE
rng = np.random.default_rng(7)

# The score, in seconds: when the bassoons come in, when they slur to B-flat and over how long,
# and when everything fades out and over how long.
ENTRY = 0.66
CHANGE, SLUR = 1.45, 0.07
END, RELEASE = 2.35, 0.8

# Each instrument's spectral envelope: its formants (centre in Hz, width in octaves, gain in dB),
# how fast it falls off with frequency (dB per octave above 100 Hz), and how strong its
# fundamental is against the envelope.
OBOE = {"formants": [(1100, 0.5, 18), (2900, 0.35, 6)], "tilt": 6, "fundamental": 1.0}
BASSOON = {"formants": [(480, 0.45, 20), (1200, 0.4, 8)], "tilt": 7, "fundamental": 0.6}


def hz(note):
    """A note's frequency, such as "Bb1", from A4 at 440 Hz."""
    steps = {"C": -9, "C#": -8, "D": -7, "Eb": -6, "E": -5, "F": -4, "F#": -3, "G": -2,
             "G#": -1, "A": 0, "Bb": 1, "B": 2}
    return 440.0 * 2 ** ((steps[note[:-1]] + 12 * (int(note[-1]) - 4)) / 12)


def smoothstep(x):
    """0 below 0, 1 above 1, and a half cosine between."""
    return 0.5 - 0.5 * np.cos(np.pi * np.clip(x, 0, 1))


def envelope(start, attack, release_at):
    """Rises from start over attack, and falls from release_at over RELEASE."""
    return smoothstep((t - start) / attack) * (1 - smoothstep((t - release_at) / RELEASE))


def amplitude(instrument, freq):
    """How loud the instrument's harmonic at freq is, with little above 4 kHz."""
    db = -instrument["tilt"] * np.log2(freq / 100.0)
    for centre, width, gain in instrument["formants"]:
        db += gain * np.exp(-0.5 * (np.log2(freq / centre) / width) ** 2)
    if freq > 4000:
        db -= (freq - 4000) / 600 * 20 / np.log(10)
    return 10 ** (db / 20)


def voice(instrument, notes, env, vibrato):
    """A voice slurring from notes[0] to notes[1] at CHANGE, shaped by env. vibrato is its depth,
    as a fraction of the pitch, its rate in Hz, and when it comes in."""
    f0, f1 = hz(notes[0]), hz(notes[1])
    towards = smoothstep((t - CHANGE) / SLUR)
    depth, speed, onset = vibrato
    wobble = 1 + depth * smoothstep((t - onset) / 0.6) * np.sin(
        2 * np.pi * speed * t + rng.uniform(0, 2 * np.pi))
    drift = 1 + 0.0007 * np.sin(2 * np.pi * rng.uniform(0.2, 0.5) * t + rng.uniform(0, 2 * np.pi))
    phase = 2 * np.pi * np.cumsum((f0 + (f1 - f0) * towards) * wobble * drift) / RATE
    out = np.zeros_like(t)
    for k in range(1, int(4500 // min(f0, f1)) + 1):
        a0, a1 = amplitude(instrument, k * f0), amplitude(instrument, k * f1)
        if k == 1:
            a0, a1 = a0 * instrument["fundamental"], a1 * instrument["fundamental"]
        out += (a0 + (a1 - a0) * towards) * np.sin(k * phase + rng.uniform(0, 2 * np.pi))
    out /= np.max(np.abs(out))
    breath = 0.01 * rng.standard_normal(len(t))
    return (out + breath) * env


# The voices, in the order their random phases are drawn. The bassoons come in a few
# hundredths of a second apart, the bass first and last out.
oboe = voice(OBOE, ("F4", "F4"), envelope(0, 0.02, END), (0.004, 5.0, 0.35))
bass = voice(BASSOON, ("F2", "Bb1"), envelope(ENTRY, 0.08, END + 0.07), (0.002, 4.6, 1.0))
seventh = voice(BASSOON, ("Eb3", "D3"), envelope(0.695, 0.085, END), (0.003, 4.8, 1.0))
leading = voice(BASSOON, ("A3", "Bb3"), envelope(0.73, 0.085, END), (0.003, 5.1, 1.0))
tenor = voice(BASSOON, ("C3", "D3"), envelope(0.68, 0.085, END), (0.003, 4.7, 1.0))

# The mix: the oboe steps back a little as the bassoons come in, and the resolution swells.
oboe *= 1 - 0.25 * smoothstep((t - ENTRY) / 0.24)
swell = 0.85 + 0.15 * smoothstep((t - CHANGE) / 0.24)
chime = 0.30 * oboe + swell * (0.34 * bass + 0.20 * tenor + 0.22 * seventh + 0.20 * leading)
chime *= 0.9 / np.max(np.abs(chime))

with wave.open(sys.argv[1], "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes((chime * 32767).astype("<i2").tobytes())
