"""Instruments and mixing for the generated music loops (make_score.py).

Everything is drawn into buffers as long as the loop, and whatever runs past
the end wraps to the start (reverb and filters too), so a loop has no seam.
Times are in sixteenth steps, pitches are MIDI notes. Needs numpy; writing the
files needs ffmpeg with libvorbis.
"""

import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 32000


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def times(dur):
    return np.arange(int(dur * SR)) / SR


def shape(n, attack, decay, release=0.01):
    """Linear attack, exponential decay, a short linear release (seconds)."""
    e = np.exp(-np.arange(n) / SR / max(decay, 1e-4))
    a, r = min(n, int(attack * SR)), min(n, max(1, int(release * SR)))
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def held(n, attack, release):
    """Linear attack, held, linear release (seconds)."""
    e = np.ones(n)
    a, r = min(n, int(attack * SR)), min(n, int(release * SR))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def band(x, low=0.0, high=0.0, order=2):
    """Zero-phase filter on the whole (looping) signal: Butterworth slopes."""
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR)
    gain = np.ones_like(f)
    if high > 0:
        gain /= np.sqrt(1 + (f / high) ** (2 * order))
    if low > 0:
        gain *= 1 / np.sqrt(1 + (low / np.maximum(f, 1e-3)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * gain, x.shape[-1])


class Track:
    def __init__(self, bpm, bars, seed):
        self.bpm, self.bars = bpm, bars
        self.step_s = 60.0 / bpm / 4
        self.n = int(round(bars * 16 * self.step_s * SR))
        self.rng = np.random.default_rng(seed)
        self.cache = {}

    def buf(self):
        return np.zeros((2, self.n))

    def put(self, buf, step, sig, gain=1.0, pan=0.0):
        """Mix a mono sound in at `step`, wrapping past the loop's end."""
        i = int(round(step * self.step_s * SR)) % self.n
        left, right = gain * min(1.0, 1 - pan), gain * min(1.0, 1 + pan)
        while len(sig) > 0:
            take = min(len(sig), self.n - i)
            buf[0, i:i + take] += sig[:take] * left
            buf[1, i:i + take] += sig[:take] * right
            sig, i = sig[take:], 0

    def human(self, spread=0.1):
        return 1.0 + self.rng.uniform(-spread, spread)

    def once(self, key, make):
        if key not in self.cache:
            self.cache[key] = make()
        return self.cache[key]

    def room(self, x, secs, amount, low=250.0, high=4500.0):
        """x plus a room: noise that dies away in `secs`, circular."""
        n = int(secs * 1.6 * SR)
        fade = np.exp(-np.arange(n) / SR * 6.9 / secs)
        out = np.empty_like(x)
        for ch in range(2):
            ir = np.zeros(self.n)
            ir[:n] = self.rng.normal(0, 1, n) * fade
            ir = band(ir, low, high)
            ir /= np.sqrt(np.sum(ir**2))
            wet = np.fft.irfft(np.fft.rfft(x[ch]) * np.fft.rfft(ir), self.n)
            out[ch] = x[ch] + wet * amount
        return out

    def swell(self, steps, curve=2.0, falling=False):
        """0 to 1 over `steps` (or back), as an array."""
        ramp = np.linspace(0, 1, int(steps * self.step_s * SR)) ** curve
        return ramp[::-1] if falling else ramp

    # ------------------------------------------------------------ tuned

    def harmonics(self, midi, dur, amps, detune=0.0, vibrato=0.0):
        t = times(dur)
        f = hz(midi) * (1 + detune)
        wob = np.ones_like(t)
        if vibrato > 0:
            wob += vibrato * np.sin(2 * np.pi * 5.3 * t) * np.clip(t / 0.35, 0, 1)
        phase = 2 * np.pi * f * np.cumsum(wob) / SR
        out = np.zeros_like(t)
        for h, amp in amps:
            if f * h < SR / 2 - 800:
                out += amp * np.sin(h * phase + self.rng.uniform(0, 6.28))
        return out

    def strings(self, midi, dur=0.2, decay=0.09):
        """A short bowed stroke: two detuned saws, dark, with a little bite."""

        def make():
            amps = [(h, np.exp(-h / 7.0) / h**0.8) for h in range(1, 15)]
            v = sum(self.harmonics(midi, dur, amps, d) for d in (-0.003, 0.004))
            bite = self.rng.normal(0, 1, len(v)) * np.exp(-times(dur)[: len(v)] / 0.006)
            return (v + bite * 0.35) * shape(len(v), 0.004, decay) * 0.4

        return self.once(("strings", midi, dur, decay), make)

    def ensemble(self, midi, dur, bright=5.0, attack=0.3, release=0.4):
        """Held strings: four detuned saws with vibrato."""
        amps = [(h, np.exp(-h / bright) / h**0.7) for h in range(1, 13)]
        v = sum(
            self.harmonics(midi, dur, amps, d, 0.004) for d in (-0.006, -0.002, 0.003, 0.007)
        )
        return v * held(len(v), attack, release) * 0.22

    def choir(self, midi, dur, attack=0.5, release=0.7):
        """An "ah": the harmonics shaped by three formants."""
        f = hz(midi)
        amps = []
        for h in range(1, 24):
            at = f * h
            a = sum(
                g * np.exp(-(((at - c) / w) ** 2))
                for c, w, g in ((650, 220, 1.0), (1080, 200, 0.55), (2650, 350, 0.16))
            )
            amps.append((h, (a + 0.25 * np.exp(-h)) / h**0.3))
        v = sum(self.harmonics(midi, dur, amps, d, 0.006) for d in (-0.007, 0.0, 0.006))
        return v * held(len(v), attack, release) * 0.3

    def brass(self, midi, dur, attack=0.05, release=0.12, bright=1.0):
        """Harmonics that open up with the loudness, as a horn's do."""
        t = times(dur)
        e = held(len(t), attack, release) * (0.72 + 0.28 * np.exp(-t / 0.18))
        out = np.zeros_like(t)
        for d in (-0.0025, 0.003):
            phase = 2 * np.pi * hz(midi) * (1 + d) * t + self.rng.uniform(0, 6.28)
            for h in range(1, 15):
                if hz(midi) * h < SR / 2 - 800:
                    out += np.sin(h * phase) / h**0.75 * e ** (1 + 0.32 * h / bright)
        return out * 0.3

    def lead(self, midi, dur, vibrato=0.006):
        """A soft square-like voice, as the fight loop's."""
        amps = [(h, (1.0 if h % 2 else 0.35) / h) for h in range(1, 9)]
        v = self.harmonics(midi, dur, amps, 0.0, vibrato)
        return v * held(len(v), 0.012, 0.1)

    def blip(self, midi, dur=0.12, decay=0.05):
        def make():
            amps = [(h, (1.0 if h % 2 else 0.3) / h) for h in range(1, 8)]
            v = self.harmonics(midi, dur, amps)
            return v * shape(len(v), 0.002, decay)

        return self.once(("blip", midi, dur, decay), make)

    def bass(self, midi, dur=0.22, decay=0.12, growl=9.0):
        def make():
            amps = [(h, np.exp(-h / growl) / h) for h in range(1, 13)]
            v = self.harmonics(midi, dur, amps) * 0.6
            v += np.sin(2 * np.pi * hz(midi) * times(dur)[: len(v)]) * 0.7
            return v * shape(len(v), 0.004, decay)

        return self.once(("bass", midi, dur, decay, growl), make)

    def struck(self, midi, dur, partials):
        """Bars and bells: (ratio, loudness, decay) for each partial."""

        def make():
            t = times(dur)
            v = np.zeros_like(t)
            for ratio, amp, decay in partials:
                if hz(midi) * ratio < SR / 2 - 800:
                    v += amp * np.sin(2 * np.pi * hz(midi) * ratio * t) * np.exp(-t / decay)
            return v * held(len(t), 0.0015, 0.02)

        return self.once(("struck", midi, dur, partials), make)

    def marimba(self, midi):
        return self.struck(midi, 0.8, ((1, 1.0, 0.2), (3.93, 0.28, 0.05), (9.2, 0.1, 0.018)))

    def musicbox(self, midi):
        return self.struck(midi, 1.8, ((1, 0.8, 0.5), (2.0, 0.12, 0.3), (5.4, 0.16, 0.09)))

    def bell(self, midi):
        return self.struck(
            midi,
            5.0,
            (
                (0.5, 0.5, 2.2),
                (1.0, 0.9, 1.6),
                (1.19, 0.5, 1.1),
                (1.5, 0.35, 0.8),
                (2.0, 0.5, 0.7),
                (2.52, 0.25, 0.45),
                (3.01, 0.2, 0.3),
                (4.1, 0.14, 0.18),
            ),
        )

    # ------------------------------------------------------------ drums

    def kick(self, low=46, punch=110, decay=0.14):
        def make():
            t = times(0.34)
            f = low + punch * np.exp(-t / 0.035)
            v = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)
            return v + self.rng.normal(0, 1, len(t)) * np.exp(-t / 0.004) * 0.12

        return self.once(("kick", low, punch, decay), make)

    def tom(self, low, decay=0.2):
        def make():
            t = times(0.6)
            f = low * (1 + 0.6 * np.exp(-t / 0.05))
            v = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)
            skin = self.rng.normal(0, 1, len(t)) * np.exp(-t / 0.012) * 0.16
            return (v + skin) * held(len(t), 0.001, 0.05)

        return self.once(("tom", low, decay), make)

    def snare(self, decay=0.07, variant=0):
        def make():
            t = times(0.3)
            noise = band(self.rng.normal(0, 1, len(t)), 1400, 9000)
            tone = np.sin(2 * np.pi * 186 * t) * np.exp(-t / 0.05)
            return (noise * np.exp(-t / decay) * 0.8 + tone * 0.6) * held(len(t), 0.001, 0.03)

        return self.once(("snare", decay, variant), make)

    def hiss(self, decay=0.012, low=6000, variant=0):
        """Hats and shakers."""

        def make():
            t = times(max(0.06, decay * 6))
            noise = band(self.rng.normal(0, 1, len(t)), low, 0, 3)
            return noise * np.exp(-t / decay) * held(len(t), 0.002, 0.01)

        return self.once(("hiss", decay, low, variant), make)

    def wood(self, midi):
        return self.struck(midi, 0.12, ((1, 1.0, 0.022), (2.71, 0.4, 0.01)))

    def rise(self, steps, low=900, high=7000):
        """Noise swelling over `steps`."""
        e = self.swell(steps, 2.4)
        return band(self.rng.normal(0, 1, len(e)), low, high) * e


def rms(x):
    return float(np.sqrt(np.mean(x**2)))


def db(x):
    return 20 * np.log10(max(x, 1e-9))


def level(x, target_db):
    """Scaled to an RMS level."""
    return x * 10 ** (target_db / 20) / rms(x)


def soft(x, ceiling):
    """Peaks bent under `ceiling`, the rest left alone."""
    knee = ceiling * 0.7
    over = np.abs(x) > knee
    y = x.copy()
    room = ceiling - knee
    y[over] = np.sign(x[over]) * (knee + room * np.tanh((np.abs(x[over]) - knee) / room))
    return y


def save(x, path, quality=3):
    pcm = np.clip(x.T * 32767, -32767, 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "loop.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        os.makedirs(os.path.dirname(path), exist_ok=True)
        cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis"]
        # No time stamp or random stream number: the same music, the same file.
        cmd += ["-q:a", str(quality), "-fflags", "+bitexact", "-flags:a", "+bitexact", path]
        subprocess.run(cmd, check=True)


def load(path):
    """An audio file as a 2 x n array."""
    cmd = ["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"]
    raw = subprocess.run(cmd, check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).T.astype(float)
