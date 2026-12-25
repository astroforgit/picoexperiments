"""Bundle the Atari briefing text and pictures for offline editing."""
import base64
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'tools'))
from briefing import STORY, CREW, story_caption_row
from PIL import Image

def picture(name):
    data = (root / 'art/briefing' / (name + '.png')).read_bytes()
    return 'data:image/png;base64,' + base64.b64encode(data).decode('ascii')

roles = {pic: role for pic, _, role, _, _ in CREW}
slides = [dict(title=name, image=pic, group='Mission briefing', detail=roles.get(pic, ''),
               text=body, captionLines=2)
          for name, pic, body in STORY]
slides += [dict(title=name, image=pic, group='Pilot selection', detail=role + ' / ' + ship,
                text=body, captionLines=6)
           for pic, name, role, ship, body in CREW]
assets = {slide['image']: picture(slide['image']) for slide in slides}
data = json.dumps(dict(slides=slides, pictures=assets)).replace('<', r'\u003c')
template = (root / 'editor/briefing-template.html').read_text()
Path(sys.argv[1]).write_text(template.replace('BRIEFING_DATA', data), encoding='utf-8')
