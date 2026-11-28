import os, re, json, sys, subprocess

# harvest.py <pods_dir> <out.json>
pods, outp = sys.argv[1], sys.argv[2]
SKIP = {'Headers', 'Local Podspecs', 'Target Support Files', 'Pods.xcodeproj', 'Manifest.lock'}
pat = re.compile(r'_OBJC_CLASS_\$_([A-Za-z0-9_]+)$')
cls = {}
for pod in sorted(os.listdir(pods)):
    if pod in SKIP:
        continue
    pdir = os.path.join(pods, pod)
    if not os.path.isdir(pdir):
        continue
    found = set()
    bins = subprocess.run(['find', pdir, '-type', 'f', '-path', '*framework*'],
                          capture_output=True, text=True).stdout.splitlines()
    for b in bins:
        base = os.path.basename(b)
        if '.' in base:
            continue
        parent = os.path.basename(os.path.dirname(b))
        if parent != base + '.framework':
          continue
        r = subprocess.run(['nm', b], capture_output=True, text=True)
        for ln in r.stdout.splitlines():
            m = pat.search(ln)
            if m and ' U ' not in ln:
                found.add(m.group(1))
    if found:
        cls[pod] = sorted(found)
json.dump(cls, open(outp, 'w'), indent=1)
print('pods with classes:', len(cls))
