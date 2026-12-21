///|
test "facade end-to-end VFL compile, solve, diagnose, and SVG export" {
  let doc = @moonkiwi.new_document()
  doc.set_metric("pad", 12.0)
  doc.add_vfl("H:|-pad-[sidebar(>=180,==240@750)]-8-[main(>=300)]-pad-|")
  doc.add_vfl("V:|-pad-[sidebar]-pad-|")
  doc.add_vfl("V:|-pad-[main]-pad-|")

  let res = doc.solve(900.0, 600.0)
  let r_side = res.rect("sidebar").unwrap()
  let r_main = res.rect("main").unwrap()
  assert_true((r_side.width - 240.0).abs() < 1.0e-5)
  assert_true((r_main.width - 628.0).abs() < 1.0e-5)

  let diag = @moonkiwi.diagnose_document(doc, 900.0, 600.0)
  assert_false(diag.has_issues())

  let svg = @moonkiwi.render_layout_svg(res, diagnostics=Some(diag))
  assert_true(svg.contains("sidebar"))
  assert_true(svg.contains("main"))
}
