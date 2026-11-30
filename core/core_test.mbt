///|
test "strength constants and creation match kiwi" {
  assert_eq(@core.STRENGTH_REQUIRED, 1_001_001_000.0)
  assert_eq(@core.STRENGTH_STRONG, 1_000_000.0)
  assert_eq(@core.STRENGTH_MEDIUM, 1_000.0)
  assert_eq(@core.STRENGTH_WEAK, 1.0)
  assert_eq(@core.strength_create(1.0, 2.0, 3.0), 1_002_003.0)
  assert_eq(@core.strength_create(0.0, 0.0, 1.0, w=5.0), 5.0)
  assert_eq(@core.strength_clip(-10.0), 0.0)
  assert_eq(@core.strength_clip(9_999_999_999.0), @core.STRENGTH_REQUIRED)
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
test "cancelling terms reduce to constant" {
  let x = @core.Variable::new(name="x")
  let expr = x.to_expr().sub(x.to_expr()).add_constant(42.0).reduce()
  assert_true(expr.is_constant())
  assert_eq(expr.constant(), 42.0)
}

///|
test "constraint normalization and strength clipping" {
  let a = @core.Variable::new(name="a")
  let b = @core.Variable::new(name="b")
  let cn = a
    .to_expr()
    .le(b.to_expr().add_constant(10.0), strength=@core.STRENGTH_STRONG)
  assert_eq(cn.relation(), @core.Relation::Le)
  assert_eq(cn.strength(), @core.STRENGTH_STRONG)
  assert_eq(cn.expression().constant(), -10.0)
  assert_eq(cn.expression().terms().length(), 2)
}
