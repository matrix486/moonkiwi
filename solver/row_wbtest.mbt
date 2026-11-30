///|
test "row insert, cancel, reverse, solve, and substitute" {
  let s1 = Symbol::new(1, SymbolKind::External)
  let s2 = Symbol::new(2, SymbolKind::Slack)
  let s3 = Symbol::new(3, SymbolKind::External)

  // 2*s1 + 4*s2 - 10 = 0
  let r = Row::new(-10.0)
  r.insert_symbol(s1, 2.0)
  r.insert_symbol(s2, 4.0)
  assert_eq(r.coefficient_for(s1), 2.0)
  assert_eq(r.coefficient_for(s3), 0.0)

  // Solve for s1 => s1 = 5 - 2*s2
  r.solve_for_symbol(s1)
  assert_eq(r.constant, 5.0)
  assert_eq(r.coefficient_for(s1), 0.0)
  assert_eq(r.coefficient_for(s2), -2.0)

  // Substitute s1 into r2: s3 = 1 + 3*s1 => s3 = 16 - 6*s2
  let r2 = Row::new(1.0)
  r2.insert_symbol(s1, 3.0)
  r2.substitute(s1, r)
  assert_eq(r2.constant, 16.0)
  assert_eq(r2.coefficient_for(s1), 0.0)
  assert_eq(r2.coefficient_for(s2), -6.0)

  // Pivot r from s1 to s2: s1 = 5 - 2*s2 => s2 = 2.5 - 0.5*s1
  r.solve_for_symbols(s1, s2)
  assert_eq(r.constant, 2.5)
  assert_eq(r.coefficient_for(s1), -0.5)
  assert_eq(r.coefficient_for(s2), 0.0)

  // Cancellation to near zero removes cell
  r.insert_symbol(s1, 0.5)
  assert_eq(r.coefficient_for(s1), 0.0)
  assert_true(r.cells.is_empty())
}
