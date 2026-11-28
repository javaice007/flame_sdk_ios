import os, sys, json, hashlib, subprocess

app, ipa = sys.argv[1], sys.argv[2]

def walk_bytes(p):
    t = 0
    for r, d, fs in os.walk(p):
        for f in fs:
            fp = os.path.join(r, f)
            if os.path.islink(fp):
                continue
            t += os.path.getsize(fp)
    return t

def sha(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()

rec = {}
rec['app_files_bytes'] = walk_bytes(app)
macho = os.path.join(app, 'SizeProbe')
rec['macho_bytes'] = os.path.getsize(macho) if os.path.exists(macho) else 0
rec['macho_sha256'] = sha(macho) if os.path.exists(macho) else ''
rec['ipa_bytes'] = os.path.getsize(ipa)
rec['ipa_sha256'] = sha(ipa)
rec['frameworks'] = {}
fw = os.path.join(app, 'Frameworks')
if os.path.isdir(fw):
    for n in sorted(os.listdir(fw)):
        rec['frameworks'][n] = walk_bytes(os.path.join(fw, n))
rec['bundles'] = {}
res = subprocess.run(['find', app, '-type', 'd', '-name', '*.bundle', '-maxdepth', '3'],
                     capture_output=True, text=True)
for b in res.stdout.splitlines():
    rec['bundles'][os.path.basename(b)] = walk_bytes(b)
print(json.dumps(rec, indent=2))
