///|
test "README 最小用例" {
  let csv = "id,name\n1,Alice\n2,Bob"
  let plan = @csvw.metadata(@csvw.infer(csv).stringify())
  let graph = @csvw.convert_table(plan[0], csv)
  assert_eq(graph.length(), 4)
}
