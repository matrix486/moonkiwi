///|
fn assert_close(actual : Double, expected : Double) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff < 1.0e-6)
}

///|
test "parse and solve json scene with incremental steps" {
  let input =
    #|{
    #|  "variables": ["left", "mid", "right"],
    #|  "constraints": [
    #|    { "terms": [["left", 1.0]], "constant": 0.0, "op": ">=", "strength": "required" },
    #|    { "terms": [["right", 1.0]], "constant": -100.0, "op": "<=", "strength": "required" },
    #|    { "terms": [["right", 1.0], ["left", -1.0]], "constant": -20.0, "op": ">=", "strength": "required" },
    #|    { "terms": [["mid", 2.0], ["left", -1.0], ["right", -1.0]], "constant": 0.0, "op": "==", "strength": "required" }
    #|  ],
    #|  "edits": [
    #|    { "variable": "left", "strength": "strong", "value": 10.0 },
    #|    { "variable": "right", "strength": "strong", "value": 90.0 }
    #|  ],
    #|  "steps": [
    #|    { "right": 140.0 },
    #|    { "left": 95.0 }
    #|  ]
    #|}
  let sol = @scene.solve_json(input)
  assert_close(sol.values.get("left").unwrap(), 10.0)
  assert_close(sol.values.get("mid").unwrap(), 50.0)
  assert_close(sol.values.get("right").unwrap(), 90.0)
  assert_eq(sol.step_snapshots.length(), 2)
  assert_close(sol.step_snapshots[0].get("right").unwrap(), 100.0)
  assert_close(sol.step_snapshots[0].get("mid").unwrap(), 55.0)
  assert_close(sol.step_snapshots[1].get("left").unwrap(), 80.0)
  assert_close(sol.step_snapshots[1].get("mid").unwrap(), 90.0)

  let serialized = sol.to_json_string()
  assert_true(serialized.contains("\"values\""))
  assert_true(serialized.contains("\"steps\""))
}

///|
test "invalid json and unknown variable raise SceneError" {
  let mut bad_json = false
  try {
    let _ = @scene.solve_json("{not valid json")
  } catch {
    @scene.SceneError::InvalidJson(_) => bad_json = true
    _ => ()
  }
  assert_true(bad_json)

  let mut unk_var = false
  let bad_var_json =
    #|{ "variables": ["x"], "constraints": [{ "terms": [["y", 1.0]], "op": "==" }] }
  try {
    let _ = @scene.solve_json(bad_var_json)
  } catch {
    @scene.SceneError::UnknownVariable(_) => unk_var = true
    _ => ()
  }
  assert_true(unk_var)
}
