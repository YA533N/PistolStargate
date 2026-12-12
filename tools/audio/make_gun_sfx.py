"""Builds the gun sounds in assets/audio/sfx/guns/ from CC0 sources:
  F = The Free Firearm Sound Library (Prepared SFX Library, OpenGameArt), real firearm recordings
  K = Kenney Sci-Fi Sounds (OpenGameArt mirror),  D = Kenney Digital SFX Set (OpenGameArt)
Each sound is one shot cut from a recording (or a short effect), optionally layered and pitched, trimmed, faded,
normalised and saved as mono 44.1 kHz OGG. Needs ffmpeg and numpy.
Usage: python make_gun_sfx.py <firearm wav dir> <kenney sci-fi ogg dir> <kenney digital mp3 dir> <out dir>"""
import os, subprocess, sys
import numpy as np

OUT = "."    # set from the command line in main; make_alien_sfx sets it too
SR = 44100


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).copy()


def shot(path, index=0):
    """The index-th shot (onset) of a recording, from 4 ms before its attack."""
    x = load(path)
    env = np.convolve(np.abs(x), np.ones(220) / 220, "same")
    thr = env.max() * 0.35
    onsets, last = [], -10 ** 9
    for i in np.where((env[1:] > thr) & (env[:-1] <= thr))[0]:
        if i - last > SR * 0.12:
            onsets.append(i)
        last = i
    start = max(int(onsets[index]) - int(0.004 * SR), 0)
    return x[start:]


def effect(path):
    x = load(path)
    nz = np.where(np.abs(x) > np.abs(x).max() * 0.02)[0]
    return x[nz[0]:] if len(nz) else x


def pitch(x, factor):
    """Resample so it plays factor times faster (higher and shorter)."""
    if factor == 1.0:
        return x
    idx = np.arange(0, len(x) - 1, factor)
    return np.interp(idx, np.arange(len(x)), x).astype(np.float32)


def lowpass(x, cutoff):
    """Gentle two-pass one-pole low-pass: takes the hiss and squeal off a sound."""
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = x.astype(np.float64)
    for _ in range(2):
        out = np.empty_like(y)
        acc = 0.0
        for i, v in enumerate(y):
            acc = (1 - a) * v + a * acc
            out[i] = acc
        y = out
    return y.astype(np.float32)


def mix(*layers):
    n = max(len(x) for x, _ in layers)
    out = np.zeros(n, np.float32)
    for x, gain in layers:
        out[:len(x)] += x * gain
    return out


def finish(name, x, length, fade=0.5, peak=0.89):
    x = x[:int(length * SR)].astype(np.float32)
    f = int(len(x) * fade)
    x[-f:] *= np.linspace(1, 0, f) ** 2
    x[:32] *= np.linspace(0, 1, 32)
    x *= peak / max(np.abs(x).max(), 1e-6)
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", path], input=x.tobytes(), check=True)
    print(name, f"{len(x) / SR:.2f}s")


def main():
    global OUT
    FA, KS, KD, OUT = sys.argv[1:5]
    F = lambda n: os.path.join(FA, n)
    K = lambda n: os.path.join(KS, n)
    D = lambda n: os.path.join(KD, n)

    # Real guns.
    finish("scifi_rifle", shot(F("D_24P.wav")), 0.16, 0.55)                      # AR-15
    finish("ares_lmg", shot(F("C_31P.wav")), 0.13, 0.55)                     # AK-47, cut before the echo for full auto
    finish("collector", shot(F("N_26P.wav")), 1.1, 0.6)                     # Mossberg shotgun
    finish("sniper", shot(F("W_24P.wav")), 1.6, 0.65)                       # Tikka hunting rifle
    # Real guns under sci-fi layers.
    finish("infinite_pistol", mix((shot(F("A_34P.wav")), 0.8), (pitch(effect(K("laserLarge_002.ogg")), 0.9), 0.55)), 0.75)
    finish("capper", mix((effect(K("laserSmall_001.ogg")), 1.0), (shot(F("A_42P.wav")), 0.22)), 0.45)
    # The PPSh takes are bursts (several shots in 0.1 s), so the SMG is the AR-15 shot pitched up, under a laser.
    finish("cyber_smg", mix((pitch(shot(F("D_32P.wav")), 1.3), 0.9), (pitch(effect(K("laserSmall_003.ogg")), 1.15), 0.4)), 0.24, 0.55)
    # Sci-fi.
    finish("toxic", mix((pitch(effect(K("laserSmall_004.ogg")), 0.8), 0.9), (effect(K("slime_000.ogg")), 0.55)), 0.4)
    # Orbit Seeker: a soft, low "thwump" of an orb leaving the barrel (the old retro laser squealed at 3.5 shots a
    # second). Short enough not to overlap the next shot.
    finish("space_gun", lowpass(mix((effect(K("laserSmall_000.ogg")), 0.9),
                                    (pitch(effect(K("forceField_000.ogg")), 1.25), 0.45),
                                    (effect(K("lowFrequency_explosion_001.ogg")), 0.35)), 2800), 0.22, 0.6)
    finish("plasma", mix((pitch(effect(K("laserLarge_004.ogg")), 0.85), 1.0), (effect(K("thrusterFire_000.ogg")), 0.35)), 0.55)
    finish("railgun", mix((pitch(effect(K("laserLarge_000.ogg")), 0.7), 0.8), (effect(K("forceField_002.ogg")), 0.5),
                          (shot(F("W_29P.wav")), 0.35)), 1.2, 0.6)
    finish("arc_charger", mix((effect(D("zapThreeToneDown.mp3")), 0.8), (effect(K("forceField_001.ogg")), 0.6)), 0.6)
    finish("toy_gun", effect(D("pepSound2.mp3")), 0.45)
    # The boss's machine gun (a different AK-47 take) and explosions.
    finish("boss_mg", pitch(shot(F("C_29P.wav")), 0.85), 0.14, 0.55)   # first shot only: the take is a burst
    finish("explosion", mix((effect(K("explosionCrunch_002.ogg")), 1.0), (effect(K("lowFrequency_explosion_000.ogg")), 0.6)), 1.4, 0.6)


if __name__ == "__main__":
    main()
