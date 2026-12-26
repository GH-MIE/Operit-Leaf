from pathlib import Path
import base64,json,re,sys,zlib
source,target=map(Path,sys.argv[1:])
icons={name:[box,path] for name,box,path in re.findall(r'<symbol id="i-([^\"]+)" viewBox="([^\"]+)"><path fill="currentColor" d="([^\"]+)"',source.read_text()) if name not in ['menu','terminal-fill','public-fill']}
encoded=base64.b64encode(zlib.compress(json.dumps(icons,separators=(',',':')).encode(),9)).decode()
target.write_text(re.sub(r"const _glyphData\s*=\s*'[^']*';",lambda _:"const _glyphData = '"+encoded+"';",target.read_text()))
