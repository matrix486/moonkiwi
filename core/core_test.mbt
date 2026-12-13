///|
test "strength constants and creation match kiwi" {
  assert_eq(@core.STRENGTH_REQUIRED, 1_001_001_000.0)
  assert_eq(@core.STRENGTH_STRONG, 1_000_000.0)
  assert_eq(@core.STRENGTH_MEDIUM, 1_000.0)
  assert_eq(@core.STRENGTH_WEAK, 1.0)
  assert_eq(@core.strength_create(1.0, 2.0, 3.0), 1_002_003.0)
  assert_eq(@core.strength_create(0.0, 0.0, 1.0, w=5.0), 5.0)
  assert_eq(@core.strength_create(2000.0, -5.0, 500.0), 1_000_000_500.0)
  assert_eq(@core.strength_clip(-10.0), 0.0)
  assert_eq(@core.strength_clip(9_999_999_999.0), @core.STRENGTH_REQUIRED)
}

///|
test "near_zero boundary around EPS" {
  assert_true(@core.near_zero(0.0))
  assert_true(@core.near_zero(1.0e-9))
  assert_true(@core.near_zero(-1.0e-9))
  assert_false(@core.near_zero(1.0e-7))
  assert_false(@core.near_zero(-1.0e-7))
}

///|
test "variable identity and expression reduction" {
  let x1 = @core.Variable::new(name="x")
  let x2 = @core.Variable::new(name="x")
  assert_true(x1 != x2)
  let expr = x1
    .to_expr()
    .add(x1.to_expr().scale(2.0))
    .sub(x2.to_expr())
    .add_constant(5.0)
  let reduced = expr.reduce()
  assert_eq(reduced.constant(), 5.0)
  assert_eq(reduced.terms().length(), 2)
  assert_eq(reduced.terms()[0].variable(), x1)
  assert_eq(reduced.terms()[0].coefficient(), 3.0)
  assert_eq(reduced.terms()[1].variable(), x2)
  assert_eq(reduced.terms()[1].coefficient(), -1.0)
}

///|
test "expression operators add, sub, neg, and checked div" {
  let x = @core.Variable::new(name="x")
  let y = @core.Variable::new(name="y")
  let combined = (x.to_expr() + y.to_expr().scale(3.0) - x.to_expr().scale(2.0)).reduce()
  assert_eq(combined.terms().length(), 2)
  assert_eq(combined.terms()[0].coefficient(), -1.0)
  assert_eq(combined.terms()[1].coefficient(), 3.0)

  let negated = (-combined).reduce()
  assert_eq(negated.terms()[0].coefficient(), 1.0)
  assert_eq(negated.terms()[1].coefficient(), -3.0)

  let halved = x.to_expr().add_constant(10.0).div(2.0)
  assert_eq(halved.terms()[0].coefficient(), 0.5)
  assert_eq(halved.constant(), 5.0)

  let mut div_zero = false
  try {
    let _ = x.to_expr().div(0.0)
  } catch {
    @core.SolverError::InternalSolverError(_) => div_zero = true
    _ => ()
  }
  assert_true(div_zero)
}

///|
test "cancelling terms reduce to constant" {
  let x = @core.Variable::new(name="x")
  let expr = x.to_expr().sub(x.to_expr()).add_constant(42.0).reduce()
  assert_true(expr.is_constant())
  assert_eq(expr.constant(), 42.0)
}

///|
test "constraint normalization, with_strength, and strength clipping" {
  let a = @core.Variable::new(name="a")
  let b = @core.Variable::new(name="b")
  let cn = a
    .to_expr()
    .le(b.to_expr().add_constant(10.0), strength=@core.STRENGTH_STRONG)
  assert_eq(cn.relation(), @core.Relation::Le)
  assert_eq(cn.strength(), @core.STRENGTH_STRONG)
  assert_eq(cn.expression().constant(), -10.0)
  assert_eq(cn.expression().terms().length(), 2)

  let weaker = cn.with_strength(@core.STRENGTH_WEAK)
  assert_true(weaker != cn)
  assert_eq(weaker.strength(), @core.STRENGTH_WEAK)
  assert_eq(weaker.relation(), @core.Relation::Le)
}
