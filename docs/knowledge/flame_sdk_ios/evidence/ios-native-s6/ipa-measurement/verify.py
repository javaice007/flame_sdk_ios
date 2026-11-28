import os, sys, json, subprocess

sample, app = sys.argv[1], sys.argv[2]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
res = os.path.join(root, 'results')
macho = os.path.join(app, 'SizeProbe')
tokens = json.load(open(os.path.join(res, 'tokens.json')))[sample]
markers = json.load(open(os.path.join(res, 'markers-%s.json' % sample)))
excl = json.load(open(os.path.join(res, 'markers-excluded.json')))
r = subprocess.run(['nm', macho], capture_output=True, text=True)
syms = set()
for ln in r.stdout.splitlines():
    if '_OBJC_CLASS_$_' in ln and ' U ' not in ln:
        syms.add(ln.split('_OBJC_CLASS_$_')[1].split()[0])
str_r = subprocess.run(['strings', macho], capture_output=True, text=True)
stext = str_r.stdout
SYS = ('NS', 'UI', 'CA', 'CF', 'CG', 'CL', 'SF', 'UN', 'AV', 'WK', 'PH', 'BS')
def podsyms(name):
    return not name.startswith(SYS)
def hit(name):
    return (name in syms) or (name in stext)

fails = []
print('pod,expect,result')
for pod, expect in tokens['pods'].items():
    if expect == 'present':
        cls = [c for c in markers.get(pod, []) if podsyms(c)]
        ok = any(hit(c) for c in cls)
    else:
        cls = [c for c in excl.get(pod, []) if podsyms(c)]
        ok = not any(hit(c) for c in cls)
    state = 'PASS' if ok else 'FAIL'
    if not ok:
        fails.append(pod)
    print('%s,%s,%s' % (pod, expect, state))
print('FAIL_PODS=' + ','.join(fails) if fails else 'FAIL_PODS=NONE')
sys.exit(1 if fails else 0)
