///|
fn assert_near(actual : Double, expected : Double) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff < 1.0e-4)
}

///|
test "declarative AutoLayout JSON with VFL, intrinsic sizing, and breakpoints" {
  let spec =
    #|{
    #|  "viewport": { "width": 900, "height": 600 },
    #|  "metrics": { "pad": 16, "gap": 12 },
    #|  "views": [
    #|    { "name": "sidebar", "intrinsic_width": 220, "hugging_h": 750, "compression_h": 800 },
    #|    { "name": "main", "intrinsic_width": 400, "hugging_h": 250, "compression_h": 500 }
    #|  ],
    #|  "vfl": [
    #|    "H:|-pad-[sidebar]-gap-[main]-pad-|",
    #|    "V:|-pad-[sidebar]-pad-|",
    #|    "V:|-pad-[main]-pad-|"
    #|  ]
    #|}
  let out = @scene.run_json(spec)
  assert_true(out.diagnostics.conflict.is_satisfiable)
  assert_eq(out.diagnostics.ambiguities.length(), 0)
  let res = out.layout.unwrap()
  assert_near(res.rect("sidebar").unwrap().width, 220.0)
  // 900 - 32 - 12 - 220 = 636
  assert_near(res.rect("main").unwrap().width, 636.0)
  let js = out.to_json_string()
  assert_true(js.contains("\"satisfiable\":true"))
  assert_true(out.to_svg().has_prefix("<svg "))
}

///|
test "JSON scene detects unsatisfiable MUS conflict and renders SVG card" {
  let spec =
    #|{
    #|  "viewport": { "width": 200, "height": 100 },
    #|  "vfl": ["H:|-10-[a(150)]-10-[b(150)]-10-|"]
    #|}
  let out = @scene.run_json(spec)
  assert_false(out.diagnostics.conflict.is_satisfiable)
  assert_eq(out.diagnostics.conflict.mus.length(), 5)
  assert_true(out.diagnostics.conflict.repairs.length() >= 1)
  assert_true(out.to_svg().contains("minimal conflicting constraints"))
}

///|
test "JSON scene error variants" {
  let mut bad_json = false
  try {
    let _ = @scene.run_json("{bad")
  } catch {
    @scene.SceneError::InvalidJson(_) => bad_json = true
    _ => ()
  }
  assert_true(bad_json)

  let mut bad_schema = false
  let missing_vp =
    #|{"vfl": ["H:|[a]|"]}
  try {
    let _ = @scene.run_json(missing_vp)
  } catch {
    @scene.SceneError::InvalidSchema(_) => bad_schema = true
    _ => ()
  }
  assert_true(bad_schema)

  let mut bad_vfl = false
  let bad_vfl_json =
    #|{"viewport":{"width":400,"height":300},"vfl":["H:|[a(==100@9999)]|"]}
  try {
    let _ = @scene.run_json(bad_vfl_json)
  } catch {
    @scene.SceneError::LayoutFailure(m) =>
      bad_vfl = m.contains("InvalidPriority")
    _ => ()
  }
  assert_true(bad_vfl)
}
