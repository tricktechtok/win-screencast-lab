import sys, xml.etree.ElementTree as ET
# print the checked state (and bounds) of the first node matching a text/content-desc substring
path, want = sys.argv[1], sys.argv[2].lower()
try:
    root = ET.parse(path).getroot()
except Exception:
    sys.exit(2)
for n in root.iter('node'):
    t = (n.get('text') or '').lower()
    d = (n.get('content-desc') or '').lower()
    if want in t or want in d:
        print(n.get('checked'), n.get('bounds'))
        sys.exit(0)
sys.exit(1)
