"""Builds the alien voices in assets/audio/sfx/aliens/ from rubberduck's "80 CC0 creature SFX" (OpenGameArt, CC0).
Each alien kind gets four sounds, pitched to its size (the small Scout chitters high, the Brute roars low):
  <kind>_attack  as it attacks (the Gunner's is the wet, warbling spit it fires from its eye)
  <kind>_hurt    when hit;   <kind>_death  when it dies;   <kind>_idle  random chatter while it hunts
Usage: python make_alien_sfx.py <creature sfx dir> <out dir>      (needs ffmpeg and numpy; helpers from make_gun_sfx)"""
import os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_gun_sfx                                           # noqa: E402
from make_gun_sfx import effect, pitch, mix, finish, SR      # noqa: E402

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
C = lambda name: effect(os.path.join(SRC, name))          # noqa: E731


def ring(x, hz, amount=0.5):
    """Ring modulation: the metallic, not-of-this-world warble on top of a creature sound."""
    t = np.arange(len(x)) / SR
    return (x * (1 - amount + amount * np.sin(2 * np.pi * hz * t))).astype(np.float32)


make_gun_sfx.OUT = OUT                                        # finish() writes into OUT

# Scout: small and fast, insect chitter.
finish("scout_attack", mix((ring(pitch(C("bug_02.ogg"), 1.35), 70), 1.0), (pitch(C("scream_02.ogg"), 1.5), 0.35)), 0.45, 0.5)
finish("scout_hurt", ring(pitch(C("hurt_04.ogg"), 1.45), 90), 0.3, 0.5)
finish("scout_death", mix((ring(pitch(C("scream_01.ogg"), 1.35), 60), 0.9), (pitch(C("bug_03.ogg"), 0.9), 0.4)), 0.8, 0.6)
finish("scout_idle", ring(pitch(C("bug_04.ogg"), 1.25), 110, 0.6), 0.4, 0.5)
# Gunner: the cyclops. A gurgling spit from the eye, wet alien warbles.
finish("gunner_attack", mix((pitch(C("spit_01.ogg"), 0.9), 1.0), (ring(C("alien_02.ogg"), 45), 0.6)), 0.6, 0.5)
finish("gunner_hurt", ring(pitch(C("alien_05.ogg"), 1.1), 55), 0.4, 0.5)
finish("gunner_death", mix((ring(C("alien_03.ogg"), 35), 0.9), (pitch(C("burble_01.ogg"), 0.8), 0.5)), 0.9, 0.6)
finish("gunner_idle", ring(C("alien_01.ogg"), 40, 0.4), 0.7, 0.5)
# Brute: big, slow and heavy.
finish("brute_attack", mix((pitch(C("roar_02.ogg"), 0.72), 1.0), (pitch(C("troll_01.ogg"), 0.8), 0.4)), 1.1, 0.5)
finish("brute_hurt", pitch(C("grunt_02.ogg"), 0.75), 0.6, 0.5)
finish("brute_death", mix((pitch(C("monster_04.ogg"), 0.7), 1.0), (pitch(C("troll_02.ogg"), 0.65), 0.5)), 1.6, 0.6)
finish("brute_idle", pitch(C("monster_02.ogg"), 0.75), 0.75, 0.5)
print("done")
