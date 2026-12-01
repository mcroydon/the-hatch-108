#!/usr/bin/env python3
"""
Procedural asset generator for THE HATCH (108-Minute Countdown Game).
Generates:
  - Authentic synthesized 44.1kHz 16-bit WAV audio effects (bunker hum, split-flap
    clacks, Apple II keystrokes, 4-min beep, 1-min klaxon, 10-sec panic alarm,
    execute discharge chime, wrong-code buzz, and System Failure EM surge).
  - Crisp SVG vector illustrations for the 5 Egyptian hieroglyphs (Gardiner signs
    S29, Z7, U28, G1, Z6) rendered on the split-flap cards during System Failure.
  - Application icon PNG.
Uses only Python standard library so anyone can regenerate assets reproducibly.
"""

import math
import os
import random
import struct
import wave
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
GLYPH_DIR = os.path.join(ROOT, "assets", "textures", "glyphs")
TEXTURE_DIR = os.path.join(ROOT, "assets", "textures")

SAMPLE_RATE = 44100


def ensure_dirs() -> None:
    os.makedirs(AUDIO_DIR, exist_ok=True)
    os.makedirs(GLYPH_DIR, exist_ok=True)
    os.makedirs(TEXTURE_DIR, exist_ok=True)


def write_wav(path: str, samples: list[float], sample_rate: int = SAMPLE_RATE) -> None:
    peak = max((abs(s) for s in samples), default=1.0)
    scale = 0.92 / peak if peak > 0.92 else 1.0
    frames = bytearray()
    for s in samples:
        clamped = max(-1.0, min(1.0, s * scale))
        frames.extend(struct.pack("<h", int(clamped * 32767)))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(bytes(frames))


def add_room_tail(samples: list[float], decay: float = 0.32) -> list[float]:
    """Simple multi-tap concrete bunker comb reverb."""
    out = list(samples)
    taps = [
        (int(0.017 * SAMPLE_RATE), decay * 0.65),
        (int(0.031 * SAMPLE_RATE), decay * 0.48),
        (int(0.053 * SAMPLE_RATE), decay * 0.34),
        (int(0.089 * SAMPLE_RATE), decay * 0.22),
        (int(0.137 * SAMPLE_RATE), decay * 0.14),
    ]
    n = len(out)
    for delay, gain in taps:
        for i in range(delay, n):
            out[i] += samples[i - delay] * gain
    return out


def lowpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = dt / (rc + dt)
    out = [0.0] * len(samples)
    prev = 0.0
    for i, x in enumerate(samples):
        prev = prev + alpha * (x - prev)
        out[i] = prev
    return out


def highpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = rc / (rc + dt)
    out = [0.0] * len(samples)
    prev_y = 0.0
    prev_x = 0.0
    for i, x in enumerate(samples):
        y = alpha * (prev_y + x - prev_x)
        out[i] = y
        prev_y = y
        prev_x = x
    return out


def gen_bunker_hum() -> list[float]:
    """Seamless 6-second subterranean concrete bunker ambient hum."""
    rng = random.Random(108)
    dur = 6.0
    n = int(dur * SAMPLE_RATE)
    # Seamless periodic pink-ish HVAC airflow noise via harmonic sum + slow LFO
    raw_noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    air = lowpass(raw_noise, 340.0)
    air = highpass(air, 45.0)

    # Crossfade start/end of noise for clickless loop
    fade = int(0.4 * SAMPLE_RATE)
    for i in range(fade):
        w = i / float(fade)
        air[i] = air[i] * w + air[n - fade + i] * (1.0 - w)

    samples = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        # Exact integer cycles over 6.0s so loop is phase-perfect
        lfo = 1.0 + 0.07 * math.sin(2.0 * math.pi * (1.0 / 6.0) * t)
        hum60 = (
            0.16 * math.sin(2.0 * math.pi * 60.0 * t)
            + 0.09 * math.sin(2.0 * math.pi * 120.0 * t + 0.4)
            + 0.04 * math.sin(2.0 * math.pi * 180.0 * t + 1.1)
            + 0.02 * math.sin(2.0 * math.pi * 240.0 * t)
            + 0.012 * math.sin(2.0 * math.pi * 360.0 * t)
        ) * lfo
        # Deep concrete cavity resonance
        sub = 0.10 * math.sin(2.0 * math.pi * 36.0 * t) * (
            0.85 + 0.15 * math.sin(2.0 * math.pi * (2.0 / 6.0) * t)
        )
        samples[i] = (hum60 + sub + air[i] * 0.28) * 0.42
    return samples


