///|
extern "js" fn arg(n : Int32) -> String =
  #| n => process.argv[n+2] || ""

// 文件路径以元数据所在目录为基准，只读取该目录内的文件。

///|
extern "js" fn read_file(meta : String, name : String) -> String =
  #| (meta, name) => {
  #|   const fs = process.getBuiltinModule("fs"), p = process.getBuiltinModule("path");
  #|   try {
  #|     const base = fs.realpathSync(p.dirname(meta));
  #|     const target = fs.realpathSync(name ? p.resolve(base,name) : meta);
  #|     const rel = p.relative(base,target);
  #|     if (p.isAbsolute(rel) || rel.split(p.sep)[0] === "..") return "!路径超出数据目录";
  #|     return "+" + fs.readFileSync(target, "utf8").replace(/^\uFEFF/,"");
  #|   } catch(e) { return "!" + e.message; }
  #| }

///|
fn load_text(path : String, name : String) -> String raise @csvw.CsvwError {
  let raw = read_file(path, name)
  let body = raw[1:].to_owned()
  if raw.has_prefix("!") {
    raise @csvw.Invalid(body)
  }
  body
}

///|
// 主机层按块解码并管理临时文件，映射与约束校验由核心库执行。
extern "js" fn session(
  path : String,
) -> (Int32, String, String, Int32) -> String =
  #| path => {
  #|   const fs=process.getBuiltinModule("fs"), p=process.getBuiltinModule("path");
  #|   const budget=Number(process.env.CSVW_INDEX_BYTES ?? 33554432);
  #|   if(!Number.isSafeInteger(budget)||budget<0)throw Error("CSVW_INDEX_BYTES 必须为非负整数");
  #|   const versions=new Map();
  #|   const dir=fs.mkdtempSync(p.join(process.getBuiltinModule("os").tmpdir(),"moon-csvw-"));
  #|   const buf=Buffer.alloc(65536), cache=new Map(), queries=new Map();
  #|   let input, decoder, db, out, pending="", size=0, disk=0, memory=0;
  #|   const sql=p.join(dir,"keys.db"), spool=p.join(dir,"output");
  #|   const close=()=>{if(input!=null){fs.closeSync(input);input=null}};
  #|   process.once("exit",()=>{
  #|     close();
  #|     if(out!=null) fs.closeSync(out);
  #|     if(db) db.close();
  #|     for(const f of [sql,spool]) if(fs.existsSync(f)) fs.unlinkSync(f);
  #|     fs.rmdirSync(dir);
  #|   });
  #|   function partition(key) {
  #|     let h=0;
  #|     for(let i=0;i<key.length;i++) h=(Math.imul(h,31)+key.charCodeAt(i))|0;
  #|     const name="part"+(h&15);
  #|     if(!queries.has(name)){
  #|       db.exec("CREATE TABLE "+name+"(k TEXT PRIMARY KEY,n INTEGER) WITHOUT ROWID");
  #|       queries.set(name,[db.prepare("INSERT OR IGNORE INTO "+name+" VALUES (?,?)"),db.prepare("SELECT n FROM "+name+" WHERE k=?")]);
  #|     }
  #|     return queries.get(name);
  #|   }
  #|   function lookup(key,n) {
  #|     if(!db && n && memory+128+key.length*2>budget){
  #|       db=new (process.getBuiltinModule("node:sqlite").DatabaseSync)(sql);
  #|       db.exec("PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF; PRAGMA cache_size=-1024; BEGIN");
  #|       for(const [k,v] of cache) partition(k)[0].run(k,v);
  #|       cache.clear();
  #|     }
  #|     if(!db){
  #|       if(cache.has(key)) return cache.get(key);
  #|       if(n){ cache.set(key,n); memory+=128+key.length*2; }
  #|       return 0;
  #|     }
  #|     const [add,find]=partition(key);
  #|     if(n && add.run(key,n).changes) return 0;
  #|     return find.get(key)?.n || 0;
  #|   }
  #|   function flush(){
  #|     if(!pending) return;
  #|     if(out==null) out=fs.openSync(spool,"wx");
  #|     fs.writeFileSync(out,pending);
  #|     size+=Buffer.byteLength(pending);
  #|     pending="";
  #|   }
  #|   return (op,a,b,n)=>{
  #|     if(op===0){
  #|       close();
  #|       const root=fs.realpathSync(p.dirname(path)), target=fs.realpathSync(p.resolve(root,a));
  #|       const rel=p.relative(root,target);
  #|       if(!a||p.isAbsolute(rel)||rel.split(p.sep)[0]===".."||!fs.statSync(target).isFile()) throw Error("非法输入路径 "+a);
  #|       const stat=fs.statSync(target,{bigint:true});
  #|       const stamp=[target,stat.ino,stat.mtimeNs,stat.size].join(":");
  #|       if(versions.has(a)&&versions.get(a)!==stamp)throw Error("扫描期间数据文件发生变化 "+a);
  #|       versions.set(a,stamp);
  #|       input=fs.openSync(target,"r");
  #|       decoder=new TextDecoder("utf-8",{fatal:true});
  #|     }else if(op===1){
  #|       if(input==null)return "";
  #|       const len=fs.readSync(input,buf,0,buf.length,null);
  #|       if(!len){close();return decoder.decode()}
  #|       return decoder.decode(buf.subarray(0,len),{stream:true});
  #|     }else if(op===2) return String(lookup(JSON.stringify([a,b]),n));
  #|     else if(op===3){pending+=a;if(pending.length>=65536)flush()}
  #|     else if(op===4){
  #|       flush();close();
  #|       if(db){db.exec("COMMIT"); disk=fs.statSync(sql).size}
  #|       if(process.env.CSVW_STATS) console.error(JSON.stringify({index:db?"disk":"memory",indexBytes:disk,tempBytes:disk+size,peakKiB:process.resourceUsage().maxRSS}));
  #|       if(out!=null){fs.closeSync(out);out=null;fs.createReadStream(spool).pipe(process.stdout)}
  #|     }
  #|     return "";
  #|   }
  #| }

