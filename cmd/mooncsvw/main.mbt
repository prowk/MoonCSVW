///|
extern "js" fn arg(n : Int32) -> String =
  #| n => process.argv[n+2] || ""

///|
extern "js" fn fail(message : String) -> Unit =
  #| s => { console.error(s); process.exitCode = 1; }

///|
extern "js" fn output(text : String) -> Unit =
  #| s => process.stdout.write(s)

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
fn run() -> Unit raise @csvw.CsvwError {
  let path = arg(0)
  let format = arg(1)
  if path == "" ||
    !["", "nt", "ttl", "dot", "check"].contains(format) ||
    arg(2) != "" {
    raise @csvw.Invalid(
      "用法: moon run cmd/mooncsvw -- <metadata.json> [nt|ttl|dot|check]",
    )
  }
  let tables = @csvw.metadata(load_text(path, ""))
  let files = Map([])
  for t in tables {
    if t.url == "" {
      raise @csvw.Invalid("命令行需要表的 url")
    }
    files[t.url] = load_text(path, t.url)
  }
  if format == "check" {
    let count = @csvw.validate(tables, files)
    println(
      "校验通过，共 \{tables.length()} 张表，\{count} 条三元组",
    )
    return
  }
  let graph = @csvw.convert(tables, files)
  match format {
    "dot" => output(@csvw.dot(graph))
    "ttl" => output(@csvw.turtle(graph))
    _ => output(@csvw.ntriples(graph))
  }
}

///|
fn main {
  run() catch {
    @csvw.Invalid(e) => fail(e)
  }
}
