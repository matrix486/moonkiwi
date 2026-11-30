///|
test "multi-edit priority and dynamic constraint add/remove" {
  let s = @solver.Solver::new()
  let a = @core.Variable::new(name="a")
  let b = @core.Variable::new(name="b")
  let c = @core.Variable::new(name="c")

  // a + b + c == 300, a >= 0, b >= 0, c >= 0
  s.add_constraint(
    a
    .to_expr()
    .add(b.to_expr())
    .add(c.to_expr())
    .eq(@core.Expression::from_constant(300.0)),
  )
  s.add_constraint(a.to_expr().ge(@core.Expression::from_constant(0.0)))
  s.add_constraint(b.to_expr().ge(@core.Expression::from_constant(0.0)))
  s.add_constraint(c.to_expr().ge(@core.Expression::from_constant(0.0)))

  // Soft equal distribution preference
  let eq_ab = a.to_expr().eq(b.to_expr(), strength=@core.STRENGTH_WEAK)
  let eq_bc = b.to_expr().eq(c.to_expr(), strength=@core.STRENGTH_WEAK)
  s.add_constraint(eq_ab)
  s.add_constraint(eq_bc)

  s.update_variables()
  assert_approx(s.value(a), 100.0)
  assert_approx(s.value(b), 100.0)
  assert_approx(s.value(c), 100.0)

  // Edit a with STRONG and b with MEDIUM
  s.add_edit_variable(a, @core.STRENGTH_STRONG)
  s.add_edit_variable(b, @core.STRENGTH_MEDIUM)
  s.suggest_value(a, 180.0)
  s.suggest_value(b, 80.0)
  s.update_variables()
  assert_approx(s.value(a), 180.0)
  assert_approx(s.value(b), 80.0)
  assert_approx(s.value(c), 40.0)

  // Over-suggest both a and b so a + b > 300 -> STRONG a wins over MEDIUM b
  s.suggest_value(a, 250.0)
  s.suggest_value(b, 120.0)
  s.update_variables()
  assert_approx(s.value(a), 250.0)
  assert_approx(s.value(b), 50.0)
  assert_approx(s.value(c), 0.0)

  // Remove edit variables and soft constraint, then verify reset
  s.remove_edit_variable(a)
  s.remove_edit_variable(b)
  s.remove_constraint(eq_ab)
  assert_eq(s.edit_variable_count(), 0)
  s.reset()
  assert_eq(s.constraint_count(), 0)
  assert_eq(s.variable_count(), 0)
  assert_eq(s.row_count(), 0)
}

///|
test "redundant required equality and constant constraints" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  let y = @core.Variable::new(name="y")
  s.add_constraint(x.to_expr().eq(@core.Expression::from_constant(10.0)))
  s.add_constraint(y.to_expr().eq(@core.Expression::from_constant(20.0)))
  // Redundant required constraint: x + y == 30
  s.add_constraint(
    x.to_expr().add(y.to_expr()).eq(@core.Expression::from_constant(30.0)),
  )
  // Satisfied constant constraint: 0 == 0
  s.add_constraint(
    @core.Expression::from_constant(0.0).eq(@core.Expression::from_constant(0.0)),
  )
  s.update_variables()
  assert_approx(s.value(x), 10.0)
  assert_approx(s.value(y), 20.0)

  // Unsatisfiable constant constraint: 5 == 0
  let mut caught = false
  try {
    s.add_constraint(
      @core.Expression::from_constant(5.0).eq(
        @core.Expression::from_constant(0.0),
      ),
    )
  } catch {
    @core.SolverError::UnsatisfiableConstraint(_) => caught = true
    _ => ()
  }
  assert_true(caught)
}
