"""Makes models/tanker.glb from the printable Tanker (3D Builds design, exported as .json).
It leaves out what can't be seen, thins the rest, and joins it into one piece for each joint. Toy size in metres,
Y up, facing +Z. Arms at zero rotation hang straight down. The treads are made in scripts/tanker_model.gd.
Needs: pip install numpy trimesh embreex meshoptimizer
Usage: python3 tools/make_tanker.py mech.json models/tanker.glb"""
import json, sys, base64, struct
import numpy as np
import meshoptimizer, trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector
d = json.load(open(sys.argv[1]))
J = {j['name']: j for j in d['joints']}
NAMES = {'#b8541d':('Paint',.45,.55),'#3a3d43':('Dark',.5,.55),'#d8c79b':('Bone',.1,.6),'#7b8089':('Steel',.75,.4),'#33353a':('Track',.2,.8),'#bfeaf5':('Lens',.0,.15),'#1b2433':('Glass',.3,.15)}
pt = lambda n: np.array(J[n]['axis'][0], float)
c = lambda b: np.array(b, float)
nodes = {}   # name: (parent, pivot in CAD mm, resting angle about X)
def node(n, parent, pivot, ang=0.0): nodes[n] = (parent, c(pivot), ang)
node('Chassis', None, [0,0,0]); node('Hull', 'Chassis', pt('waist_turn')); node('Blaster', 'Hull', pt('blaster_turn')+[0,0,14.5])
WH = {'front':(-50,15),'rear':(50,15),'top':(5,66.4),'a':(-25,11.8),'b':(0,11.8),'c':(25,11.8)}
for s, x in (('left',1),('right',-1)):
    S = s.capitalize()
    node('Track'+S, 'Chassis', [x*42.85,0,0])
    for k,(y,z) in WH.items(): node('Wheel'+k.capitalize()+S, 'Track'+S, [x*42.5,y,z])
    a = J['shoulder_'+s]['value']*x; e = J['elbow_'+s]['value']*x
    node('UpperArm'+S, 'Hull', pt('shoulder_'+s), a); node('Forearm'+S, 'UpperArm'+S, pt('elbow_'+s), e)
def where(n):
    S = 'Left' if n.endswith('left') else 'Right'
    b = n.rsplit('_',1)[0]
    if b in ('out_front','in_front','axle_front','out_rear','in_rear','axle_rear','out_top','in_top','axle_top','out_a','in_a','axle_a','out_b','in_b','axle_b','out_c','in_c','axle_c'):
        return 'Wheel'+b.split('_')[1].capitalize()+S
    if b in ('track','frame','armour'): return 'Track'+S
    if b in ('upper_arm','elbow_cap'): return 'UpperArm'+S
    if b in ('forearm','claw'): return 'Forearm'+S
    if n in ('blaster','emitter','glow','blaster_cap'): return 'Blaster'
    if n in ('chassis','waist') or b == 'lamp': return 'Chassis'
    return 'Hull'
def rx(a): a=np.radians(a); return np.array([[1,0,0],[0,np.cos(a),-np.sin(a)],[0,np.sin(a),np.cos(a)]])
def total(n):  # angle that the resting pose has turned this node, with its parents
    p, _, a = nodes[n]; return a + (total(p) if p else 0)
ERROR = .12   # mm: how far the lighter surface may stray (0.12 mm is under 4 mm in the game)
rng = np.random.default_rng(1)
def ball(n):
    k = np.arange(n)+.5; z = 1-2*k/n; a = np.pi*(1+5**.5)*k; r = np.sqrt(1-z*z)
    return np.stack([r*np.cos(a), r*np.sin(a), z], 1)
RAYS = ball(160)
def seen(v, i, ray):
    """Which triangles can be seen from outside past the pieces that always move with them."""
    t = v[i]; n = np.cross(t[:,1]-t[:,0], t[:,2]-t[:,0]); L = np.linalg.norm(n, axis=1); n /= np.maximum(L, 1e-12)[:,None]
    out = np.zeros(len(i), bool)
    for w in ([1/3,1/3,1/3],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]):
        p = (t*np.array(w)[None,:,None]).sum(1)+n*.01
        for d in RAYS:
            todo = np.nonzero(~out & (n@d > .02))[0]
            if len(todo): out[todo[~ray.intersects_any(p[todo], np.tile(d, (len(todo),1)))]] = True
    return out
def lighter(v, i, stray):
    """Fewer triangles for the game, then flat faces and smooth curves again (edges sharper than 35 degrees stay sharp)."""
    u, back = np.unique(np.round(v, 3), axis=0, return_inverse=True); i = back.reshape(-1)[i]
    i = i[(i[:,0]!=i[:,1])&(i[:,1]!=i[:,2])&(i[:,0]!=i[:,2])]
    if stray:
        u = np.ascontiguousarray(u, 'f4'); src = np.ascontiguousarray(i.ravel(), 'u4'); dst = np.zeros_like(src)
        n = meshoptimizer.simplify(dst, src, u, target_index_count=3, target_error=stray, options=meshoptimizer.SIMPLIFY_ERROR_ABSOLUTE)
        i = dst[:n].reshape(-1,3).astype(int)
    u = u.astype(float); f = np.cross(u[i[:,1]]-u[i[:,0]], u[i[:,2]]-u[i[:,0]]); L = np.linalg.norm(f, axis=1)
    ok = L > 1e-9; i, f, L = i[ok], f[ok], L[ok]; n = f/L[:,None]
    at = [[] for _ in u]
    for t, tri in enumerate(i):
        for k in tri: at[k].append(t)
    V, Q, I, seen = [], [], [], {}
    for t, tri in enumerate(i):
        for k in tri:
            near = [m for m in at[k] if n[m]@n[t] > .82]; q = f[near].sum(0); q /= np.linalg.norm(q)
            key = (k, *np.round(q, 2))
            if key not in seen: seen[key] = len(V); V.append(u[k]); Q.append(q)
            I.append(seen[key])
    return np.array(V), np.array(Q), np.array(I).reshape(-1,3)
