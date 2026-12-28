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
# things of the street (prop.gd, fixed.gd)
R = np.random.default_rng(41)
t = T(.55); save('chop', bp(N(.55),900,6000)*env(t,.0005,.012)*1.6+sweep(t,210,85,.04)*env(t,.001,.06)*1.5+shards(16,.55,300,1300)*1.1+bp(N(.55),600,3200)*env(np.maximum(t-.03,0),.004,.07)*.7, .8)     # through wood
t = T(.22); save('knock', sum(np.sin(2*np.pi*f*t)*env(t,.0008,k)*a for f, k, a in ((172,.035,1.),(318,.022,.6),(545,.012,.4)))+bp(N(.22),300,2200)*env(t,.0005,.012)*.8, .6)
t = T(.8); save('shear', bp(N(.8),1800,9000)*env(t,.002,.09)*1.2+sum(np.sin(2*np.pi*f*t*(1+.004*np.sin(60*t)))*env(t,.002,k)*a for f, k, a in ((1130,.20,.5),(1870,.14,.4),(2960,.10,.35),(4210,.06,.3)))+shards(9,.8,1500,4200)*.5, .7)   # through sheet metal
t = T(.45); g = (np.sin(2*np.pi*95*t+6*np.sin(17*t)) > -.35); save('rip', bp(N(.45),900,5200)*g*np.exp(-((t-.13)/.10)**2)+bp(N(.45),250,900)*env(t,.01,.08)*.5, .55)
t = T(.3); save('thud', bp(N(.3),hi=420)*env(t,.002,.045)*2+sweep(t,120,52,.04)*env(t,.002,.07)+bp(N(.3),800,2600)*env(t,.004,.03)*.25, .7)
t = T(1.1); save('clang', sum(np.sin(2*np.pi*f*t)*env(t,.0008,k)*a for f, k, a in ((233,.28,.8),(389,.24,.7),(612,.20,.6),(947,.13,.5),(1523,.09,.4),(2417,.05,.3)))+bp(N(1.1),700,4500)*env(t,.0005,.018)*1.4, .75)
s = 3.5; t = T(s); save('water', (bp(N(s),500,6500)*(.75+.25*bp(N(s),hi=9)/.02*.02)+bp(N(s),120,500)*.8), .45, True)

# street lamps: the Clasp bites, drains and crushes them; torn wires; the head falls in the street
def clang(fs, dur, d): q = T(dur); return sum(np.sin(2*np.pi*f*q+i)*np.exp(-q/(d/(1+i*.35))) for i, f in enumerate(fs))
t = T(.9); x = clang((212,337,561,893,1420), .9, .16)*.5+bp(N(.9),300,3200)*env(t,.001,.05)*1.6+shards(26,.9,2600,8000)*.6; k = int(.07*SR); x[k:] += (bp(N(.9),180,1500)*env(t,.004,.05)*(1+.8*np.sign(np.sin(2*np.pi*47*t))))[:-k]*1.1; save('lamp_bite', room(x, .6, .2), .75)
t = T(1.3); f = 1500*np.exp(-t/.55)+70; ph = 2*np.pi*np.cumsum(f)/SR; x = (np.sin(ph)+.45*np.sin(2*ph)+.25*np.sin(3.01*ph))*(.7+.3*np.sin(2*np.pi*50*t))*np.minimum(t/.12,1)*np.minimum((1.3-t)/.15,1); x += .9*np.sin(2*np.pi*50*t+1.5*np.sin(2*np.pi*100*t))*np.exp(-t/.7)*.5+bp(N(1.3),400,2600)*np.sin(np.pi*np.minimum(t/1.15,1))**2*(.6+.4*np.sin(2*np.pi*(9+14*t)*t))*.8; save('lamp_drain', x, .6)
t = T(.8); x = sweep(t,75,190,.02)*np.exp(-((t-.03)/.022)**2)*1.1+sweep(np.maximum(t-.05,0),130,38,.05)*env(np.maximum(t-.05,0),.002,.11)*(t>.05)*2+bp(N(.8),hi=900)*env(np.maximum(t-.05,0),.001,.04)*(t>.05)*2; x += shards(12,.8,1500,4200)*.22+clang((180,290,470), .8, .09)*.35; save('lamp_pop', x, .85)
t = T(.5); g = (N(.5) > 1.6)*np.exp(-t/.10); x = bp(g*N(.5),1200,9000)*3+np.sign(np.sin(2*np.pi*100*t))*bp(N(.5),1500,6000)*np.exp(-t/.07)*.9; save('lamp_zap', x, .5)
t = T(.5); f = 330+90*np.sin(2*np.pi*3.1*t)+60*t; x = np.sin(2*np.pi*np.cumsum(f)/SR+2.2*np.sin(2*np.pi*np.cumsum(f*1.51)/SR))*(np.sin(2*np.pi*33*t+3*t) > .1)*np.sin(np.pi*t/.5)**1.5; save('lamp_creak', bp(x,250,3800)+bp(N(.5),400,2000)*env(t,.001,.03)*.8, .5)
t = T(1.0); x = clang((118,241,398,655,1012,1730), 1.0, .22)+bp(N(1.0),hi=500)*env(t,.001,.05)*2.4+shards(30,1.0,1800,7000)*.5; k = int(.19*SR); x[k:] += .45*x[:-k]; save('lamp_fall', room(x, .6, .2), .8)
# ---- flesh
def crackle(dur, n, lo, hi, d0=.002, d1=.010, late=1.0):
    o = np.zeros(int(SR*dur))
    for _ in range(n):
        a = int(R.random()**late*dur*.92*SR); q = T(.05); x = bp(N(.05), lo, hi)*np.exp(-q/R.uniform(d0, d1))*R.uniform(.15, 1); m = min(len(x), len(o)-a); o[a:a+m] += x[:m]
    return o
