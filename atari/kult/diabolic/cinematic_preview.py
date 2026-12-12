"""Render the cinematic at the nominal PAL cadence, with preview-only synth audio."""
from cinematic import frame,N
import numpy as np
from pathlib import Path
import tempfile,subprocess,wave,sys

def score(path):
    rate=44100
    t=np.arange(N*3528)/rate
    rng=np.random.default_rng(666)
    mix=np.zeros((len(t),2))
    def add(data,pan=0):
        mix[:,0]+=data*np.sqrt((1-pan)*.5)
        mix[:,1]+=data*np.sqrt((1+pan)*.5)
    def wave_at(f):
        return np.sin(np.cumsum(f*np.ones_like(t))*2*np.pi/rate)
    # A quiet minor-key pulse, a doppler pass and the alien's reply.
    for i,note in enumerate([55,65.406,49,41.203,55,49,41.203,55]):
        u=np.maximum(0,t-2*i)
        env=np.minimum(1,5*u)*np.exp(-1.3*u)
        add((wave_at(note)+.43*wave_at(note*2)+.18*wave_at(note*3))*env*.23)
    for center in (1.77,10.63):
        u=t-center
        env=np.exp(-u*u*1.9)
        noise=np.convolve(rng.normal(size=len(t)),np.ones(20)/20,'same')
        add(env*(.055*wave_at(145-70*np.tanh(u*2))+.28*noise),.84*np.tanh(3*u))
    # Eye reveal and rising charge, then the orb passing the camera.
    u=t-2.56
    add(.13*np.exp(-1.6*np.maximum(u,0))*(u>=0)*wave_at(38+40*np.exp(-5*np.abs(u))),.3)
    v=np.clip((t-3.10)/.98,0,1)
    add(.11*v**2*wave_at(135+795*v**3)*np.clip((4.12-t)*30,0,1),.6)
    u=t-4.91
    add(.16*np.exp(-u*u*22)*wave_at(210-127*np.tanh(u*9)),-.92*np.tanh(u*6))
    # Short hit before the final blast, then a low shock-wave tail.
    u=t-7.04
    add(.23*(u>=0)*np.exp(-14*abs(u))*wave_at(53+210*np.exp(-18*abs(u))),.46)
    u=t-8.05
    add(.19*np.exp(-u*u*3)*wave_at(50-15*np.tanh(u*4)),0)
    for start,f,pan in [(51,740,.6),(80,1510,-.55),(89,1680,-.55)]:
        u=np.maximum(t-start*.08,0)
        env=np.minimum(1,u*500)*np.exp(-7*u)
        tone=wave_at(f*np.exp(-6*u)+85)
        add(.24*env*(tone+.2*np.sign(tone)),pan)
    u=np.maximum(0,t-97*.08)
    noise=np.convolve(rng.normal(size=len(t)),np.ones(8)/8,'same')
    add(np.minimum(1,u*250)*np.exp(-2.2*u)*(.65*noise+.34*wave_at(43+95*np.exp(-9*u))),.35)
    for i,f in enumerate([110,164.81,220,261.63,329.63,493.88,659.26]):
        u=np.maximum(0,t-11.76-.22*i)
        add(.13*np.minimum(1,u*6)*np.exp(-.75*u)*(wave_at(f)+.28*wave_at(f*2.002)),.48*(-1)**i)
    mix*=np.clip((t[-1]-t)*2,0,1)[:,None]
    with wave.open(str(path),'wb') as w:
        w.setparams((2,2,rate,0,'NONE',''))
        w.writeframes((np.tanh(mix*1.45)*30000).astype('<i2').tobytes())

def export(output):
    with tempfile.TemporaryDirectory() as tmp:
        audio=Path(tmp)/'score.wav'
        score(audio)
        frames=[frame(t) for t in range(N)]
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','gray','-s','320x160',
            '-r','25/2','-i','-','-i',str(audio),'-vf','scale=1280:640:flags=neighbor',
            '-c:v','libx264','-threads','4','-preset','veryfast','-crf','12','-pix_fmt','yuv420p',
            '-c:a','aac','-b:a','192k','-movflags','+faststart',str(output)],check=True,
            input=b''.join(im.convert('L').tobytes() for im in frames))
        gif=[im.resize((640,320),0).convert('P') for im in frames]
        gif[0].save(output.with_suffix('.gif'),save_all=True,append_images=gif[1:],duration=80,loop=0,disposal=1)

if __name__=='__main__':export(Path(sys.argv[1]))
