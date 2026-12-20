"""Rebuild the in-game Roche 17 mesh from the supplied Sketchfab GLB.
Run python bake_roche.py [path_to_source.glb] with NumPy and Pillow.
The original is a scan by yannhautevelle, CC BY 4.0. See ../README.md.
"""
from pathlib import Path
import io, json, sys, struct
import numpy as np
from PIL import Image

source = Path(sys.argv[1]) if len(sys.argv)>1 else Path.home()/'Downloads/td_n6_-_roche_n17.glb'
out = Path(__file__).resolve().parents[1]/'roche17'
out.mkdir(exist_ok=True)
with source.open('rb') as f:
    assert f.read(4)==b'glTF'
    f.seek(12)
    size,tag=struct.unpack('<II',f.read(8))
    doc=json.loads(f.read(size))
    f.read(8)
    data=f.read()
def view(i):
    v=doc['bufferViews'][i]
    a=v.get('byteOffset',0)
    return memoryview(data)[a:a+v['byteLength']]
def read(i):
    a=doc['accessors'][i]
    n={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(view(a['bufferView']),'<u4' if a['componentType']==5125 else '<f4',
                         a['count']*n,a.get('byteOffset',0)).reshape(-1,n)
def normalized(p):
    return p/np.maximum(np.linalg.norm(p,axis=-1,keepdims=True),1e-8)

# Resample the entire scan on a cube about its center, keeping the outermost hit.
# The six charts share the same samples along edges and can be decimated independently.
P=[]; N=[]; UV=[]; M=[]
for m in doc['meshes']:
    p=m['primitives'][0]
    a=p['attributes']
    idx=read(p['indices']).reshape(-1,3)
    P.append(read(a['POSITION'])[idx]); N.append(read(a['NORMAL'])[idx])
    UV.append(read(a['TEXCOORD_0'])[idx]); M.append(np.full(len(idx),p['material']))
P=np.concatenate(P)[:,:,[0,2,1]]*[1,-1,1]
N=np.concatenate(N)[:,:,[0,2,1]]*[1,-1,1]
UV=np.concatenate(UV)
M=np.concatenate(M)
lo=P.min(axis=(0,1)); hi=P.max(axis=(0,1))
unit=(hi-lo)*0.5
P=(P-(hi+lo)/2)/unit
N=normalized(N*unit)
print('triangles',len(P),'original bounds',lo,hi,flush=True)
tile=1024
pad=16
R=tile-2*pad
albedo=np.zeros((tile*2,tile*3,3),np.uint8)
normals=np.zeros_like(albedo)
V=[]; VN=[]; VT=[]; F=[]
div=16
# Build a perspective-correct triangle raster for each chart in batches of similar areas.
def raster(bounds, z, tri):
    owner=np.full((tile,tile),-1,np.int32)
    inv=np.full_like(owner,np.inf,dtype=float)
    xmin,ymin,xmax,ymax=bounds.T
    width=xmax-xmin+1; height=ymax-ymin+1
    area=width*height
    order=np.argsort(area)
    while len(order):
        limit=min(10000,len(order))
        limit=min(limit,np.searchsorted(area[order[:limit]]*np.arange(1,limit+1),400000)+1)
        ind=order[:limit];order=order[limit:]
        j,k=np.where(np.arange(area[ind].max())<area[ind,None])
        idx=ind[j]
        x=xmin[idx]+k%width[idx]; y=ymin[idx]+k//width[idx]
        a,b,c=tri[idx].transpose(1,0,2)
        u=b-a; v=c-a; q=np.stack((x,y),1)-a
        det=u[:,0]*v[:,1]-u[:,1]*v[:,0]
        det[abs(det)<1e-12]=np.nan
        l=(q[:,0]*v[:,1]-q[:,1]*v[:,0])/det
        t=(u[:,0]*q[:,1]-u[:,1]*q[:,0])/det
        w=np.stack((1-l-t,l,t),1)
        valid=w.min(axis=1)>=-1e-6
        x=x[valid];y=y[valid];idx=idx[valid]
        depth=(w[valid]/z[idx]).sum(axis=1)
        np.minimum.at(inv,(y,x),depth)
        win=depth<=inv[y,x]
        owner[y[win],x[win]]=idx[win]
    return owner,inv
textures=[]
for image in doc['images']:
    textures.append(np.asarray(Image.open(io.BytesIO(view(image['bufferView'])))))
for face in range(6):
    axis=face//2
    sign=1 if face%2==0 else -1
    axes=[(axis+1)%3,(axis+2)%3]
    z=P[:,:,axis]*sign
    possible=(z.min(1)>0.06)&(abs(P[:,:,axes]).min(axis=1).max(1)<1.06*z.max(1))
    ids=np.where(possible)[0]
    z=z[ids]
    tri=P[ids][:,:,axes]/z[:,:,None]*(R/2)+(tile/2-0.5)
    bounds=np.concatenate((np.ceil(tri.min(axis=1)).clip(0),np.floor(tri.max(axis=1)).clip(max=tile-1)),1).astype(int)
    ok=(bounds[:,0]<=bounds[:,2])&(bounds[:,1]<=bounds[:,3])
    ids=ids[ok]; z=z[ok];tri=tri[ok]
    owner,inv=raster(bounds[ok],z,tri)
    print('face',face,'unmapped pixels',np.sum(owner<0),flush=True)
    for _ in range(20):
        if (owner>=0).all(): break
        for ax,d in [(0,1),(1,1),(0,-1),(1,-1)]:
            use=owner<0
            owner[use]=np.roll(owner,d,axis=ax)[use]; inv[use]=np.roll(inv,d,axis=ax)[use]
    assert (owner>=0).all()
    tx=face%3*tile; ty=face//3*tile
    grid_n=np.zeros((tile,tile,3),np.float32)
    for start in range(0,tile,128):
        y,x=np.mgrid[start:start+128,:tile].reshape(2,-1)
        j=owner[y,x]; src=ids[j]
        a,b,c=tri[j].transpose(1,0,2)
        u=b-a; v=c-a; q=np.stack((x,y),1)-a
        det=u[:,0]*v[:,1]-u[:,1]*v[:,0]
        l=(q[:,0]*v[:,1]-q[:,1]*v[:,0])/det
        t=(u[:,0]*q[:,1]-u[:,1]*q[:,0])/det
        w=np.stack((1-l-t,l,t),1)/z[j]
        w/=w.sum(1)[:,None]
        uv=(w[:,:,None]*UV[src]).sum(1)
        n=normalized((w[:,:,None]*N[src]).sum(1))
        grid_n[y,x]=n
        normals[y+ty,x+tx]=np.round((n+1)*127.5).astype(np.uint8)
        for mi,tex in enumerate(textures):
            use=M[src]==mi
            uvp=uv[use]*tex.shape[0]-0.5
            p=np.floor(uvp).astype(int)
            val=0
            for i1 in (0,1):
                for i2 in (0,1):
                    coord=p+[i1,i2]
                    weight=np.prod(1-abs(coord-uvp),1)
                    val+=tex[coord[:,1]%tex.shape[0],coord[:,0]%tex.shape[1]]*weight[:,None]
            albedo[y[use]+ty,x[use]+tx]=np.clip(val,0,255).astype(np.uint8)
    # Stitch adjacent cube faces exactly. Sample radius on a small footprint.
    for i in range(div+1):
        for j in range(div+1):
            x=pad+R*j//div; y=pad+R*i//div
            ray=np.zeros(3)
            ray[axis]=sign
            ray[axes]=[2*j/div-1,2*i/div-1]
            radius=(1/inv[y-7:y+7,x-7:x+7]).mean()
            V.append(ray*radius)
            VN.append(grid_n[y-7:y+7,x-7:x+7].mean(axis=(0,1)))
            VT.append([(x+tx)/(tile*3),(y+ty)/(tile*2)])
            if i*j:
                k=len(V)-1
                for f in [[k-div-2,k-div-1,k],[k-div-2,k,k-1]]:
                    F.append(f if sign>0 else f[::-1])
V=np.array(V); VN=normalized(np.array(VN))
_,labels=np.unique(np.round(V/np.max(abs(V),axis=1,keepdims=True),4),axis=0,return_inverse=True)
labels=labels.ravel()
for k in np.where(np.bincount(labels)>1)[0]:
    idx=labels==k
    V[idx]=np.mean(V[idx],axis=0)
    VN[idx]=normalized(np.mean(VN[idx],axis=0))
print('new bounds',V.min(0),V.max(0))
Image.fromarray(albedo).save(out/'granite.jpg',quality=96,subsampling=0)
Image.fromarray(normals).save(out/'relief.png')
raw=bytearray(); acc=[]; views=[]
for a,fmt,typ in [(V,'<f4','VEC3'),(VN,'<f4','VEC3'),(VT,'<f4','VEC2'),(np.array(F).ravel(),'<u2','SCALAR')]:
    converted=np.asarray(a,dtype=fmt)
    acc.append({'bufferView':len(views),'componentType':5126 if typ!='SCALAR' else 5123,'type':typ,'count':len(a),
                'min':np.atleast_1d(converted.min(0)).tolist(),'max':np.atleast_1d(converted.max(0)).tolist()})
    views.append({'buffer':0,'byteOffset':len(raw),'byteLength':converted.nbytes})
    raw.extend(converted.tobytes())
(out/'roche.bin').write_bytes(raw)
g={'asset':{'version':'2.0','extras':doc['asset']['extras']},'scene':0,'scenes':[{'nodes':[0]}],
    'nodes':[{'mesh':0,'name':'Roche17'}], 'meshes':[{'primitives':[{'attributes':{'POSITION':0,'NORMAL':1,'TEXCOORD_0':2},'indices':3,'material':0}]}],
    'materials':[{'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0.0,'roughnessFactor':0.8}}],
    'textures':[{'source':0}],'images':[{'uri':'granite.jpg'}],'buffers':[{'uri':'roche.bin','byteLength':len(raw)}],
    'accessors':acc,'bufferViews':views}
(out/'roche.gltf').write_text(json.dumps(g,indent=2),encoding='utf8')



# A much coarser mesh shares the charts and is batched for the gravel bed.
def gravel_lod(out, div):
    g=json.loads((out/'roche.gltf').read_text())
    old=(out/'roche.bin').read_bytes()
    keep = np.arange(6*(div+1)**2).reshape((6,div+1,div+1))[:,::4,::4].flatten()
    n=div//4+1
    raw=bytearray()
    for i in range(3):
        a=g['accessors'][i]
        v=g['bufferViews'][i]
        arr=np.frombuffer(old,offset=v['byteOffset'],count=v['byteLength']//4,dtype='<f4').reshape(a['count'],-1)[keep]
        a.update(count=len(arr),min=arr.min(0).tolist(),max=arr.max(0).tolist())
        v.update(byteOffset=len(raw),byteLength=arr.nbytes)
        raw.extend(arr.tobytes())
    idx=[]
    for face in range(6):
        for i in range(1,n):
            for j in range(1,n):
                k=face*n*n+i*n+j
                for tri in [[k-n-1,k-n,k],[k-n-1,k,k-1]]:
                    idx.extend(tri if face%2==0 else tri[::-1])
    g['accessors'][3].update(count=len(idx),max=[max(idx)])
    g['bufferViews'][3].update(byteOffset=len(raw),byteLength=len(idx)*2)
    raw.extend(np.array(idx,dtype='<u2').tobytes())
    g['buffers'][0].update(uri='pebble.bin',byteLength=len(raw))
    (out/'pebble.bin').write_bytes(raw)
    (out/'pebble.gltf').write_text(json.dumps(g,indent=2),encoding='utf8')

gravel_lod(out,div)


