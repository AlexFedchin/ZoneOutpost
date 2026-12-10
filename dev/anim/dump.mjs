// Mesh2Motion clips (compressed GLB) to JSON, for bake.py:  node dump.mjs <folder> <out.json>
import {createRequire} from 'module';import fs from 'fs';import path from 'path';
const req=createRequire(new URL('../../tools/gltf/node_modules/@gltf-transform/cli/package.json',import.meta.url));
const {NodeIO}=req('@gltf-transform/core');const {ALL_EXTENSIONS}=req('@gltf-transform/extensions');const {MeshoptDecoder}=req('meshoptimizer');
await MeshoptDecoder.ready;const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const [dir,out]=process.argv.slice(2);const R={};
for(const f of fs.readdirSync(dir).filter(x=>x.endsWith('.glb'))){const d=await io.read(path.join(dir,f));const r=d.getRoot();const nodes=r.listNodes();
 const N=nodes.map(n=>({name:n.getName(),parent:nodes.indexOf(n.getParentNode()),t:n.getTranslation(),r:n.getRotation(),s:n.getScale()}));
 const sk=r.listSkins()[0];let ibm=null;if(sk){const a=sk.getInverseBindMatrices();ibm={};sk.listJoints().forEach((j,i)=>{ibm[j.getName()]=Array.from(a.getElement(i,[]))})}
 R[f.slice(0,-4)]={nodes:N,ibm,anims:r.listAnimations().map(a=>({name:a.getName(),ch:a.listChannels().map(c=>({n:nodes.indexOf(c.getTargetNode()),p:c.getTargetPath(),i:c.getSampler().getInterpolation(),t:Array.from({length:c.getSampler().getInput().getCount()},(_,k)=>c.getSampler().getInput().getScalar(k)),v:Array.from({length:c.getSampler().getOutput().getCount()},(_,k)=>c.getSampler().getOutput().getElement(k,[]))}))}))};}
fs.writeFileSync(out,JSON.stringify(R));
