"""Loopback-only editor for the six Rumcajs Nexus areas."""
import hashlib
import io
import json
import os
import subprocess
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FILES = ROOT / 'editor'
LEVELS = ROOT / 'nexus/levels.json'
REFERENCE = json.loads((ROOT / 'insp/neatonexus/levels.json').read_text())
sys.path.insert(0, str(ROOT / 'nexus'))
from terrain import rasterize
from playbuild import build_preview

def validate(area, records):
    if not isinstance(records, list) or not records or records[0] != REFERENCE[area][0]:
        raise ValueError('Keep the original area bounds.')
    kinds = []
    for row in records[1:]:
        if not isinstance(row,list) or not row or any(type(v) != int for v in row):
            raise ValueError('Invalid object record.')
        k = row[0]
        if k not in (*range(1,21), *range(64,94)) or len(row) != (5 if k < 70 else 3):
            raise ValueError('Invalid object type or size.')
        if not (0 <= row[1] <= 256 and 0 <= row[2] <= 128 and all(1 <= n <= 255 for n in row[3:])):
            raise ValueError('An object coordinate or dimension is out of range.')
        kinds.append(k)
    limits = [(range(64,94),248,'objects'), ((68,69,*range(79,94)),90,'moving actors'),
              ((68,69),24,'moving platforms'), ((70,71,72),16,'switches'), ((73,),8,'keys'), ((72,),8,'locks')]
    for group,limit,name in limits:
        if sum(k in group for k in kinds)>limit:
            raise ValueError(f'Area {area+1} exceeds the game limit of {limit} {name}.')

def project():
    data = LEVELS.read_bytes()
    return {'levels':json.loads(data),'revision':hashlib.sha256(data).hexdigest()}

def png(im):
    stream=io.BytesIO()
    im.save(stream,format='PNG')
    return stream.getvalue()

class Editor(BaseHTTPRequestHandler):
    def send_data(self,data,kind,status=200):
        self.send_response(status)
        self.send_header('Content-Type',kind)
        self.send_header('Content-Length',str(len(data)))
        self.send_header('Cache-Control','no-store')
        self.end_headers()
        self.wfile.write(data)

    def obj(self,data,status=200):
        self.send_data(json.dumps(data).encode(),'application/json',status)

    def do_GET(self):
        files={'/':('index.html','text/html'),'/app.js':('app.js','application/javascript'),'/style.css':('style.css','text/css')}
        for name in ('cpu6502','vbxe','player','solver'):
            files['/'+name+'.js']=(name+'.js','application/javascript')
        files['/tested-routes']=('tested-routes.html','text/html')
        files['/tested-routes.json']=('tested-routes.json','application/json')
        if self.path in files:
            name,kind=files[self.path]
            self.send_data((FILES/name).read_bytes(),kind+'; charset=utf-8')
        elif self.path=='/project':self.obj(project())
        elif self.path=='/tiles.png':self.send_data((ROOT/'sprites/game-tiles.png').read_bytes(),'image/png')
        elif self.path=='/secret-faces.png':self.send_data((ROOT/'sprites/secret-faces.png').read_bytes(),'image/png')
        elif self.path=='/icons.png':self.send_data((ROOT/'sprites/game-icons.png').read_bytes(),'image/png')
        elif self.path=='/enemies.png':self.send_data((ROOT/'sprites/woodland-creatures.png').read_bytes(),'image/png')
        elif self.path=='/hazards.png':self.send_data((ROOT/'sprites/hazards.png').read_bytes(),'image/png')
        elif self.path=='/humans.png':self.send_data((ROOT/'sprites/opponents.png').read_bytes(),'image/png')
        elif self.path=='/forest.png':self.send_data((ROOT/'forest.png').read_bytes(),'image/png')
        elif self.path=='/rumcajs.xex':self.send_data((ROOT/'rumcajs.xex').read_bytes(),'application/octet-stream')
        else:self.send_error(404)

    def do_POST(self):
        port=self.server.server_port
        host=self.headers.get('Host','')
        if host not in (f'localhost:{port}',f'127.0.0.1:{port}') or self.headers.get('Origin',f'http://{host}')!=f'http://{host}':
            return self.send_error(403)
        if self.headers.get_content_type()!='application/json':return self.send_error(415)
        try:
            length=int(self.headers.get('Content-Length',0))
            if not 0<length<=1000000:raise ValueError('Invalid request size.')
            body=json.loads(self.rfile.read(length))
            if self.path=='/preview':
                area=body['area']
                if type(area)!=int or not 0<=area<6:raise ValueError('Unknown area.')
                validate(area,body['records'])
                return self.send_data(rasterize(body['records'],area),'application/octet-stream')
            if self.path in ('/play','/solve','/cave-demo'):
                levels,area=body['levels'],1 if self.path=='/cave-demo' else body['area']
                if type(area)!=int or not 0<=area<6 or not isinstance(levels,list) or len(levels)!=6:
                    raise ValueError('Select a valid area for the playtest.')
                for i,records in enumerate(levels):validate(i,records)
                return self.send_data(build_preview(ROOT,levels,area,solve=self.path!='/play',cave_demo=self.path=='/cave-demo'),'application/octet-stream')
            if self.path not in ('/save','/build'):return self.send_error(404)
            if body['revision']!=project()['revision']:
                return self.obj({'error':'The project was changed elsewhere. Reload before saving.'},409)
            levels=body['levels']
            if not isinstance(levels,list) or len(levels)!=6:raise ValueError('Six areas are required.')
            for i,records in enumerate(levels):validate(i,records)
            data=json.dumps(levels,separators=(',',':')).encode()
            if data!=LEVELS.read_bytes():
                with tempfile.NamedTemporaryFile(dir=LEVELS.parent,delete=False) as f:
                    f.write(data)
                os.replace(f.name,LEVELS)
            result={'revision':hashlib.sha256(data).hexdigest()}
            if self.path=='/build':
                run=subprocess.run(['./build.sh'],cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
                if run.returncode:result['error']='Levels saved. Build failed. '+run.stdout[-1600:]
            return self.obj(result)
        except (ValueError,TypeError,KeyError,IndexError,subprocess.TimeoutExpired) as exc:self.obj({'error':str(exc)},400)

if __name__=='__main__':
    port=int(sys.argv[1]) if len(sys.argv)>1 else 8743
    print(f'Rumcajs level editor at http://localhost:{port}',flush=True)
    HTTPServer(('127.0.0.1',port),Editor).serve_forever()
