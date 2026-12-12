"""Builds the casino security robots' sounds in assets/audio/sfx/robots/ from Kenney's Sci-Fi Sounds and Digital
Audio packs (both CC0). Each robot kind gets four, as the aliens do:
  <kind>_attack  its gun (or, for the Crawler, the rising whine before it blows up; the Juggernaut's stomp)
  <kind>_hurt    a metallic clank and a glitch when hit;   <kind>_death  sparks, a power-down and a bang
  <kind>_idle    servo whirs and beeps while it hunts
Usage: python make_robot_sfx.py <kenney scifi dir> <kenney digital dir> <out dir>   (helpers from make_gun_sfx)"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_gun_sfx                                           # noqa: E402
from make_gun_sfx import effect, pitch, mix, finish, SR      # noqa: E402

SCIFI, DIGITAL, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(OUT, exist_ok=True)
make_gun_sfx.OUT = OUT
K = lambda name: effect(os.path.join(SCIFI, name))            # noqa: E731
D = lambda name: effect(os.path.join(DIGITAL, name))          # noqa: E731


def bitcrush(x, steps=24, hold=3):
    """A digital glitch: coarse levels and sample-and-hold, the sound of a damaged speaker."""
    held = np.repeat(x[::hold], hold)[:len(x)]
    return (np.round(held * steps) / steps).astype(np.float32)


def delay(x, seconds, gain=0.4):
    pad = int(seconds * SR)
    out = np.zeros(len(x) + pad, np.float32)
    out[:len(x)] += x
    out[pad:] += x * gain
    return out


# Crawler: small kamikaze bot. A frantic beep that climbs as it arms itself; dies in a crunchy pop.
finish("crawler_attack", mix((pitch(D("phaserUp3.mp3"), 1.3), 0.8), (pitch(K("forceField_001.ogg"), 1.6), 0.5)), 0.65, 0.2)
finish("crawler_hurt", bitcrush(pitch(K("impactMetal_002.ogg"), 1.5)), 0.25, 0.5)
finish("crawler_death", mix((K("explosionCrunch_002.ogg"), 1.0), (pitch(D("zapThreeToneDown.mp3"), 1.4), 0.4)), 0.9, 0.6)
finish("crawler_idle", pitch(D("twoTone1.mp3"), 1.5), 0.3, 0.5)
# Enforcer: the casino's armed guard. A punchy red laser, a gruff servo voice.
finish("enforcer_attack", mix((pitch(K("laserLarge_001.ogg"), 1.15), 1.0), (pitch(K("laserSmall_002.ogg"), 0.8), 0.4)), 0.32, 0.5)
finish("enforcer_hurt", mix((K("impactMetal_000.ogg"), 1.0), (bitcrush(pitch(D("lowRandom.mp3"), 1.2)), 0.35)), 0.35, 0.5)
finish("enforcer_death", mix((pitch(D("phaserDown2.mp3"), 0.7), 0.7), (delay(K("explosionCrunch_000.ogg"), 0.18), 1.0)), 1.1, 0.6)
finish("enforcer_idle", mix((pitch(K("computerNoise_001.ogg"), 1.0), 0.6), (pitch(D("lowThreeTone.mp3"), 1.1), 0.4)), 0.6, 0.5)
# Drone: light and fast, a buzzing hover and a thin zap.
finish("drone_attack", mix((pitch(D("laser4.mp3"), 1.25), 1.0), (pitch(K("laserSmall_000.ogg"), 1.3), 0.5)), 0.22, 0.5)
finish("drone_hurt", bitcrush(pitch(K("impactMetal_003.ogg"), 1.8), 16, 2), 0.2, 0.5)
finish("drone_death", mix((pitch(D("zapThreeToneDown.mp3"), 0.9), 0.7), (pitch(K("explosionCrunch_003.ogg"), 1.2), 0.9)), 0.8, 0.6)
finish("drone_idle", pitch(K("spaceEngineSmall_002.ogg"), 1.6), 0.5, 0.4)
# Juggernaut: the heavy. A deep cannon, a ground-shaking stomp, a long power-down and a big blast.
finish("juggernaut_attack", mix((pitch(K("laserLarge_004.ogg"), 0.7), 1.0), (K("lowFrequency_explosion_000.ogg"), 0.6)), 0.7, 0.5)
finish("juggernaut_stomp", mix((pitch(K("impactMetal_004.ogg"), 0.55), 1.0), (K("lowFrequency_explosion_001.ogg"), 0.8)), 0.9, 0.6)
finish("juggernaut_hurt", mix((pitch(K("impactMetal_001.ogg"), 0.6), 1.0), (bitcrush(pitch(D("lowDown.mp3"), 0.8)), 0.3)), 0.45, 0.5)
finish("juggernaut_death", mix((pitch(D("phaserDown3.mp3"), 0.5), 0.6), (delay(pitch(K("explosionCrunch_004.ogg"), 0.75), 0.4, 0.7), 1.0),
                               (K("lowFrequency_explosion_000.ogg"), 0.8)), 1.8, 0.6)
finish("juggernaut_idle", mix((pitch(K("spaceEngineLow_001.ogg"), 0.8), 0.7), (pitch(D("lowThreeTone.mp3"), 0.7), 0.4)), 0.9, 0.5)
print("done")