def gen_flap_clack(seed: int = 42) -> list[float]:
    """Crisp Solari split-flap mechanical clack."""
    rng = random.Random(seed)
    dur = 0.14
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n

    # Sharp initial plastic slap + metallic frame resonance + tiny bounce at 26ms
    for i in range(n):
        t = i / SAMPLE_RATE
        env1 = math.exp(-t * 85.0)
        slap = (
            rng.uniform(-1.0, 1.0) * math.exp(-t * 140.0) * 0.75
            + math.sin(2.0 * math.pi * 290.0 * t) * env1 * 0.45
            + math.sin(2.0 * math.pi * 880.0 * t) * math.exp(-t * 110.0) * 0.35
            + math.sin(2.0 * math.pi * 1950.0 * t) * math.exp(-t * 180.0) * 0.25
        )
        bounce = 0.0
        if t > 0.024:
            tb = t - 0.024
            bounce = (
                rng.uniform(-1.0, 1.0) * math.exp(-tb * 190.0) * 0.30
                + math.sin(2.0 * math.pi * 640.0 * tb) * math.exp(-tb * 130.0) * 0.22
            )
        samples[i] = (slap + bounce) * 0.85

    samples = lowpass(samples, 5800.0)
    return add_room_tail(samples, decay=0.18)


def gen_flap_cascade() -> list[float]:
    """Rapid flurry of mechanical split-flap cards flipping during reset or failure."""
    dur = 1.05
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    offsets = [0.0, 0.045, 0.09, 0.13, 0.175, 0.22, 0.27, 0.32, 0.38, 0.45, 0.54, 0.66, 0.78]
    for idx, off in enumerate(offsets):
        clack = gen_flap_clack(seed=100 + idx)
        start = int(off * SAMPLE_RATE)
        gain = 0.75 if idx < len(offsets) - 2 else 0.95
        for j, s in enumerate(clack):
            if start + j < n:
                out[start + j] += s * gain
    return out


def gen_key_click() -> list[float]:
    """Vintage 1979 Apple II mechanical keyswitch click + tiny phosphor blip."""
    rng = random.Random(23)
    dur = 0.065
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        click = (
            rng.uniform(-1.0, 1.0) * math.exp(-t * 240.0) * 0.65
            + math.sin(2.0 * math.pi * 1450.0 * t) * math.exp(-t * 170.0) * 0.35
            + math.sin(2.0 * math.pi * 520.0 * t) * math.exp(-t * 120.0) * 0.30
        )
        # Subtle spring release at 14ms
        if t > 0.014:
            tr = t - 0.014
            click += math.sin(2.0 * math.pi * 2350.0 * tr) * math.exp(-tr * 260.0) * 0.18
        samples[i] = click * 0.75
    return lowpass(samples, 6500.0)


def gen_alarm_4min_beep() -> list[float]:
    """Iconic Swan Station 4-minute warning beep (sharp industrial electronic pulse)."""
    dur = 0.34
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n
    tone_end = 0.165
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < tone_end:
            attack = min(1.0, t / 0.005)
            release = min(1.0, (tone_end - t) / 0.012)
            env = attack * release
            # Distinct sharp Swan station warning timbre (piercing ~1045Hz + harmonics)
            wave_val = (
                0.62 * math.sin(2.0 * math.pi * 1046.0 * t)
                + 0.22 * math.sin(2.0 * math.pi * 2092.0 * t)
                + 0.10 * math.sin(2.0 * math.pi * 3138.0 * t)
                + 0.08 * math.sin(2.0 * math.pi * 523.0 * t)
            )
            samples[i] = wave_val * env * 0.80
    return add_room_tail(samples, decay=0.38)


def gen_alarm_1min_klaxon() -> list[float]:
    """Heavy blaring industrial bunker klaxon for the final 60 seconds."""
    dur = 0.78
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n
    horn_end = 0.50
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < horn_end:
            attack = min(1.0, t / 0.015)
            release = min(1.0, (horn_end - t) / 0.045)
            env = attack * release
            # Slight downward pitch sag like an old electromechanical klaxon
            freq = 415.0 - 28.0 * (t / horn_end)
            freq2 = 554.0 - 34.0 * (t / horn_end)
            # Harsh clipped sawtooth/square blend
            raw = (
                0.55 * math.sin(2.0 * math.pi * freq * t)
                + 0.35 * math.sin(2.0 * math.pi * freq * 2.0 * t)
                + 0.25 * math.sin(2.0 * math.pi * freq * 3.0 * t)
                + 0.30 * math.sin(2.0 * math.pi * freq2 * t)
                + 0.18 * math.sin(2.0 * math.pi * freq2 * 2.0 * t)
            )
            # Soft-clip saturation for metallic horn grit
            grit = math.tanh(raw * 1.9)
            # Subtle 32Hz mechanical diaphragm buzz
            mod = 0.88 + 0.12 * math.sin(2.0 * math.pi * 32.0 * t)
            samples[i] = grit * env * mod * 0.85
    samples = lowpass(samples, 3800.0)
    return add_room_tail(samples, decay=0.45)


