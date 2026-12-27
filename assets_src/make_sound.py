"""Every sound from nothing: a transient, a body and a tail each. Prints length and loudness as a check."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt
SR = 44100; R = np.random.default_rng(3)
D = os.path.join(os.path.dirname(__file__), '..', 'game', 'assets', 'snd'); os.makedirs(D, exist_ok=True)
T = lambda s: np.arange(int(SR*s))/SR
N = lambda s: R.standard_normal(int(SR*s))
def bp(x, lo=None, hi=None, o=2):
    if lo and hi: return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
    return sosfilt(butter(o, lo or hi, 'high' if lo else 'low', fs=SR, output='sos'), x)
env = lambda t, a, d: np.minimum(t/a, 1)*np.exp(-np.maximum(t-a, 0)/d)
def sweep(t, f0, f1, k): return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t/k))/SR)
def room(x, s=.5, g=.25):
    ir = N(s)*np.exp(-T(s)/(s/5)); ir = bp(ir, 250, 3500); n = len(x)+len(ir)
    w = np.fft.irfft(np.fft.rfft(x, n)*np.fft.rfft(ir, n), n); y = np.zeros(n); y[:len(x)] += x; return y+w/np.abs(w).max()*np.abs(x).max()*g
def save(name, x, peak=.8, loop=False):
    if loop:
        f = SR//2; h = x[:f]*np.linspace(0,1,f)**.5+x[-f:]*np.linspace(1,0,f)**.5; x = np.concatenate([h, x[f:-f]])
    else: x[-400:] *= np.linspace(1,0,400)
    x = np.tanh(x/np.abs(x).max()*1.2); x = x/np.abs(x).max()*peak
    with wave.open(os.path.join(D, name+'.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes())
    print(f'{name:10s} {len(x)/SR:5.2f} s  loudness {20*np.log10(np.sqrt((x**2).mean())):6.1f} dB  peak {peak}')
t = T(4); save('buzz', bp(N(4), 90, 240)*.4+np.sin(2*np.pi*100*t)*.6+np.sin(2*np.pi*200*t)*.18, .25, True)   # soft hum, no harsh overtones
for i, k in enumerate((1, 1.08)):
    t = T(.5); save(f'shot{i}', room(N(.5)*env(t,.0005,.018)*1.3+bp(N(.5),hi=900)*env(t,.001,.07)*2.2+sweep(t,190*k,48,.03)*env(t,.001,.10)*1.6, .9, .30), .9)
t = T(.35); save('eshot', room(bp(N(.35),500,5000)*env(t,.0005,.03)*1.5+sweep(t,420,120,.02)*env(t,.001,.05), .7, .35), .7)
t = T(.06); save('dry', bp(N(.06),1500,6000)*env(t,.0005,.006), .4)
r = np.zeros(int(SR*1.1))
for at, f, d in ((0,900,.02),(.10,2200,.012),(.42,1500,.015),(.50,1700,.012),(.58,1600,.012),(.92,700,.03),(.94,2600,.01)):
    k = int(at*SR); t = T(.12); x = (bp(N(.12),f*.6,f*1.6)+.5*np.sin(2*np.pi*f*t))*env(t,.0005,d); r[k:k+len(x)] += x
save('reload', r, .45)
t = T(.42); save('slash', bp(N(.42),700,7000)*np.exp(-((t-.10)/.05)**2)+.5*np.sin(2*np.pi*(2400+500*np.sin(40*t))*t)*env(t,.05,.07)*.35, .6)
t = T(.4); save('grab', bp(N(.4),300,2600)*np.exp(-((t-.05)/.03)**2)+sweep(t,160,60,.05)*env(np.maximum(t-.08,0),.002,.06)*1.2+sum(np.sin(2*np.pi*f*t) for f in (1310,1970,2840))*env(np.maximum(t-.08,0),.001,.03)*.25, .7)
t = T(.45); save('throw', bp(N(.45),200,1800)*np.exp(-((t-.14)/.08)**2)+sweep(t,90,50,.1)*env(t,.03,.12), .6)
def shards(n, dur, lo, hi):
    o = np.zeros(int(SR*dur))
    for _ in range(n):
        a = int(R.exponential(dur/5)*SR); f = R.uniform(lo,hi); q = T(.15); x = np.sin(2*np.pi*f*q)*np.exp(-q/R.uniform(.008,.04))*R.uniform(.2,1)
        if a+len(x) < len(o): o[a:a+len(x)] += x
    return o
t = T(1.1); save('glass', shards(60,1.1,2200,8500)+bp(N(1.1),2500)*env(t,.0005,.05)*2.0, .7)
t = T(.5); save('wood', shards(14,.5,240,900)*1.5+bp(N(.5),200,2400)*env(t,.0005,.05)*2, .75)
for i in range(2): save(f'tin{i}', shards(7,.35,900+i*300,3400)+bp(N(.35),900,5000)*env(T(.35),.0005,.01), .45)
for i in range(4): t = T(.24); save(f'step{i}', bp(N(.24),hi=300+i*40)*env(t,.002,.022)*2+bp(N(.24),1400,5200)*env(np.maximum(t-.015,0),.008,.045)*.35, .35)
t = T(.3); save('hit', bp(N(.3),hi=700)*env(t,.0005,.03)*2+sweep(t,150,55,.03)*env(t,.001,.07), .8)
t = T(.5); save('dial', shards(20,.5,1800,5200)+bp(N(.5),hi=800)*env(t,.0005,.03)*2, .75)     # the face plate breaks
t = T(.45); save('hurt', bp(N(.45),hi=420)*env(t,.001,.09)*2+sweep(t,95,42,.08)*env(t,.002,.14), .8)
def tick(f): q = T(.07); return (np.sin(2*np.pi*f*q)+bp(N(.07),2000,7000)*.5)*np.exp(-q/.006)
x = np.zeros(int(SR*.62)); [x.__setitem__(slice(int(a*SR),int(a*SR)+int(SR*.07)), tick(f)[:int(SR*.07)]) for a, f in ((0,1900),(.16,1500),(.32,1900),(.48,1500))]; save('notice', x, .55)
t = T(.6); am = (np.sin(2*np.pi*9*t) > -.2); save('alert', room(bp(N(.6),500,2600)*.25*env(t,.01,.4)+np.sign(np.sin(2*np.pi*(620+160*(t>.22))*t))*am*env(t,.01,.35)*.35, .5, .2), .6)
t = T(.5); save('charge', np.sin(2*np.pi*np.cumsum(500+1500*(t/.5)**2)/SR)*(t/.5)**1.5*.5+bp(N(.5),3000,8000)*(t/.5)**2*.15, .32)
t = T(.9); save('drink', sweep(t,900,110,.35)*env(t,.05,.35)*.6+bp(N(.9),200,1500)*np.sin(np.pi*t/.9)**2*.8, .6)
t = T(1.6); save('blast', room(bp(N(1.6),hi=2500)*env(t,.004,.22)*2+sweep(t,240,32,.12)*env(t,.003,.45)*1.6+sum(np.sin(2*np.pi*f*t) for f in (523,784,1175))*env(t,.01,.5)*.2, 1.2, .3), .9)
t = T(.9); save('crack', shards(40,.9,900,4200)*1.2+sweep(t,300,60,.2)*env(t,.001,.2), .7)
t = T(.8); save('ember', sum(np.sin(2*np.pi*f*t)*env(np.maximum(t-d,0),.02,.22)*(t>d) for f, d in ((392,0),(587,.08),(784,.16))), .4)
def wh(s): 
    t = T(s); m = np.clip(np.sin(2*np.pi*3.1*t)*np.sin(2*np.pi*1.7*t+1)+.35, 0, 1); return (bp(N(s),900,1500)+bp(N(s),2300,3200)*.7+bp(N(s),4500,7000)*.3)*m*np.sin(np.pi*t/s)
save('whisper0', room(wh(1.3), 1.4, .5), .4); save('whisper1', room(wh(1.0), 1.4, .5), .4)
s = 9; t = T(s); rain = bp(N(s),900,9000)*.5+bp(N(s),200,900)*.25; d = np.zeros(len(t))
for _ in range(420):
    a = R.integers(0,len(d)-3000); q = np.arange(2000)/SR; d[a:a+2000] += np.sin(2*np.pi*R.uniform(900,4200)*q)*np.exp(-q/R.uniform(.002,.008))*R.uniform(.1,.9)
save('rain', rain*.35+d*.5, .30, True)
s = 16.5; t = T(s); dr = sum(np.sin(2*np.pi*f*t+p)*(.6+.4*np.sin(2*np.pi*r*t+p)) for f, r, p in ((55,.0625,0),(82.4,.125,1),(110,.0625,2),(130.8,.125,3),(164.8,.0625,4)))
save('drone', bp(dr+bp(N(s),60,300)*.3, hi=600), .35, True)
s = 8.5; t = T(s); pl = np.zeros(len(t))
for b in range(17):
    k = int(b*.5*SR); q = T(.4); x = sweep(q,110,49,.03)*np.exp(-q/.10)*(1 if b%4 in (0,3) else .5); n = min(len(x),len(pl)-k); pl[k:k+n] += x[:n]
    k += SR//4; x = bp(N(.1),3000,9000)*np.exp(-T(.1)/.012)*.25; n = min(len(x),len(pl)-k); pl[k:k+n] += x[:n] if n > 0 else 0
save('pulse', pl[:SR*8+SR//2]+0, .5, True)
