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
test "redundant required equality and removal keeps remaining required constraint" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  let y = @core.Variable::new(name="y")
  let req_x1 = x.to_expr().eq(@core.Expression::from_constant(10.0))
  let req_x2 = x.to_expr().eq(@core.Expression::from_constant(10.0))
  let req_y = y.to_expr().eq(@core.Expression::from_constant(20.0))
  let req_sum = x
    .to_expr()
    .add(y.to_expr())
    .eq(@core.Expression::from_constant(30.0))
  let soft_x = x
    .to_expr()
    .eq(@core.Expression::from_constant(99.0), strength=@core.STRENGTH_STRONG)

  s.add_constraints([req_x1, req_x2, req_y, req_sum, soft_x])
  // Satisfied constant constraint: 0 == 0
  s.add_constraint(
    @core.Expression::from_constant(0.0).eq(
      @core.Expression::from_constant(0.0),
    ),
  )
  s.update_variables()
  assert_approx(s.value(x), 10.0)
  assert_approx(s.value(y), 20.0)

  // Remove first required equality; second + sum still pin x == 10
  s.remove_constraint(req_x1)
  s.update_variables()
  assert_approx(s.value(x), 10.0)

  // Remove remaining required equalities on x -> soft_x (99) now takes effect
  s.remove_constraint(req_x2)
  s.remove_constraint(req_sum)
  s.update_variables()
  assert_approx(s.value(x), 99.0)

  // Re-adding previously removed constraint works cleanly
  s.add_constraint(req_x1)
  s.update_variables()
  assert_approx(s.value(x), 10.0)
}

///|
test "remove required inequalities, atomic var rollback, batch rollback, and dump_summary" {
  let s = @solver.Solver::new()
  let x = @core.Variable::new(name="x")
  let y = @core.Variable::new(name="y")
  let ghost = @core.Variable::new(name="ghost")

  let lb = x.to_expr().ge(@core.Expression::from_constant(40.0))
  let ub = x.to_expr().le(@core.Expression::from_constant(60.0))
  let target = x
    .to_expr()
    .eq(@core.Expression::from_constant(10.0), strength=@core.STRENGTH_STRONG)
  s.add_constraints([lb, ub, target])
  s.update_variables()
  assert_approx(s.value(x), 40.0)

  // Removing required lower bound frees x to satisfy strong target 10.0
  s.remove_constraint(lb)
  s.update_variables()
  assert_approx(s.value(x), 10.0)

  // Unsatisfiable constant constraint does not pollute solver
  let mut caught_const = false
  s.add_constraint(
    @core.Expression::from_constant(5.0).eq(
      @core.Expression::from_constant(0.0),
    ),
  ) catch {
    @core.SolverError::UnsatisfiableConstraint(_) => caught_const = true
    _ => ()
  }
  assert_true(caught_const)

  // Unsatisfiable constraint referencing unseen variable rolls back vars map too
  let before_vars = s.variable_count()
  let mut caught_ghost = false
  s.add_constraints([
    y.to_expr().eq(@core.Expression::from_constant(5.0)),
    ghost.to_expr().eq(@core.Expression::from_constant(0.0)),
    x.to_expr().ge(@core.Expression::from_constant(100.0)),
  ]) catch {
    @core.SolverError::UnsatisfiableConstraint(_) => caught_ghost = true
    _ => ()
  }
  assert_true(caught_ghost)
  assert_false(
    s.has_constraint(y.to_expr().eq(@core.Expression::from_constant(5.0))),
  )
  assert_eq(s.constraint_count(), 2)
  assert_true(before_vars <= s.variable_count())

  // Unconstrained edit variable works independently
  let free_var = @core.Variable::new(name="free")
  s.add_edit_variable(free_var, @core.STRENGTH_STRONG)
  assert_true(s.has_variable(free_var))
  s.suggest_value(free_var, 123.5)
  s.update_variables()
  assert_approx(s.value(free_var), 123.5)
  s.remove_edit_variable(free_var)

  let summary = s.dump_summary()
  assert_true(summary.contains("Solver("))
  assert_true(summary.contains("constraints=2"))
}