def gen_alarm_10sec_rapid() -> list[float]:
    """Frantic high-urgency final-10-seconds dual-pulse alarm."""
    dur = 0.32
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for start, freq in ((0.0, 1245.0), (0.11, 1480.0)):
            if start <= t < start + 0.085:
                lt = t - start
                env = min(1.0, lt / 0.004) * min(1.0, (0.085 - lt) / 0.008)
                s = (
                    0.65 * math.sin(2.0 * math.pi * freq * lt)
                    + 0.28 * math.sin(2.0 * math.pi * freq * 2.0 * lt)
                    + 0.15 * math.sin(2.0 * math.pi * freq * 0.5 * lt)
                )
                val += math.tanh(s * 1.4) * env
        samples[i] = val * 0.85
    return add_room_tail(samples, decay=0.35)


def gen_execute_confirm() -> list[float]:
    """Heavy EXECUTE keystroke + reassuring electromagnetic discharge & reset chime."""
    rng = random.Random(4815)
    dur = 1.15
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        # Heavy mechanical switch thump
        thump = (
            rng.uniform(-1.0, 1.0) * math.exp(-t * 95.0) * 0.45
            + math.sin(2.0 * math.pi * 165.0 * t) * math.exp(-t * 32.0) * 0.50
        )
        # Discharging capacitor hum dropping smoothly down in pitch
        em_env = math.exp(-t * 2.8) * min(1.0, t / 0.04)
        em_freq = 220.0 * math.exp(-t * 1.5) + 55.0
        em_discharge = 0.28 * math.sin(2.0 * math.pi * em_freq * t) * em_env

        # Two-note retro mainframe confirmation chime at 0.08s and 0.22s
        chime = 0.0
        if t >= 0.08:
            t1 = t - 0.08
            chime += (
                0.34 * math.sin(2.0 * math.pi * 659.25 * t1) * math.exp(-t1 * 6.5)
                + 0.10 * math.sin(2.0 * math.pi * 1318.5 * t1) * math.exp(-t1 * 11.0)
            )
        if t >= 0.22:
            t2 = t - 0.22
            chime += (
                0.40 * math.sin(2.0 * math.pi * 880.0 * t2) * math.exp(-t2 * 4.2)
                + 0.12 * math.sin(2.0 * math.pi * 1760.0 * t2) * math.exp(-t2 * 8.0)
            )
        samples[i] = (thump + em_discharge + chime) * 0.82
    return add_room_tail(samples, decay=0.30)


def gen_error_buzz() -> list[float]:
    """Harsh retro terminal error buzz when invalid input or locked terminal."""
    dur = 0.30
    n = int(dur * SAMPLE_RATE)
    samples = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < 0.22:
            env = min(1.0, t / 0.005) * min(1.0, (0.22 - t) / 0.015)
            sq1 = 1.0 if math.sin(2.0 * math.pi * 155.0 * t) >= 0 else -1.0
            sq2 = 1.0 if math.sin(2.0 * math.pi * 163.0 * t) >= 0 else -1.0
            samples[i] = (sq1 * 0.5 + sq2 * 0.5) * env * 0.52
    return lowpass(add_room_tail(samples, decay=0.22), 1800.0)


