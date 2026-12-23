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
  assert_true(out.to_json_string().contains("\"span\":{"))
  assert_true(out.to_svg().contains("minimal conflicting constraints"))
}

///|
test "JSON scene serializes unbounded and half-bounded ambiguities accurately without finite probe caps" {
  // Completely free horizontal position -> min_feasible: null, max_feasible: null, unbounded_low/high: true
  let free_spec =
    #|{
    #|  "viewport": { "width": 500, "height": 300 },
    #|  "vfl": ["H:[box(100)]", "V:|-20-[box(40)]"]
    #|}
  let free_out = @scene.run_json(free_spec)
  assert_true(free_out.diagnostics.conflict.is_satisfiable)
  assert_eq(free_out.diagnostics.ambiguities.length(), 1)
  let free_json = free_out.to_json_string()
  assert_true(free_json.contains("\"min_feasible\":null"))
  assert_true(free_json.contains("\"max_feasible\":null"))
  assert_true(free_json.contains("\"unbounded_low\":true"))
  assert_true(free_json.contains("\"unbounded_high\":true"))
  assert_true(free_json.contains("\"interval\":\"(-inf, +inf)\""))
  assert_false(free_json.contains("100000"))

  // Half-bounded horizontal position -> min_feasible: 50, max_feasible: null, interval: "[50, +inf)"
  let half_spec =
    #|{
    #|  "viewport": { "width": 500, "height": 300 },
    #|  "vfl": ["H:|-(>=50)-[box(100)]", "V:|-20-[box(40)]"]
    #|}
  let half_out = @scene.run_json(half_spec)
  assert_eq(half_out.diagnostics.ambiguities.length(), 1)
  let half_json = half_out.to_json_string()
  assert_true(half_json.contains("\"min_feasible\":50"))
  assert_true(half_json.contains("\"max_feasible\":null"))
  assert_true(half_json.contains("\"unbounded_low\":false"))
  assert_true(half_json.contains("\"unbounded_high\":true"))
  assert_true(half_json.contains("\"interval\":\"[50, +inf)\""))

  // Unique optimal layout with close soft priorities MUST report empty ambiguities in JSON
  let unique_spec =
    #|{
    #|  "viewport": { "width": 500, "height": 100 },
    #|  "vfl": ["H:|[a(==100@250)][b(==100@250.00001)]|", "V:|[a]|", "V:|[b]|"]
    #|}
  let unique_out = @scene.run_json(unique_spec)
  assert_eq(unique_out.diagnostics.ambiguities.length(), 0)
  assert_true(unique_out.to_json_string().contains("\"ambiguities\":[]"))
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
