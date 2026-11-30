///|
/// Offline golden vectors independently verified against upstream `kiwisolver 1.4.9` (`nucleic/kiwi`).
test "oracle golden: responsive 3-column IDE resize sequence matches kiwisolver 1.4.9" {
  let scene =
    #|{
    #|  "variables": ["vw", "sw", "ew", "iw"],
    #|  "constraints": [
    #|    { "terms": [["sw", 1], ["ew", 1], ["iw", 1], ["vw", -1]], "constant": 36, "op": "==" },
    #|    { "terms": [["sw", 1]], "constant": -180, "op": ">=" },
    #|    { "terms": [["sw", 1]], "constant": -240, "op": "==", "strength": "medium" },
    #|    { "terms": [["ew", 1]], "constant": -400, "op": ">=" },
    #|    { "terms": [["iw", 1]], "constant": -200, "op": ">=" },
    #|    { "terms": [["iw", 1]], "constant": -260, "op": "==", "strength": "weak" }
    #|  ],
    #|  "edits": [{ "variable": "vw", "strength": "strong", "value": 1200 }],
    #|  "steps": [{ "vw": 850 }, { "vw": 920 }, { "vw": 1440 }]
    #|}
  let sol = @scene.solve_json(scene)
  // Initial 1200: sw=240, ew=664, iw=260
  assert_close(sol.values.get("sw").unwrap(), 240.0)
  assert_close(sol.values.get("ew").unwrap(), 664.0)
  assert_close(sol.values.get("iw").unwrap(), 260.0)
  // Step 0 (850): sw=214, ew=400, iw=200
  assert_close(sol.step_snapshots[0].get("sw").unwrap(), 214.0)
  assert_close(sol.step_snapshots[0].get("ew").unwrap(), 400.0)
  assert_close(sol.step_snapshots[0].get("iw").unwrap(), 200.0)
  // Step 1 (920): sw=240, ew=400, iw=244
  assert_close(sol.step_snapshots[1].get("sw").unwrap(), 240.0)
  assert_close(sol.step_snapshots[1].get("ew").unwrap(), 400.0)
  assert_close(sol.step_snapshots[1].get("iw").unwrap(), 244.0)
  // Step 2 (1440): sw=240, ew=904, iw=260
  assert_close(sol.step_snapshots[2].get("sw").unwrap(), 240.0)
  assert_close(sol.step_snapshots[2].get("ew").unwrap(), 904.0)
  assert_close(sol.step_snapshots[2].get("iw").unwrap(), 260.0)
}

///|
test "oracle golden: negative coefficient chain matches kiwisolver 1.4.9" {
  let scene =
    #|{
    #|  "variables": ["a", "b", "c", "d"],
    #|  "constraints": [
    #|    { "terms": [["a", 2], ["b", -1]], "constant": -10, "op": "==" },
    #|    { "terms": [["b", 1], ["c", 3]], "constant": -50, "op": "==" },
    #|    { "terms": [["c", 1], ["d", -2]], "constant": 5, "op": "==" },
    #|    { "terms": [["d", 1]], "constant": -7.5, "op": "==", "strength": "strong" }
    #|  ]
    #|}
  let sol = @scene.solve_json(scene)
  // d = 7.5 -> c = 10 -> b = 20 -> a = 15
  assert_close(sol.values.get("d").unwrap(), 7.5)
  assert_close(sol.values.get("c").unwrap(), 10.0)
  assert_close(sol.values.get("b").unwrap(), 20.0)
  assert_close(sol.values.get("a").unwrap(), 15.0)
}
