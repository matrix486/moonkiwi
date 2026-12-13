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
test "dynamic steps remove constraints and edits with custom numeric strength" {
  let input =
    #|{
    #|  "variables": ["x", "y"],
    #|  "constraints": [
    #|    { "id": "sum", "terms": [["x", 1], ["y", 1]], "constant": -100, "op": "=" },
    #|    { "id": "lb", "terms": [["x", 1]], "constant": -40, "op": "ge" },
    #|    { "id": "pref", "terms": [["x", 1]], "constant": -15, "op": "eq", "strength": 500.0 }
    #|  ],
    #|  "edits": [
    #|    { "variable": "x", "strength": "strong", "value": 70 }
    #|  ],
    #|  "steps": [
    #|    { "suggest": { "x": 20 } },
    #|    { "remove_constraints": ["lb"], "suggest": { "x": 20 } },
    #|    { "remove_edits": ["x"] }
    #|  ]
    #|}
  let sol = @scene.solve_json(input)
  // Initial: edit x=70 -> y=30
  assert_close(sol.values.get("x").unwrap(), 70.0)
  assert_close(sol.values.get("y").unwrap(), 30.0)
  // Step 0: suggest x=20 clamped by lb (x >= 40)
  assert_close(sol.step_snapshots[0].get("x").unwrap(), 40.0)
  assert_close(sol.step_snapshots[0].get("y").unwrap(), 60.0)
  // Step 1: lb removed -> edit x=20 now satisfied
  assert_close(sol.step_snapshots[1].get("x").unwrap(), 20.0)
  assert_close(sol.step_snapshots[1].get("y").unwrap(), 80.0)
  // Step 2: edit removed -> numeric strength 500 pref (x == 15) wins
  assert_close(sol.step_snapshots[2].get("x").unwrap(), 15.0)
  assert_close(sol.step_snapshots[2].get("y").unwrap(), 85.0)
  assert_eq(sol.edit_count, 0)
}

///|
test "scene error variants: InvalidJson, InvalidSchema, UnknownVariable, SolverFailure" {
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

  let mut bad_schema = false
  let bad_op_json =
    #|{ "variables": ["x"], "constraints": [{ "terms": [["x", 1.0]], "op": "!=" }] }
  try {
    let _ = @scene.solve_json(bad_op_json)
  } catch {
    @scene.SceneError::InvalidSchema(_) => bad_schema = true
    _ => ()
  }
  assert_true(bad_schema)

  let mut bad_edit_strength = false
  let req_edit_json =
    #|{ "variables": ["x"], "edits": [{ "variable": "x", "strength": "required", "value": 10 }] }
  try {
    let _ = @scene.solve_json(req_edit_json)
  } catch {
    @scene.SceneError::SolverFailure(msg) =>
      bad_edit_strength = msg.contains("BadRequiredStrength")
    _ => ()
  }
  assert_true(bad_edit_strength)

  let mut unsat_scene = false
  let unsat_json =
    #|{ "variables": ["x"], "constraints": [{ "terms": [["x", 1]], "constant": -10, "op": ">=" }, { "terms": [["x", 1]], "constant": -5, "op": "le" }] }
  try {
    let _ = @scene.solve_json(unsat_json)
  } catch {
    @scene.SceneError::SolverFailure(msg) =>
      unsat_scene = msg.contains("UnsatisfiableConstraint")
    _ => ()
  }
  assert_true(unsat_scene)
}
