///|
test "facade end-to-end solver, layout, and json scene" {
  let s = @moonkiwi.new_solver()
  let x = @moonkiwi.variable(name="x")
  let y = @moonkiwi.variable(name="y")
  s.add_constraint(x.to_expr().add(y.to_expr()).eq(@moonkiwi.constant(100.0)))
  s.add_constraint(x.to_expr().ge(@moonkiwi.constant(20.0)))
  s.add_constraint(
    x.to_expr().eq(@moonkiwi.constant(35.0), strength=@moonkiwi.STRENGTH_STRONG),
  )
  s.update_variables()
  assert_true(@moonkiwi.near_zero(s.value(x) - 35.0))
  assert_true(@moonkiwi.near_zero(s.value(y) - 65.0))

  let ui = @moonkiwi.new_layout()
  let root = ui.add_box("root")
  let a = ui.add_box("a")
  let b = ui.add_box("b")
  ui.pin_bounds(root, 0.0, 0.0, 400.0, 200.0)
  ui.hstack(root, [a, b], gap=10.0)
  ui.equal_width(a, b)
  ui.solve()
  assert_true(@moonkiwi.near_zero(ui.rect(a).width - 195.0))
  assert_true(@moonkiwi.near_zero(ui.rect(b).left - 205.0))

  let json_input =
    #|{"variables":["p","q"],"constraints":[{"terms":[["p",1],["q",1]],"constant":-10,"op":"=="},{"terms":[["p",1]],"constant":-4,"op":"==","strength":"strong"}]}
  let sol = @moonkiwi.solve_json(json_input)
  assert_true(@moonkiwi.near_zero(sol.values.get("p").unwrap() - 4.0))
  assert_true(@moonkiwi.near_zero(sol.values.get("q").unwrap() - 6.0))
}