def gen_system_failure() -> list[float]:
    """Catastrophic 4.6s System Failure electromagnetic discharge & concrete rumble."""
    rng = random.Random(162342)
    dur = 4.6
    n = int(dur * SAMPLE_RATE)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    rumble_noise = lowpass(noise, 180.0)
    crackle_noise = highpass(noise, 2400.0)

    samples = [0.0] * n
    phase_em = 0.0
    phase_turbine = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        progress = t / dur
        # Rising electromagnetic turbine pitch + sub-bass pull
        em_freq = 48.0 + 135.0 * (progress ** 1.7)
        turb_freq = 110.0 + 480.0 * (progress ** 2.1)
        phase_em += 2.0 * math.pi * em_freq / SAMPLE_RATE
        phase_turbine += 2.0 * math.pi * turb_freq / SAMPLE_RATE

        # Envelope builds dramatically to a peak at 3.7s then slams to silence
        if t < 3.65:
            env = (0.25 + 0.75 * (t / 3.65) ** 1.2) * min(1.0, t / 0.08)
        elif t < 3.85:
            # Massive electromagnetic flash peak
            env = 1.25
        else:
            env = 1.25 * math.exp(-(t - 3.85) * 3.8)

        # Pulsing warning dissonance during first 3.5s
        pulse = 0.0
        if t < 3.5:
            beat = (t * 3.2) % 1.0
            if beat < 0.45:
                pulse = 0.25 * math.tanh(
                    math.sin(2.0 * math.pi * 310.0 * t) * 2.2
                    + math.sin(2.0 * math.pi * 329.0 * t) * 1.8
                )

        # Electrical arc crackle bursts
        arc = crackle_noise[i] * (0.18 if (int(t * 24) % 5 == 0 and t > 1.0) else 0.03)
        sub_pull = math.tanh(
            0.55 * math.sin(phase_em)
            + 0.30 * math.sin(phase_turbine)
            + 0.65 * rumble_noise[i]
        )
        samples[i] = math.tanh((sub_pull + pulse + arc) * env) * 0.90
    return samples


def generate_all_audio() -> None:
    jobs = {
        "bunker_hum.wav": gen_bunker_hum(),
        "flap_clack.wav": gen_flap_clack(),
        "flap_cascade.wav": gen_flap_cascade(),
        "key_click.wav": gen_key_click(),
        "alarm_4min_beep.wav": gen_alarm_4min_beep(),
        "alarm_1min_klaxon.wav": gen_alarm_1min_klaxon(),
        "alarm_10sec_rapid.wav": gen_alarm_10sec_rapid(),
        "execute_confirm.wav": gen_execute_confirm(),
        "error_buzz.wav": gen_error_buzz(),
        "system_failure.wav": gen_system_failure(),
    }
    for filename, samples in jobs.items():
        path = os.path.join(AUDIO_DIR, filename)
        write_wav(path, samples)
        print(f"Wrote {path} ({len(samples)/SAMPLE_RATE:.2f}s)")


