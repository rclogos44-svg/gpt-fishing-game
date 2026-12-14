"""Render the original looping shore theme with NumPy, SciPy and FFmpeg."""
import subprocess
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt

rate = 24000
beat = 60 / 66
bar = beat * 4
length = round(32 * bar * rate)
rng = np.random.default_rng(27)
mix = np.zeros(length)

def add(at, wave):
    i = round(at * rate) % length
    n = min(length - i, len(wave))
    mix[i:i+n] += wave[:n]
    mix[:len(wave)-n] += wave[n:]

def note(at, key, gain, pad=False):
    t = np.arange(rate * 9) / rate
    phase = 2 * np.pi * 440 * 2 ** ((key - 69) / 12) * t
    if pad:
        env = (1-np.exp(-t*1.6)) * np.exp(-t*.48)
        tone = .5*(np.sin(phase)+np.sin(phase*1.002))+.12*np.sin(phase*2)
    else:
        env = (1-np.exp(-t*44)) * np.exp(-t*1.18)
        tone = np.sin(phase)+np.exp(-t*3)*(.31*np.sin(phase*2.001)+.09*np.sin(phase*3.004))
    env[-rate:] *= np.linspace(1,0,rate)
    add(at, gain * env * tone)

chords = [(38,57,64,66),(35,54,62,69),(31,55,59,66),(33,52,59,62),
          (42,57,62,69),(35,54,61,64),(31,55,62,69),(33,52,59,64)]
phrases = [(73,74,78),(76,74),(71,69,66),(),(69,73,74),(76,73),(71,69),(),
           (78,81,76),(74,71),(69,66,67),(71,), (74,73,69),(66,64),(62,),()]
for i in range(32):
    start = i * bar
    chord = chords[(i//2 + (4 if i>=16 else 0))%8]
    if i%2 == 0:
        for j, key in enumerate(chord):
            note(start + .09*j, key, .32 if j==0 else .13, True)
        for j,key in enumerate(chord[1:]):
            note(start + beat*(.5+j*.52), key, .23)
    else:
        for j,key in enumerate(phrases[i//2]):
            note(start + beat*([0,1.45,2.05] if i%4==1 else [.45,1.05,2.5])[j],key,.32)
mix += .14*np.roll(mix, round(rate*.38)) + .07*np.roll(mix, round(rate*.69))
# A slow wash with each swell fading completely before it wraps.
t = np.arange(rate*10)/rate
score = mix
mix = np.zeros_like(score)
for start in np.arange(0,length/rate,6.8):
    noise = sosfilt(butter(2,[140,1350],fs=rate,btype='band',output='sos'),rng.standard_normal(len(t)))
    add(start, .092*noise*np.sin(t*np.pi/10)**3)
# Retain the original gain on the melody. Lower the surf alone by 4 dB.
peak = np.max(np.abs(score + mix))
mix = score + mix * 10**(-4/20)
path = Path(__file__).resolve().parents[1]/'assets/audio/shore.ogg'
subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(rate),'-ac','1','-i','-','-c:a','libvorbis','-q:a','3',str(path)],input=(mix*.8/peak).astype('<f4').tobytes(),check=True)

# Short pan hiss for the first flip, with scattered pops in the tail.
from scipy.io.wavfile import write
t = np.arange(rate) / rate
noise = sosfilt(butter(2,[700,3600],fs=rate,btype='band',output='sos'),rng.standard_normal(len(t)))
e = (1-np.exp(-t*60))*np.exp(-t*5)
for burst in rng.uniform(.03,.7,16):
    e += .32*np.exp(-((t-burst)/.004)**2)
write(path.with_name('sizzle.wav'),rate,(noise*e*11000).clip(-32767,32767).astype('int16'))
