import http from 'node:http'
import {readFileSync} from 'node:fs'
const files=new Map([
  ['/', ['text/html',readFileSync('browser/index.html')]],
  ['/browser.js',['text/javascript',readFileSync('_build/js/release/build/browser/browser.js')]]
])
http.createServer((req,res)=>{
  const item=files.get(req.url)
  if(!item){res.writeHead(404);res.end();return}
  res.writeHead(200,{'Content-Type':item[0]+'; charset=utf-8'})
  res.end(item[1])
}).listen(8173,'127.0.0.1',()=>console.log('http://127.0.0.1:8173'))