///|
extern "js" fn integer(s : String) -> Int32 =
  #| s=>/^[0-9]+$/.test(s)&&Number(s)<=2147483647?Number(s):0

///|
extern "js" fn basename(path : String) -> String =
  #| s=>process.getBuiltinModule("path").basename(s)

///|
extern "js" fn abort_report(text : String, code : Int32) -> Unit =
  #| (s,c)=>{console.error(s);process.exitCode=c}

///|
extern "js" fn trap() -> Unit =
  #| ()=>process.once("uncaughtException",e=>{console.error(JSON.stringify({rule:"io",message:e.message}));process.exitCode=2})

///|
fn run() -> Unit raise @csvw.CsvwError {
  let path = arg(0)
  let mode = arg(1)
  if path == "--help" || path == "" {
    println(
      "moon run cmd/mooncsvw -- <metadata.json> [nt|ttl|dot|jsonld|trace|check|report|explain] [limit]\n<sample.csv> infer\n<before.nt> diff <after.nt>",
    )
    return
  }
  if mode == "diff" {
    let lines = (file : String) => {
      load_text(file, "")
      .split("\n")
      .map(x => x.trim_end(chars="\r").to_owned())
    }
    println(@csvw.difference(lines(path), lines(arg(2))).stringify())
    return
  }
  if mode == "infer" {
    println(
      @csvw.infer(load_text(path, ""), url=basename(path)).stringify(indent=2),
    )
    return
  }
  let tables = @csvw.metadata(load_text(path, ""))
  if mode == "explain" {
    println(@csvw.explain(tables).stringify(indent=2))
    return
  }
  if !["", "nt", "ttl", "dot", "jsonld", "trace", "check", "report"].contains(
      mode,
    ) ||
    arg(3) != "" {
    raise @csvw.Invalid("参数错误，请使用 --help")
  }
  let limit = if arg(2) == "" {
    if mode == "report" {
      100
    } else {
      1
    }
  } else {
    integer(arg(2))
  }
  if limit <= 0 {
    raise @csvw.Invalid("错误数量上限必须大于零")
  }
  let io = session(path)
  let write = (text : String) => ignore(io(3, text, "", 0))
  let mut first = true
  let graph = []
  if mode == "jsonld" {
    write("[")
  }
  let result = @csvw.process_tables(
    tables,
    url => {
      ignore(io(0, url, "", 0))
      Iter::new(fn() {
        let s = io(1, "", "", 0)
        if s == "" {
          None
        } else {
          Some(s)
        }
      })
    },
    e => {
      match mode {
        "check" | "report" => ()
        "trace" => write(@csvw.trace(e).stringify() + "\n")
        "jsonld" => {
          if !first {
            write(",")
          }
          first = false
          write(
            (@csvw.json_node(e.triple) catch {
              _ => abort("内部 RDF 序列化错误")
            }).stringify(),
          )
        }
        "ttl" | "dot" => graph.push(e.triple)
        _ => write(@csvw.ntriples([e.triple]))
      }
    },
    limit~,
    index=(url, key, n) => integer(io(2, url, key, n)),
  )
  if !result.errors.is_empty() {
    abort_report(result.to_json().stringify(), 1)
    return
  }
  match mode {
    "ttl" => write(@csvw.turtle(graph))
    "dot" => write(@csvw.dot(graph))
    "jsonld" => write("]\n")
    "check" =>
      println(
        "校验通过，共 \{tables.length()} 张表，\{result.triples} 条三元组",
      )
    "report" => println(result.to_json().stringify())
    _ => ()
  }
  ignore(io(4, "", "", 0))
}

///|
fn main {
  trap()
  run() catch {
    @csvw.Invalid(e) =>
      abort_report(
        Json::object({
          "rule": Json::string("input"),
          "message": Json::string(e),
        }).stringify(),
        2,
      )
  }
}
