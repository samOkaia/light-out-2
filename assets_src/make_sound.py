"""Sound from nothing: layered noise, tones and envelopes."""
import numpy as np, wave, os
SR = 44100; R = np.random.default_rng(3)
D = os.path.join(os.path.dirname(__file__), '..', 'game', 'assets', 'snd'); os.makedirs(D, exist_ok=True)
def save(name, x, peak=.8):
    x = x/np.abs(x).max()*peak
    with wave.open(os.path.join(D, name+'.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes())
    print(f'{name}.wav {len(x)/SR:.2f}s rms {20*np.log10(np.sqrt((x**2).mean())):.1f} dB')
t = np.arange(SR*2)/SR
buzz = sum(np.sin(2*np.pi*100*k*t)*a for k, a in [(1,.5),(2,1),(3,.35),(4,.5),(6,.25),(8,.12)])*(1+.15*np.sin(2*np.pi*3*t))
save('buzz', buzz, .3)
