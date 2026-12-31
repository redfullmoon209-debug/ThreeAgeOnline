// Imports a signed revision into an isolated test server's data directory.
// Never execute downloaded code. Only the known JSON tables are materialized.
import {verify,createHash} from 'node:crypto'
import {mkdirSync,writeFileSync,readFileSync,renameSync,readdirSync,mkdtempSync} from 'node:fs'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'
import assert from 'node:assert/strict'
const hash=b=>createHash('sha256').update(b).digest('hex')
// Reviewed source revisions for the 24-table catalog. Keep the older
// release available for verified rollback, never accept an arbitrary ref.
const origins=new Set(['ef7fba1adcd961089085241978fc4ce470eb218b','0071e758f88ef143295b380ba188f4ffc6b8799f','d62b6ef7e734b85a24e528f7831757206ce77399','56e07305f67483c2988c22fb6a7ec39bd5b31c96'])
export function activate(store,digest,pubkey,project,root){
 assert.match(digest,/^[a-f0-9]{64}$/)
 assert.match(project,/^[a-zA-Z0-9_-]{1,80}$/)
 assert.equal(pubkey.asymmetricKeyType,'ed25519')
 const doc=readFileSync(join(store,digest+'.json'))
 assert.equal(hash(doc),digest)
 assert(verify(null,doc,pubkey,readFileSync(join(store,digest+'.sig'))),'Owner signature required')
 const m=JSON.parse(doc)
 assert(m.project===project&&m.schema===1&&Number.isSafeInteger(m.rev)&&m.rev>0&&origins.has(m.ref))
 const names=readdirSync(new URL('../data/',import.meta.url)).filter(n=>/^[a-z_]+\.json$/.test(n)).map(n=>'data/'+n)
 assert.equal(names.length,24)
 names.push('player.zip')
 assert.deepEqual(Object.keys(m.files).sort(),names.sort())
 const scope=join(root,project)
 mkdirSync(scope,{recursive:true,mode:0o700})
 const dir=mkdtempSync(join(scope,'rev-'+m.rev+'-'))
 mkdirSync(join(dir,'data'))
 for(const name of names){
  const {sha,bytes}=m.files[name]
  assert.match(sha,/^[a-f0-9]{64}$/)
  const raw=readFileSync(join(store,'objects',sha))
  assert.equal(raw.length,bytes)
  assert.equal(hash(raw),sha)
  if(name.endsWith('.json'))JSON.parse(raw)
  writeFileSync(join(dir,name),raw,{flag:'wx'})
 }
 const pointer=join(dir,'next.json')
 writeFileSync(pointer,JSON.stringify({dir,digest,rev:m.rev,project,stamp:Date.now()}))
 renameSync(pointer,join(scope,'active.json'))
 return dir
}
if(process.argv[1]===fileURLToPath(import.meta.url)){
 const {createPublicKey}=await import('node:crypto')
 const [store,digest,key,project,root]=process.argv.slice(2)
 console.log(activate(store,digest,createPublicKey(readFileSync(key)),project,root))
}

// Verify on every realm start. A switched pointer takes effect on the next restart.
export function verifiedEnvironment(project,root,store,key){
 assert.match(project,/^[a-zA-Z0-9_-]{1,80}$/)
 const current=JSON.parse(readFileSync(join(root,project,'active.json')))
 assert.equal(current.project,project)
 const {digest,dir}=current
 assert.match(digest,/^[a-f0-9]{64}$/)
 const doc=readFileSync(join(store,digest+'.json'))
 assert.equal(hash(doc),digest)
 assert.equal(key.asymmetricKeyType,'ed25519')
 assert(verify(null,doc,key,readFileSync(join(store,digest+'.sig'))))
 const m=JSON.parse(doc)
 assert(origins.has(m.ref)&&m.schema===1&&m.project===project&&m.rev===current.rev)
 const names=readdirSync(new URL('../data/',import.meta.url)).filter(n=>/^[a-z_]+\.json$/.test(n))
 assert.equal(names.length,24)
 for(const name of names)assert.equal(hash(readFileSync(join(dir,'data',name))),m.files['data/'+name].sha)
 return {CROSS_VERIFIED_DATA:join(dir,'data')}
}
