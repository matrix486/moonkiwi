///|
test "parse horizontal and vertical VFL with compound predicates and priorities" {
  let r = @vfl.parse_vfl(
    "H:|-[sidebar(>=180,==240@750)]-12-[editor(>=400)]-[inspector(==sidebar@medium)]-|",
  )
  assert_eq(r.orientation, @vfl.Orientation::Horizontal)
  assert_true(r.leading_superview)
  assert_true(r.trailing_superview)
  assert_eq(r.items.length(), 3)
  assert_eq(r.items[0].0.name, "sidebar")
  assert_eq(r.items[0].0.predicates.length(), 2)
  assert_eq(r.items[0].0.predicates[0].op, @vfl.RelOp::Ge)
  assert_eq(r.items[0].0.predicates[1].priority, 750.0)
  assert_eq(r.items[2].0.predicates[0].priority, 500.0)
}

///|
test "compile VFL with metrics, multipliers, HV shorthand, and alignment options" {
  let metrics : Map[String, Double] = Map([("pad", 16.0), ("gap", 10.0)])
  let opts = @vfl.CompileOptions::new(align=[
    @vfl.AlignOption::AlignAllTop,
    @vfl.AlignOption::AlignAllBottom,
  ])
  let compiled = @vfl.compile_vfl(
    [
      "H:|-pad-[nav(==super*0.25@750)]-gap-[main(>=300)]-pad-|", "V:|-pad-[nav]-pad-|",
    ],
    metrics~,
    options=opts,
  )
  assert_eq(compiled.views, ["nav", "main"])
  assert_true(compiled.constraints.length() >= 7)

  // Extended HV: shorthand compiles both axes
  let hv = @vfl.compile_vfl(["HV:|-10-[card]-10-|"])
  assert_eq(hv.views, ["card"])
  assert_eq(hv.constraints.length(), 4)
}

///|
test "VFL error diagnostics report precise spans" {
  let mut empty_err = false
  try {
    let _ = @vfl.parse_vfl("   ")
  } catch {
    @vfl.VflError::EmptyFormat(_) => empty_err = true
    _ => ()
  }
  assert_true(empty_err)

  let mut bad_prio = false
  try {
    let _ = @vfl.parse_vfl("H:|[a(==100@1200)]|")
  } catch {
    @vfl.VflError::InvalidPriority(sp, p) =>
      bad_prio = p == 1200.0 && sp.start > 0
    _ => ()
  }
  assert_true(bad_prio)

  let mut unk_metric = false
  try {
    let _ = @vfl.compile_vfl(["H:|-missing-[a]-|"])
  } catch {
    @vfl.VflError::UnknownMetric(_, _) => unk_metric = true
    _ => ()
  }
  assert_true(unk_metric)

  let mut bad_tok = false
  try {
    let _ = @vfl.parse_vfl("H:|[a]-")
  } catch {
    @vfl.VflError::UnexpectedToken(_, _) => bad_tok = true
    _ => ()
  }
  assert_true(bad_tok)
}

///|
test "priority_to_strength preserves strict monotonic ordering" {
  let s100 = @vfl.priority_to_strength(100.0)
  let s250 = @vfl.priority_to_strength(250.0)
  let s500 = @vfl.priority_to_strength(500.0)
  let s750 = @vfl.priority_to_strength(750.0)
  let s900 = @vfl.priority_to_strength(900.0)
  let s1000 = @vfl.priority_to_strength(1000.0)
  assert_true(s100 < s250)
  assert_true(s250 < s500)
  assert_true(s500 < s750)
  assert_true(s750 < s900)
  assert_true(s900 < s1000)
}
