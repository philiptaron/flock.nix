# The login chime: a small double-reed cadence. An oboe sounds A4, the orchestra's tuning A, alone
# from the very start, then bassoons come in beneath it on an A7 chord and resolve to D major,
# around the oboe's A: the bass falls A2 to D2, C# rises to D, G falls to F#, and E rises to F#.
#
# The oboe's A is there for login-sound: it is steady from the first sample, so what's heard first
# marks the receiver locking on, and the microphone listens for it around 440 Hz. The receiver
# swallows the first half second or so, and the bassoons come in at 0.7 s, after it has locked.
#
# Each voice is built from its harmonics, weighted by a spectral envelope with the instrument's
# formants, with a slow vibrato and a slur from one chord to the next. The random phases come from
# a fixed seed, so the chime is the same on every build. It writes the dry chime, mono, to the
# file named; package.nix adds the room.
import sys
import wave

import numpy as np

rate = 48000
length = 4.4
t = np.arange(int(rate * length)) / rate
rng = np.random.default_rng(7)


def hz(note):
    steps = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2,
             "G#": -1, "A": 0, "A#": 1, "B": 2}
    return 440.0 * 2 ** ((steps[note[:-1]] + 12 * (int(note[-1]) - 4)) / 12)


def smoothstep(x):
    return 0.5 - 0.5 * np.cos(np.pi * np.clip(x, 0, 1))


def amplitude(instrument, freq):
    """How loud a harmonic at freq is: a tilt down with frequency, plus a bump at each formant
    (its centre in Hz, its width in octaves, and its gain in dB), and nothing much above 4 kHz."""
    db = -instrument["tilt"] * np.log2(freq / 100.0)
    for centre, width, gain in instrument["formants"]:
        db += gain * np.exp(-0.5 * (np.log2(freq / centre) / width) ** 2)
    if freq > 4000:
        db -= (freq - 4000) / 600 * 20 / np.log(10)
    return 10 ** (db / 20)


OBOE = {"formants": [(1100, 0.5, 18), (2900, 0.35, 6)], "tilt": 6, "fundamental": 1.0}
BASSOON = {"formants": [(480, 0.45, 20), (1200, 0.4, 8)], "tilt": 7, "fundamental": 0.6}

# When the A7 slurs into D, and over how long; when everything starts to fade, and over how long.
change, slur = 1.75, 0.07
end, release = 3.05, 1.1


def envelope(start, attack, release_at):
    return smoothstep((t - start) / attack) * (1 - smoothstep((t - release_at) / release))


def voice(instrument, notes, env, vibrato):
    """A voice that slurs from notes[0] to notes[1] at the change. vibrato is its depth, as a
    fraction of the pitch, its rate in Hz, and when it starts to come in."""
    f0, f1 = hz(notes[0]), hz(notes[1])
    towards = smoothstep((t - change) / slur)
    depth, speed, onset = vibrato
    wobble = 1 + depth * smoothstep((t - onset) / 0.6) * np.sin(
        2 * np.pi * speed * t + rng.uniform(0, 2 * np.pi))
    drift = 1 + 0.0007 * np.sin(2 * np.pi * rng.uniform(0.2, 0.5) * t + rng.uniform(0, 2 * np.pi))
    phase = 2 * np.pi * np.cumsum((f0 + (f1 - f0) * towards) * wobble * drift) / rate
    out = np.zeros_like(t)
    for k in range(1, int(4500 // min(f0, f1)) + 1):
        a0, a1 = amplitude(instrument, k * f0), amplitude(instrument, k * f1)
        if k == 1:
            a0, a1 = a0 * instrument["fundamental"], a1 * instrument["fundamental"]
        out += (a0 + (a1 - a0) * towards) * np.sin(k * phase + rng.uniform(0, 2 * np.pi))
    out /= np.max(np.abs(out))
    breath = 0.01 * rng.standard_normal(len(t))
    return (out + breath) * env


oboe = voice(OBOE, ("A4", "A4"), envelope(0, 0.02, end), (0.004, 5.0, 0.4))
# The oboe steps back a little as the bassoons come in.
oboe *= 1 - 0.25 * smoothstep((t - 0.7) / 0.3)
bass = voice(BASSOON, ("A2", "D2"), envelope(0.70, 0.09, end + 0.1), (0.002, 4.6, 1.2))
seventh = voice(BASSOON, ("G3", "F#3"), envelope(0.74, 0.10, end), (0.003, 4.8, 1.2))
leading = voice(BASSOON, ("C#4", "D4"), envelope(0.78, 0.10, end), (0.003, 5.1, 1.2))
tenor = voice(BASSOON, ("E3", "F#3"), envelope(0.72, 0.10, end), (0.003, 4.7, 1.2))
# The resolution swells a little.
swell = 0.85 + 0.15 * smoothstep((t - change) / 0.3)
chime = 0.30 * oboe + swell * (0.34 * bass + 0.20 * tenor + 0.22 * seventh + 0.20 * leading)
chime *= 0.9 / np.max(np.abs(chime))

with wave.open(sys.argv[1], "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(rate)
    out.writeframes((chime * 32767).astype("<i2").tobytes())