def generate_hieroglyph_svgs() -> None:
    """
    Create crisp SVG vector glyphs for the 5 iconic Swan Station System Failure
    Egyptian hieroglyphs (Gardiner signs translating to 'underworld'):
      1. glyph_0_s29.svg : Folded Cloth (S29)  — Red on Black
      2. glyph_1_z7.svg  : Quail Chick / Coil (Z7) — Red on Black
      3. glyph_2_u28.svg : Fire Drill (U28/U29) — Red on Black
      4. glyph_3_g1.svg  : Egyptian Vulture (G1) — Black on Red
      5. glyph_4_z6.svg  : Stroke / Death Stick (Z6) — Black on Red
    """
    red = "#d91e18"
    black = "#101012"

    svgs = {
        # 1. S29: Folded Cloth (tall arched hook descending into two parallel stems, right stem shorter)
        "glyph_0_s29.svg": f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 180">
  <rect width="120" height="180" fill="none"/>
  <path d="M 42 152 L 42 46 C 42 22, 82 22, 82 48 L 82 96"
        fill="none" stroke="{red}" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="82" cy="99" r="7" fill="{red}"/>
</svg>""",
        # 2. Z7: Hieroglyphic Coil / Curl (iconic Swan station spiral/loop)
        "glyph_1_z7.svg": f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 180">
  <rect width="120" height="180" fill="none"/>
  <path d="M 32 138 C 32 155, 62 156, 76 140 C 94 120, 92 78, 72 56
           C 54 36, 28 46, 30 72 C 32 94, 58 98, 66 80 C 71 69, 60 58, 51 64"
        fill="none" stroke="{red}" stroke-width="13" stroke-linecap="round"/>
  <path d="M 32 138 L 28 112" fill="none" stroke="{red}" stroke-width="12" stroke-linecap="round"/>
</svg>""",
        # 3. U28/U29: Fire Drill (upright curved spindle over horizontal hearth base)
        "glyph_2_u28.svg": f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 180">
  <rect width="120" height="180" fill="none"/>
  <path d="M 62 136 L 62 72 C 62 52, 78 36, 92 32"
        fill="none" stroke="{red}" stroke-width="12" stroke-linecap="round"/>
  <path d="M 42 78 C 48 60, 56 46, 66 38"
        fill="none" stroke="{red}" stroke-width="10" stroke-linecap="round"/>
  <path d="M 24 140 C 44 132, 76 132, 98 140 L 94 152 C 74 146, 46 146, 26 152 Z"
        fill="{red}"/>
  <circle cx="93" cy="31" r="6" fill="{red}"/>
</svg>""",
        # 4. G1: Egyptian Vulture (bold black silhouette on crimson red card)
        "glyph_3_g1.svg": f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 180">
  <rect width="120" height="180" fill="none"/>
  <!-- Head, hooked beak & neck -->
  <path d="M 34 46 C 40 34, 58 32, 66 42 C 72 48, 68 62, 64 70
           C 78 76, 92 94, 96 122 L 82 124 C 76 112, 68 110, 58 114
           L 52 146 L 64 148 L 64 155 L 36 155 L 36 148 L 44 146
           L 46 114 C 36 106, 32 90, 38 74 C 42 64, 46 56, 44 50
           L 28 54 C 28 48, 31 45, 34 46 Z"
        fill="{black}"/>
  <!-- Wing feather notch detail -->
  <path d="M 62 84 L 84 114" stroke="{red}" stroke-width="3.5" stroke-linecap="round"/>
  <!-- Second leg -->
  <path d="M 63 113 L 68 147 L 80 149 L 80 155 L 58 155" fill="{black}"/>
  <!-- Eye -->
  <circle cx="48" cy="44" r="3" fill="{red}"/>
</svg>""",
        # 5. Z6: Hieroglyphic Stick / Death determinative (diagonal stepped staff with base)
        "glyph_4_z6.svg": f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 180">
  <rect width="120" height="180" fill="none"/>
  <path d="M 76 32 L 76 92 C 76 106, 62 114, 46 120 L 34 150"
        fill="none" stroke="{black}" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M 52 52 L 94 52" fill="none" stroke="{black}" stroke-width="11" stroke-linecap="round"/>
  <path d="M 62 126 L 92 148" fill="none" stroke="{black}" stroke-width="13" stroke-linecap="round"/>
  <circle cx="76" cy="30" r="8" fill="{black}"/>
</svg>""",
    }
    for name, content in svgs.items():
        path = os.path.join(GLYPH_DIR, name)
        with open(path, "w", encoding="utf-8") as f:
            f.write(content)
        print(f"Wrote {path}")


def write_png(path: str, width: int, height: int, rgba_bytes: bytes) -> None:
    def chunk(chunk_type: bytes, data: bytes) -> bytes:
        c = chunk_type + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # Filter type 0
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])

    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
    png.extend(chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(bytes(png))


def generate_icon() -> None:
    """Generate a crisp 128x128 industrial split-flap 108 icon PNG."""
    w = h = 128
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            # Dark brushed steel bezel with split-flap black card and subtle green phosphor border
            edge = min(x, y, w - 1 - x, h - 1 - y)
            if edge < 4:
                r, g, b = 30, 34, 38
            elif edge < 10:
                r, g, b = 68, 74, 80
            elif edge < 14:
                r, g, b = 18, 20, 22
            else:
                # Split flap card: dark charcoal with horizontal hinge seam in middle
                if abs(y - h // 2) <= 2:
                    r, g, b = 8, 8, 10
                else:
                    shade = 24 if y < h // 2 else 30
                    r, g, b = shade, shade + 2, shade + 2
                # Simple glowing green phosphor '108' badge bar near bottom
                if 102 <= y <= 108 and 24 <= x <= 104:
                    r, g, b = 52, 230, 105
                # Clean geometric '108' pixels in center
                # '1'
                if 34 <= y <= 88 and 28 <= x <= 38:
                    r, g, b = 235, 235, 232
                # '0'
                if 34 <= y <= 88 and 48 <= x <= 74:
                    if x <= 55 or x >= 67 or y <= 42 or y >= 80:
                        r, g, b = 235, 235, 232
                # '8'
                if 34 <= y <= 88 and 82 <= x <= 106:
                    if x <= 89 or x >= 99 or y <= 41 or y >= 81 or (57 <= y <= 64):
                        r, g, b = 235, 235, 232
                # Re-apply mechanical split seam over digits
                if abs(y - h // 2) <= 1:
                    r, g, b = 10, 10, 12

            idx = (y * w + x) * 4
            buf[idx : idx + 4] = bytes((r, g, b, 255))

    path = os.path.join(TEXTURE_DIR, "icon.png")
    write_png(path, w, h, bytes(buf))
    print(f"Wrote {path}")


if __name__ == "__main__":
    ensure_dirs()
    generate_all_audio()
    generate_hieroglyph_svgs()
    generate_icon()
    print("All procedural assets generated successfully.")
