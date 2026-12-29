"""Sons originais da vara de sondagem. Ruído filtrado, metal e gotas, sem amostras."""
from pathlib import Path
import wave

import numpy as np

RATE = 44100
RNG = np.random.default_rng(418)


def band(t, center, width):
    bins = np.fft.rfftfreq(len(t), 1/RATE)
    noise = np.fft.rfft(RNG.normal(size=len(t)))
    samples = np.fft.irfft(noise*np.exp(-.5*((bins-center)/width)**2), n=len(t))
    return samples/samples.std()


def drops(t, count, spread):
    out = np.zeros_like(t)
    for _ in range(count):
        x = np.maximum(0., t-RNG.uniform(.02, spread))
        pitch = RNG.uniform(650, 4350)
        out += np.sin(2*np.pi*pitch*x*(1.+4*x))*np.exp(-x*RNG.uniform(40, 155))
    return out


def iron(t, pitch):
    return sum(np.sin(2*np.pi*pitch*ratio*t)*np.exp(-t*decay)*gain
               for ratio, decay, gain in [(1., 7., 1.), (1.48, 8., .52), (2.95, 13., .3),
                                          (4.24, 11., .31), (6.13, 9., .13), (9.12, 15., .23)])


def write(name, make, seconds):
    t = np.arange(int(seconds*RATE))/RATE
    signal = make(t)*np.minimum(1., t/.004)*np.clip((seconds-t)/.052, 0., 1.)
    data = np.tanh(1.8*signal/np.max(abs(signal)))
    with wave.open(str(Path("art/audio") / f"tide_{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes((data*29500).astype("<i2").tobytes())


def cut(t):
    air = band(t, 1250, 750)*.42 + band(t, 4160, 1440)*.18 + band(t, 270, 114)
    return (air*np.exp(-((t-.08)/.049)**2) +
            .62*iron(np.maximum(0., t-.077), 838) + .21*drops(t, 21, .19))


def draw(t):
    breath = np.exp(-((t-.55)/.24)**2)
    return (.7*iron(t, 393) + .34*band(t, 141, 78)*breath + .18*drops(t, 41, .68) +
            .19*band(t, 1840, 500)*breath**3 + .25*np.sin(2*np.pi*t*(83+142*t))*breath)


def breakwater(t):
    wavefront = band(t, 315, 218)*.78 + band(t, 1670, 1100)*.4
    hit = np.sin(2*np.pi*(51*t - 1.85*np.exp(-91*t)))*np.exp(-7*t)
    splash = wavefront*np.exp(-3.8*t)
    for i in range(5):
        x = np.maximum(0., t-.036*i)
        splash += .66*iron(x, RNG.uniform(218, 586))*np.minimum(1., x/.003)
    return 2.4*hit + splash + .195*drops(t, 112, .69) + band(t, 87, 28)*np.exp(-6*t)


if __name__ == "__main__":
    write("rush", cut, .44)
    write("draw", draw, .84)
    write("break", breakwater, 1.12)
