import sys,subprocess,os,json
from playwright.sync_api import sync_playwright
import page
TOT=json.load(open('tl.json'))['S']['total'];FPS=30
def start(p):
    b=p.chromium.launch();g=b.new_page(viewport={'width':1920,'height':1080});g.on('pageerror',lambda e:print('ERR',str(e)[:400],flush=True));g.on('console',lambda m:print('LOG',m.text[:300]) if m.type=='error' else None)
    open('film.html','w').write(page.page());g.goto('file://'+os.path.abspath('film.html'));g.evaluate('document.fonts.ready');return g
if __name__=='__main__':
    with sync_playwright() as p:
        g=start(p)
        if sys.argv[1]=='stills':
            ts=[float(x) for x in sys.argv[2].split(',')]
            for f in os.listdir('st'): os.remove('st/'+f)
            for t in ts: g.evaluate('t=>frame(t)',t);g.screenshot(path=f'st/{t:06.2f}.jpg',type='jpeg',quality=80)
        else:
            j,m=int(sys.argv[2]),int(sys.argv[3]);n=int(TOT*FPS);a,z=n*j//m,n*(j+1)//m
            ff=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','image2pipe','-framerate',str(FPS),'-c:v','mjpeg','-i','-','-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-crf','18','-preset','veryfast','-threads','1',f'p{j}.tmp.mp4'],stdin=subprocess.PIPE)
            for i in range(a,z): g.evaluate('t=>frame(t)',i/FPS);ff.stdin.write(g.screenshot(type='jpeg',quality=92))
            ff.stdin.close();assert ff.wait()==0;os.rename(f'p{j}.tmp.mp4',f'p{j}.mp4')
