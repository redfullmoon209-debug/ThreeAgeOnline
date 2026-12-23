import {verifiedEnvironment} from './studio_release.mjs'
import {readFileSync} from 'node:fs'
import {createPublicKey} from 'node:crypto'
import {spawn} from 'node:child_process'
import {resolve} from 'node:path'

const [store,key,project,root]=process.argv.slice(2)
const env=verifiedEnvironment(project,resolve(root),resolve(store),createPublicKey(readFileSync(key)))
const child=spawn('python3',['server/gateway.py'],{
 cwd:new URL('../',import.meta.url),stdio:'inherit',env:{...process.env,...env}
})
for(const signal of ['SIGINT','SIGTERM'])process.on(signal,()=>child.kill(signal))
child.on('exit',code=>{process.exitCode=code??1})