def squelch(s, f0, f1, k): t = T(s); w = 1+.35*np.sin(2*np.pi*(23+9*np.sin(7*t))*t); return sweep(t*1., f0, f1, k)*env(t, .002, k*1.6)*w
for i in range(2):          # a blow into something wet: dull body, slap, spatter behind it
    t = T(.38); save(f'wet{i}', bp(N(.38),hi=520+i*90)*env(t,.0008,.028)*2.4+squelch(.38,230-i*40,62,.045)*1.1+bp(N(.38),900,3800)*env(np.maximum(t-.008,0),.003,.030)*.75+crackle(.38,16,1200,5200,late=1.6)*.45*np.exp(-t/.16), .8)
t = T(.75); m = np.abs(bp(N(.75),hi=34)); m = m/m.max(); save('rip', (bp(N(.75),1400,7800)*(.25+m)*1.2+crackle(.75,90,2200,8000,.0008,.003)*1.3)*np.minimum(t/.05,1)*np.exp(-np.maximum(t-.42,0)/.10), .55)   # cloth: many threads
t = T(.95); a = np.abs(bp(N(.95),hi=22)); a = a/a.max(); x = bp(N(.95),300,2100)*(.2+a)*np.minimum(t/.12,1)*np.exp(-np.maximum(t-.5,0)/.12)*1.6+crackle(.95,46,500,3200,.003,.012)*1.5+squelch(.95,120,70,.3)*.5
k = int(.52*SR); q = T(.95-.52+.01)[:len(x)-k]; x[k:] += (bp(N(1),hi=600)[:len(q)]*env(q,.001,.05)*3+sweep(q,150,45,.05)*env(q,.001,.10)*1.6); save('tear', x, .85)   # sinew gives strand by strand, then lets go
t = T(.42); x = np.zeros(len(t)); [x.__setitem__(slice(int(p*SR), None), x[int(p*SR):]+((bp(N(.42),700,5200)*1.6+np.sin(2*np.pi*f*t)*.8)*env(t,.0003,.007)+bp(N(.42),hi=420)*env(t,.0005,.03)*1.3)[:len(t)-int(p*SR)]*g) for p, f, g in ((0,410,1.),(.022,530,.7),(.058,340,.85))]; save('bone', room(x,.3,.12), .8)
t = T(.7); save('splash', bp(N(.7),500,4200)*env(t,.004,.06)*1.3+crackle(.7,70,900,4600,.002,.008,1.7)*1.1+sum(np.sin(2*np.pi*(f+900*np.maximum(t-d,0))*t)*env(np.maximum(t-d,0),.002,.018)*(t>d) for f, d in ((420,.05),(610,.13),(380,.21),(720,.30),(500,.41)))*.35, .65)
t = T(.16); save('drip', np.sin(2*np.pi*np.cumsum(620+1500*np.exp(-t/.012)*-.3+2600*t)/SR)*env(t,.0015,.020)+bp(N(.16),1500,6000)*env(t,.0005,.004)*.35, .4)
# ---- the eight kinds, part b (fuseman, ticker, stoker, foreman)
t = T(2.0); save('fuse', bp(N(2.0),2600,9500)*(.55+.45*np.abs(bp(N(2.0),hi=30))/.03*.5)+crackle(2.0,150,1500,7000,.0006,.003,1.0)*1.6, .45, True)      # burning cord: hiss and spit
t = T(.09); save('tick', (np.sin(2*np.pi*2350*t)+.6*np.sin(2*np.pi*3870*t)+.35*np.sin(2*np.pi*1180*t))*env(t,.0004,.006)+bp(N(.09),1800,8000)*env(t,.0003,.003)*1.4+(np.sin(2*np.pi*1500*np.maximum(t-.03,0))*env(np.maximum(t-.03,0),.0004,.005))*(t>.03)*.6, .5)      # escapement: tick and its drop
t = T(.75); x = np.minimum(t/.05,1)*np.exp(-np.maximum(t-.55,0)/.05); f = 2350+130*np.sign(np.sin(2*np.pi*27*t)); save('whistle', room((np.sin(2*np.pi*np.cumsum(f)/SR)+.35*np.sin(2*np.pi*np.cumsum(f*1.06)/SR)+bp(N(.75),1800,5200)*.8)*x, .9, .3), .6)      # a pea whistle
t = T(.55); save('stomp', sweep(t,88,34,.05)*env(t,.003,.13)*2.2+bp(N(.55),hi=260)*env(t,.002,.06)*2.2+clang((151,263,418), .55, .10)*.30+shards(7,.55,700,2600)*.12, .9)      # iron boots on wet stone
t = T(1.1); save('steam', bp(N(1.1),900,7500)*np.minimum(t/.02,1)*np.exp(-t/.30)+bp(N(1.1),250,900)*env(t,.01,.12)*.8, .55)      # a valve lets go
