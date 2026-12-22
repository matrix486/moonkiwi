///|
test "render_layout_svg emits valid SVG with ambiguous view highlight" {
  let doc = @autolayout.AutoLayoutDocument::new()
  doc.add_vfl("H:|-10-[fixed(100)]")
  doc.add_vfl("V:|-10-[fixed(40)]")
  doc.add_vfl("H:|-(>=20)-[free(80)]-(>=20)-|")
  doc.add_vfl("V:|-80-[free(40)]")

  let res = doc.solve(400.0, 200.0)
  let diag = @diagnose.diagnose_document(doc, 400.0, 200.0)
  let svg = @svg.render_layout_svg(res, diagnostics=Some(diag))
  assert_true(svg.has_prefix("<svg "))
  assert_true(svg.contains("fixed"))
  assert_true(svg.contains("free [AMBIGUOUS]"))
  assert_true(svg.contains("left in [20, 300]"))
  assert_true(svg.contains("stroke-dasharray=\"6,4\""))
  assert_true(svg.contains("</svg>"))
}

///|
test "render_conflict_svg renders MUS and repair suggestions" {
  let doc = @autolayout.AutoLayoutDocument::new()
  doc.add_vfl("H:|-10-[a(200)]-10-[b(200)]-10-|")
  let diag = @diagnose.diagnose_document(doc, 300.0, 100.0)
  let svg = @svg.render_conflict_svg(diag.conflict)
  assert_true(svg.contains("minimal conflicting constraints"))
  assert_true(svg.contains("Suggested Minimal Repairs"))
  assert_true(svg.contains("</svg>"))
}
