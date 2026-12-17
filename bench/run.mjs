import { spawnSync } from 'node:child_process'
import { mkdtempSync, writeFileSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { createHash } from 'node:crypto'
import assert from 'node:assert/strict'

const cli = '_build/js/release/build/cmd/mooncsvw/mooncsvw.js'
const count = Number(process.argv[2] || 50000)
const dir = mkdtempSync(join(tmpdir(), 'csvw-bench-'))
try {
  const path = join(dir, 'metadata.json')
  const meta = JSON.parse(readFileSync('examples/team/metadata.json','utf8'))
  writeFileSync(path, JSON.stringify(meta))
  const rows = ['id,name,team,level']
  for(let i=1;i<=count;i++) rows.push(i+',成员'+i+',T'+i+',3')
  writeFileSync(join(dir,'people.csv'), rows.join('\r\n'))
  writeFileSync(join(dir,'teams.csv'), 'id,name\n'+Array.from({length:count},(_,i)=>'T'+(i+1)+',团队'+(i+1)).join('\n'))
  let hash
  for (const budget of [268435456,65536]) {
    const start=performance.now()
    const run=spawnSync(process.execPath,['--no-warnings',cli,path,'nt'],{
      maxBuffer:512*1024*1024, env:{...process.env,CSVW_INDEX_BYTES:String(budget),CSVW_STATS:'1'}
    })
    const seconds=(performance.now()-start)/1000
    assert.equal(run.status,0,run.stderr.toString())
    const stats=JSON.parse(run.stderr)
    const digest=createHash('sha256').update(run.stdout).digest('hex')
    assert.equal(run.stdout.toString().split('\n').length-1,count*4)
    if(hash) assert.equal(hash,digest)
    hash=digest
    console.log(JSON.stringify({...stats,budget,seconds,rowsPerSecond:Math.round(count*2/seconds),hash}))
  }
} finally {
  rmSync(dir,{recursive:true})
}