DROP = ('lock_', 'track_')    # the lock pins are hidden, and the game makes its own moving treads
RAISE = 6                      # mm: the game's gun turns up and down, so it needs a longer post
geo = {}; raw = {}
for b in d['bodies']:
    n = b['id'].split('#')[1]
    if n.startswith(DROP): continue
    s = d['shapes'][b['shape']]; M = np.array(b['matrix'],float).reshape(4,4).T
    v = np.frombuffer(base64.b64decode(s['positions']),'<f4').reshape(-1,3).astype(float)
    i = np.frombuffer(base64.b64decode(s['indices']),'<u4').reshape(-1,3)
    v = v@M[:3,:3].T+M[:3,3]
    if n == 'blaster_post': v[v[:,2]>147, 2] += RAISE
    if n in ('blaster','emitter','glow','blaster_cap'): v = v+[0,0,RAISE]
    if np.linalg.det(M[:3,:3])<0: i = i[:,::-1]
    raw.setdefault(where(n), []).append((n, b['color'].lower(), v, i))
for w, parts in raw.items():
    o = 0; V = []; I = []
    for _, _, v, i in parts: V.append(v); I.append(i+o); o += len(v)
    ray = RayMeshIntersector(trimesh.Trimesh(np.vstack(V), np.vstack(I), process=False))
    R = rx(total(w))
    for n, col, v, i in parts:
        k = seen(v, i, ray); was = len(i); v, q, i = lighter(v, i[k], .3 if n.startswith('in_') else .08 if n.startswith('out_') else ERROR)
        print(f'{w:16}{n:20}{was:6}{k.sum():6}{len(i):6}')
        geo.setdefault(w,{}).setdefault(col,[]).append(((v-nodes[w][1])@R, q@R, i))
G = np.array([[1,0,0],[0,0,1],[0,-1,0]],float)   # CAD to glTF
blob=bytearray(); views=[]; acc=[]; meshes=[]; out=[]; idx={}
def add(a, target, comp, typ, mm=False):
    raw=a.tobytes(); views.append({'buffer':0,'byteOffset':len(blob),'byteLength':len(raw),'target':target}); blob.extend(raw)
    while len(blob)%4: blob.append(0)
    x={'bufferView':len(views)-1,'componentType':comp,'count':len(a) if a.ndim>1 else a.size,'type':typ}
    if mm: x['min']=a.min(0).tolist(); x['max']=a.max(0).tolist()
    acc.append(x); return len(acc)-1
cols=[k for k in NAMES]; lin=lambda h:[(((int(h[k:k+2],16)/255)+.055)/1.055)**2.4 for k in (1,3,5)]
mats=[{'name':NAMES[k][0],'pbrMetallicRoughness':{'baseColorFactor':lin(k)+[1],'metallicFactor':NAMES[k][1],'roughnessFactor':NAMES[k][2]}} for k in cols]
tris=0
for n,(p,piv,a) in nodes.items():
    pr=[]
    for col,L in geo[n].items():
        o=0; V=[];Q=[];I=[]
        for v,q,i in L: V.append(v);Q.append(q);I.append(i+o);o+=len(v)
        V=(np.vstack(V)@G.T*.001).astype('<f4');Q=(np.vstack(Q)@G.T).astype('<f4');I=np.vstack(I).astype('<u4').ravel(); tris+=len(I)//3
        pr.append({'attributes':{'POSITION':add(V,34962,5126,'VEC3',True),'NORMAL':add(Q,34962,5126,'VEC3')},'indices':add(I,34963,5125,'SCALAR'),'material':cols.index(col)})
    meshes.append({'name':n,'primitives':pr})
    off=piv-(nodes[p][1] if p else 0)
    if p: off=rx(total(p)).T@off
    h=np.radians(a)/2; out.append({'name':n,'mesh':len(meshes)-1,'translation':(G@off*.001).tolist(),'rotation':[float(np.sin(h)),0,0,float(np.cos(h))]}); idx[n]=len(out)-1
for n,(p,_,_) in nodes.items():
    if p: out[idx[p]].setdefault('children',[]).append(idx[n])
g={'asset':{'version':'2.0','generator':'to_glb.py'},'scene':0,'scenes':[{'name':'TrackMech','nodes':[idx['Chassis']]}],'nodes':out,'meshes':meshes,'materials':mats,'accessors':acc,'bufferViews':views,'buffers':[{'byteLength':len(blob)}]}
js=json.dumps(g,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
open(sys.argv[2],'wb').write(struct.pack('<III',0x46546C67,2,28+len(js)+len(blob))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(blob),0x4E4942)+bytes(blob))
print(len(nodes),'pieces',tris,'triangles',{n:sum(len(i) for L in geo[n].values() for _,_,i in L) for n in nodes})
