///|
fn assert_approx(actual : Double, expected : Double) -> Unit raise {
  let diff = if actual > expected { actual - expected } else { expected - actual }
  assert_true(diff < 1.0e-7)
}

///|
test "simple equality and inequality solving" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  let y = @core.Variable::new(name="y")
  s.add_constraint(x.to_expr().eq(@core.Expression::from_constant(20.0)))
  s.add_constraint(
    x.to_expr().add(@core.Expression::from_constant(2.0)).eq(
      y.to_expr().add(@core.Expression::from_constant(10.0)),
    ),
  )
  s.update_variables()
  assert_approx(s.value(x), 20.0)
  assert_approx(s.value(y), 12.0)
}

///|
test "strength hierarchy resolves soft constraint conflicts" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  let weak_cn = x
    .to_expr()
    .eq(@core.Expression::from_constant(10.0), strength=@core.STRENGTH_WEAK)
  let med_cn = x
    .to_expr()
    .eq(@core.Expression::from_constant(50.0), strength=@core.STRENGTH_MEDIUM)
  let strong_cn = x
    .to_expr()
    .eq(@core.Expression::from_constant(100.0), strength=@core.STRENGTH_STRONG)

  s.add_constraint(weak_cn)
  s.add_constraint(med_cn)
  s.update_variables()
  assert_approx(s.value(x), 50.0)

  s.add_constraint(strong_cn)
  s.update_variables()
  assert_approx(s.value(x), 100.0)

  s.remove_constraint(strong_cn)
  s.update_variables()
  assert_approx(s.value(x), 50.0)

  s.remove_constraint(med_cn)
  s.update_variables()
  assert_approx(s.value(x), 10.0)
}

///|
test "edit variable incremental suggest_value with bounds" {
  let s = @solver.Solver::new()
  let left = @core.Variable::new(name="left")
  let mid = @core.Variable::new(name="mid")
  let right = @core.Variable::new(name="right")

  // left >= 0, right <= 100, right - left >= 20, mid == (left + right) / 2
  s.add_constraint(left.to_expr().ge(@core.Expression::from_constant(0.0)))
  s.add_constraint(right.to_expr().le(@core.Expression::from_constant(100.0)))
  s.add_constraint(
    right.to_expr().sub(left.to_expr()).ge(@core.Expression::from_constant(20.0)),
  )
  s.add_constraint(
    mid.to_expr().scale(2.0).eq(left.to_expr().add(right.to_expr())),
  )

  s.add_edit_variable(left, @core.STRENGTH_STRONG)
  s.add_edit_variable(right, @core.STRENGTH_STRONG)

  s.suggest_value(left, 10.0)
  s.suggest_value(right, 90.0)
  s.update_variables()
  assert_approx(s.value(left), 10.0)
  assert_approx(s.value(right), 90.0)
  assert_approx(s.value(mid), 50.0)

  // Drag right beyond upper bound 100 -> clamped to 100
  s.suggest_value(right, 150.0)
  s.update_variables()
  assert_approx(s.value(right), 100.0)
  assert_approx(s.value(mid), 55.0)

  // Drag left close to right -> enforces right - left >= 20
  s.suggest_value(left, 90.0)
  s.update_variables()
  assert_approx(s.value(left), 80.0)
  assert_approx(s.value(right), 100.0)
  assert_approx(s.value(mid), 90.0)

  s.remove_edit_variable(left)
  assert_false(s.has_edit_variable(left))
}

///|
test "unsatisfiable required constraint fails cleanly without corrupting solver" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  s.add_constraint(x.to_expr().ge(@core.Expression::from_constant(10.0)))
  s.add_constraint(x.to_expr().le(@core.Expression::from_constant(20.0)))
  s.add_constraint(
    x.to_expr().eq(@core.Expression::from_constant(15.0), strength=@core.STRENGTH_WEAK),
  )

  // Contradicting required constraint: x >= 30
  let mut caught_unsat = false
  try {
    s.add_constraint(x.to_expr().ge(@core.Expression::from_constant(30.0)))
  } catch {
    @core.SolverError::UnsatisfiableConstraint(_) => caught_unsat = true
    _ => fail("unexpected error variant")
  }
  assert_true(caught_unsat)

  // Solver must remain valid and still solve to 15.0
  s.update_variables()
  assert_approx(s.value(x), 15.0)
}

///|
test "error semantics: duplicate, unknown, and bad required strength" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  let cn = x.to_expr().eq(@core.Expression::from_constant(5.0))
  s.add_constraint(cn)
  assert_true(s.has_constraint(cn))

  let mut dup = false
  try {
    s.add_constraint(cn)
  } catch {
    @core.SolverError::DuplicateConstraint(_) => dup = true
    _ => ()
  }
  assert_true(dup)

  let other = x.to_expr().eq(@core.Expression::from_constant(6.0))
  let mut unk = false
  try {
    s.remove_constraint(other)
  } catch {
    @core.SolverError::UnknownConstraint(_) => unk = true
    _ => ()
  }
  assert_true(unk)

  let mut bad_str = false
  try {
    s.add_edit_variable(x, @core.STRENGTH_REQUIRED)
  } catch {
    @core.SolverError::BadRequiredStrength(_) => bad_str = true
    _ => ()
  }
  assert_true(bad_str)

  s.add_edit_variable(x, @core.STRENGTH_STRONG)
  let mut dup_edit = false
  try {
    s.add_edit_variable(x, @core.STRENGTH_MEDIUM)
  } catch {
    @core.SolverError::DuplicateEditVariable(_) => dup_edit = true
    _ => ()
  }
  assert_true(dup_edit)

  let y = @core.Variable::new(name="y")
  let mut unk_edit = false
  try {
    s.suggest_value(y, 1.0)
  } catch {
    @core.SolverError::UnknownEditVariable(_) => unk_edit = true
    _ => ()
  }
  assert_true(unk_edit)
}
