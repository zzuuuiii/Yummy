# Yummy's capture sounds, synthesized (run with numpy and scipy, then convert to .caf with afconvert)
import numpy as np, wave
from scipy.signal import butter, sosfilt
SR=48000; rng=np.random.default_rng(7)
def t(d): return np.arange(int(SR*d))/SR
def env(d, a=0.002, k=30): x=t(d); return np.minimum(x/a,1)*np.exp(-x*k)
def bp(x, lo, hi, o=2): return sosfilt(butter(o,[lo,hi],'bandpass',fs=SR,output='sos'),x)
def lp(x, f): return sosfilt(butter(2,f,'lowpass',fs=SR,output='sos'),x)
def pad(x, n): return np.pad(x,(0,max(0,n-len(x))))
def mix(*parts):
    n=max(len(p)+int(o*SR) for o,p in parts); y=np.zeros(n)
    for o,p in parts: i=int(o*SR); y[i:i+len(p)]+=p
    return y
def room(x, d=0.35, amt=0.12):
    # short, soft room: convolution with decaying low-passed noise (stereo)
    out=[]
    for s in (1,2):
        ir=lp(rng.standard_normal(int(SR*d)),6000)*np.exp(-t(d)*14); ir/=np.abs(ir).sum()/6
        w=np.convolve(x,ir)[:len(x)+int(SR*d)]
        out.append(pad(x,len(w))+amt*w)
    return np.stack(out,1)
def tone(f, d, k, harm=((1,1),)):
    x=t(d); return sum(a*np.sin(2*np.pi*f*h*x) for h,a in harm)*env(d,0.0015,k)
def save(name, x):
    # As loud as the system screenshot sound: RMS of the loudest 100 ms at 0.033 (screenshot: 0.037)
    m=x if x.ndim==1 else x.mean(axis=1); n=4800
    rms=max(np.sqrt(np.mean(m[i:i+n]**2)) for i in range(0,max(1,len(m)-n),240))
    x=x*(0.033/rms)
    x=x/max(1,np.abs(x).max()/0.9)
    fade=int(SR*0.01); x[-fade:]*=np.linspace(1,0,fade)[:,None] if x.ndim>1 else np.linspace(1,0,fade)
    if x.ndim==1: x=np.stack([x,x],1)
    w=wave.open(name,'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((x*32767).astype('<i2').tobytes()); w.close()

# Glass: bright, glassy strike, very short
g=tone(2637,0.35,22,((1,1),(2.76,0.35),(5.4,0.12)))
save('Glass.wav', room(g+0.15*bp(rng.standard_normal(len(g)),3000,9000)*env(len(g)/SR,0.0005,400)))

# Shutter: two muted clicks like a quiet camera shutter
def click(f0, k=180, dur=0.06):
    n=bp(rng.standard_normal(int(SR*dur)),1500,7000)*env(dur,0.0004,k)
    body=tone(f0,dur,90)*0.5
    return n+body
save('Shutter.wav', room(mix((0,click(520)),(0.055,0.7*click(430,220)))))

# Paper: a short rustle ending in a soft click, like lifting a note
d=0.16; sw=bp(rng.standard_normal(int(SR*d)),2500,10000)*np.sin(np.pi*t(d)/d)**2*0.35
save('Paper.wav', room(mix((0,sw),(0.13,click(700,260,0.05)))))

# Drop: a short tone gliding down
d=0.12; x=t(d); f=1500*np.exp(-x*9)+500; ph=2*np.pi*np.cumsum(f)/SR
save('Drop.wav', room(np.sin(ph)*env(d,0.001,32)))

# Chime: two quick bright notes a fifth apart
k=lambda f: tone(f,0.3,24,((1,1),(3.0,0.12),(4.2,0.05)))
save('Chime.wav', room(mix((0,0.8*k(1318.5)),(0.07,k(1975.5))),amt=0.18))

# Wood: dry, warm strike like a marimba
m=tone(784,0.25,28,((1,1),(4.0,0.25),(9.9,0.06)))
save('Wood.wav', room(m))

# Error: two soft, low notes going down, for "no text found"
e=lambda f: tone(f,0.22,26,((1,1),(2.0,0.18),(3.0,0.05)))
save('Error.wav', room(mix((0,e(523.3)),(0.11,0.9*e(392.0))),amt=0.15))
