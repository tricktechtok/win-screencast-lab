import sys, re, xml.etree.ElementTree as ET

path, want, mode = sys.argv[1], sys.argv[2].lower(), sys.argv[3]
try:
    root = ET.parse(path).getroot()
except Exception:
    sys.exit(1)
for n in root.iter('node'):
    text = (n.get('text') or '').lower()
    desc = (n.get('content-desc') or '').lower()
    rid = (n.get('resource-id') or '').lower()
    hit = (want in rid) if mode == 'id' else (want in text or want in desc)
    if hit:
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m:
            x1, y1, x2, y2 = map(int, m.groups())
            print((x1 + x2) // 2, (y1 + y2) // 2)
            sys.exit(0)
sys.exit(1)
