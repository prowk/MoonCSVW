import assert from 'node:assert/strict'
import {spawnSync} from 'node:child_process'
import {mkdtempSync, writeFileSync, rmSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {preview} from '../_build/js/release/build/browser/browser.js'

const cli='_build/js/release/build/cmd/mooncsvw/mooncsvw.js'
function run(args,code=0,budget=33554432){
  const result=spawnSync(process.execPath,['--no-warnings',cli,...args],{
    encoding:'utf8',env:{...process.env,CSVW_STATS:'',CSVW_INDEX_BYTES:String(budget)}
  })
  assert.equal(result.status,code,result.stderr)
  if(code!==0) assert.equal(result.stdout,'')
  return code===0?result.stdout:result.stderr
}
const table='examples/team/metadata.json'
const before=run([table,'nt'])
assert.equal(run([table,'nt'],0,0),before)
assert.equal(JSON.parse(run([table,'jsonld'])).length,10)
assert.equal(JSON.parse(run([table,'trace']).split('\n')[0]).raw,'张三')
assert.match(run([table,'ttl']),/R%26D/)
assert.match(run([table,'dot']),/digraph/)
assert.equal(JSON.parse(run([table,'explain']))[0].columns[0].origins.aboutUrl,'schema')
const dir=mkdtempSync(join(tmpdir(),'csvw-smoke-'))
try{
  const csv=join(dir,'sample.csv'),meta=join(dir,'schema.json')
  const data='id;date;price\n001;2024-02-29;1.25'
  writeFileSync(csv,data)
  const draft=run([csv,'infer'])
  writeFileSync(meta,draft)
  assert.equal(JSON.parse(run([meta,'report'])).triples,3)
  assert.equal(JSON.parse(preview(data,draft)).report.triples,3)
  writeFileSync(csv,'id;date;price\n001;2025-02-29;bad')
  assert.equal(JSON.parse(run([meta,'report','2'],1)).errors.length,2)
  assert.equal(JSON.parse(run([meta,'check'],1)).errors.length,1)
  assert.equal(JSON.parse(run([meta,'not-a-format'],2)).rule,'input')
  writeFileSync(csv,'id;date;price\n"first\nsecond";2024-01-01;1\n"broken')
  const broken=JSON.parse(run([meta,'report'],1)).errors[0]
  assert.deepEqual([broken.line,broken.record,broken.column],[4,3,'1'])
  writeFileSync(csv,'id;date;price\n'+ 'A'.repeat(65520)+'语音中文;2024-01-01;1')
  assert.equal(JSON.parse(run([meta,'report'])).triples,3)
  const old=join(dir,'old.nt'), current=join(dir,'current.nt')
  writeFileSync(old,before+before)
  writeFileSync(current,before)
  assert.deepEqual(JSON.parse(run([old,'diff',current])),{add:[],delete:[]})
}finally{rmSync(dir,{recursive:true})}
console.log('CLI、浏览器接口、索引和快照对照通过')
