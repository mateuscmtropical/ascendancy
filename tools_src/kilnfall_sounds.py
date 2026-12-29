"""Cabo, ferro e carvão. Síntese determinística do machado sem amostras."""
from pathlib import Path
import wave

import numpy as np

HZ = 44100


def sound(name, duration, seed):
    rng = np.random.default_rng(seed)
    t = np.arange(int(HZ*duration))/HZ

    def hiss(freq, width):
        x = np.fft.rfftfreq(len(t),1/HZ)
        n = np.fft.rfft(rng.standard_normal(len(t)))
        w = np.exp(-.5*((x-freq)/width)**2)
        noise = np.fft.irfft(n*w,len(t))
        return noise/noise.std()

    def strike(delay, pitch, decay):
        x = np.maximum(t-delay,0)
        return np.sin(2*np.pi*pitch*x)*np.exp(-decay*x)

    def crackle(count):
        c = np.zeros_like(t)
        for _ in range(count):
            c += strike(rng.uniform(.012,duration-.08),rng.uniform(760,5200),rng.uniform(70,215))
        return c

    if name == "kiln_swing":
        y = (hiss(680,315)*.47+hiss(151,75)+hiss(2570,650)*.15)*np.exp(-((t-.082)/.054)**2)
        y += strike(.07,427,22)*.62 + .17*strike(.082,1184,11)
    elif name == "kiln_draw":
        breath = np.sin(np.pi*t/duration)**1.4
        y = (.38*hiss(740,284)+hiss(163,75)+.14*hiss(4040,870))*breath
        y += .36*crackle(43)+.43*strike(.041,297,7)
    else:
        low = np.sin(2*np.pi*(53*t-1.9*np.exp(-74*t)))*np.exp(-9*t)
        y = 2.5*low + .85*hiss(240,155)*np.exp(-6*t)
        y += (hiss(1356,770)+.6*hiss(5000,2000))*np.exp(-38*t)
        y += .57*strike(.005,459,13)+.47*strike(.007,811,17)+.25*strike(.01,1612,8)
        y += .36*crackle(89)+.38*hiss(330,184)*np.exp(-((t-.11)/.105)**2)
    y *= np.clip(t/.003,0,1)*np.clip((duration-t)/.06,0,1)
    pcm = (28800*np.tanh(y*1.95/np.max(abs(y)))).astype('<i2')
    with wave.open(str(Path("art/audio") / f"{name}.wav"),"wb") as w:
        w.setparams((1,2,HZ,0,"NONE","not compressed"))
        w.writeframes(pcm.tobytes())


if __name__=="__main__":
    sound("kiln_swing",.37,221)
    sound("kiln_draw",.83,222)
    sound("kiln_split",.97,223)
