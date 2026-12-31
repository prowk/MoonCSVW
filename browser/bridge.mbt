///|
/// 浏览器只处理用户选择的本地文件。
#export_name("preview")
pub fn preview(csv : String, spec : String) -> String {
  try {
    let plan = if spec == "" {
      @csvw.infer(csv).stringify(indent=2)
    } else {
      spec
    }
    let tables = @csvw.metadata(plan)
    if tables.length() != 1 {
      raise @csvw.Invalid("预览仅支持单表")
    }
    let samples = []
    let report = @csvw.process_tables(
      tables,
      _ => [csv].iter(),
      e => if samples.length() < 20 { samples.push(@csvw.trace(e)) },
      limit=50,
    )
    Json::object({
      "metadata": Json::string(plan),
      "report": report.to_json(),
      "sample": Json::array(samples),
    }).stringify()
  } catch {
    @csvw.Invalid(e) => Json::object({ "error": Json::string(e) }).stringify()
  }
}
