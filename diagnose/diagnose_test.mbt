///|
fn assert_close(actual : Double, expected : Double) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff < 1.0e-3)
}

///|
test "MUS extractor isolates exact irreducible conflict core and ranks repairs" {
  let doc = @autolayout.AutoLayoutDocument::new()
  // Viewport width is 300px, but left(>=200) + right(>=200) + 16px margins + 8px gap = 424 > 300!
  // Plus an unrelated vertical rule that MUST NOT appear in the MUS.
  doc.add_vfl("H:|-8-[left(>=200)]-8-[right(>=200)]-8-|")
  doc.add_vfl("V:|-10-[left(50)]")
  doc.add_vfl("V:|-10-[right(50)]")

  let prog = doc.compile(300.0, 200.0)
  let report = @diagnose.diagnose_program(prog)
  assert_false(report.conflict.is_satisfiable)
  let mus = report.conflict.mus
  // The 5 horizontal constraints form the exact minimal unsatisfiable subset; vertical rules excluded!
  assert_eq(mus.length(), 5)
  for cn in mus {
    assert_false(cn.source.contains("V:"))
    assert_true(cn.span is Some(_))
  }

  // Formal minimality verification:
  // 1. MUS itself is unsatisfiable
  let mus_prog : @autolayout.CompiledProgram = {
    viewport_width: prog.viewport_width,
    viewport_height: prog.viewport_height,
    active_breakpoint: None,
    views: prog.views,
    constraints: mus,
  }
  let mut mus_is_unsat = false
  try {
    let _ = @autolayout.solve_program(mus_prog)
  } catch {
    _ => mus_is_unsat = true
  }
  assert_true(mus_is_unsat)

  // 2. Dropping ANY SINGLE constraint from MUS restores satisfiability!
  for drop_idx = 0; drop_idx < mus.length(); drop_idx = drop_idx + 1 {
    let sub : Array[@vfl.LayoutConstraint] = []
    for j = 0; j < mus.length(); j = j + 1 {
      if j != drop_idx {
        sub.push(mus[j])
      }
    }
    let sub_prog : @autolayout.CompiledProgram = {
      viewport_width: prog.viewport_width,
      viewport_height: prog.viewport_height,
      active_breakpoint: None,
      views: prog.views,
      constraints: sub,
    }
    let _ = @autolayout.solve_program(sub_prog)
  }

  // Repair suggestions exist and are sorted by relaxed_violation
  assert_true(report.conflict.repairs.length() >= 1)
  assert_close(report.conflict.repairs[0].relaxed_violation, 124.0)
}

///|
test "ambiguity detector distinguishes fully-constrained vs bounded floating views" {
  let doc = @autolayout.AutoLayoutDocument::new()
  // 'pinned' is completely determined in both X and Y
  doc.add_vfl("H:|-20-[pinned(100)]")
  doc.add_vfl("V:|-20-[pinned(40)]")
  // 'floater' has width=100, height=50, top=100, and left bounded in [50, 350] with no fixed X!
  doc.add_vfl("H:|-(>=50)-[floater(100)]-(>=50)-|")
  doc.add_vfl("V:|-100-[floater(50)]")

  let report = @diagnose.diagnose_document(doc, 500.0, 300.0)
  assert_true(report.conflict.is_satisfiable)
  assert_eq(report.ambiguities.length(), 1)
  let amb = report.ambiguities[0]
  assert_eq(amb.view, "floater")
  assert_eq(amb.attr, @vfl.Attr::Left)
  assert_close(amb.min_feasible.unwrap(), 50.0)
  assert_close(amb.max_feasible.unwrap(), 350.0)
  assert_false(amb.unbounded_low)
  assert_false(amb.unbounded_high)
  assert_false(amb.is_unbounded())
  assert_eq(amb.format_interval(), "[50, 350]")
}

///|
test "ambiguity detector certifies doubly-unbounded and half-bounded intervals exactly" {
  // 1. Doubly unbounded horizontal position: H:[free_x(100)], V:|-20-[free_x(40)]
  let free_doc = @autolayout.AutoLayoutDocument::new()
  free_doc.add_vfl("H:[free_x(100)]")
  free_doc.add_vfl("V:|-20-[free_x(40)]")
  let free_rep = @diagnose.diagnose_document(free_doc, 500.0, 300.0)
  assert_true(free_rep.conflict.is_satisfiable)
  assert_eq(free_rep.ambiguities.length(), 1)
  let a0 = free_rep.ambiguities[0]
  assert_eq(a0.view, "free_x")
  assert_eq(a0.attr, @vfl.Attr::Left)
  assert_eq(a0.min_feasible, None)
  assert_eq(a0.max_feasible, None)
  assert_true(a0.unbounded_low)
  assert_true(a0.unbounded_high)
  assert_true(a0.is_unbounded())
  assert_eq(a0.format_interval(), "(-inf, +inf)")

  // 2. Half-bounded below: H:|-(>=50)-[right_open(100)] -> left in [50, +inf)
  let right_open = @autolayout.AutoLayoutDocument::new()
  right_open.add_vfl("H:|-(>=50)-[right_open(100)]")
  right_open.add_vfl("V:|-20-[right_open(40)]")
  let ro_rep = @diagnose.diagnose_document(right_open, 500.0, 300.0)
  assert_eq(ro_rep.ambiguities.length(), 1)
  let a1 = ro_rep.ambiguities[0]
  assert_close(a1.min_feasible.unwrap(), 50.0)
  assert_eq(a1.max_feasible, None)
  assert_false(a1.unbounded_low)
  assert_true(a1.unbounded_high)
  assert_eq(a1.format_interval(), "[50, +inf)")

  // 3. Half-bounded above: H:[left_open(100)]-(>=50)-| in 500px -> left in (-inf, 350]
  let left_open = @autolayout.AutoLayoutDocument::new()
  left_open.add_vfl("H:[left_open(100)]-(>=50)-|")
  left_open.add_vfl("V:|-20-[left_open(40)]")
  let lo_rep = @diagnose.diagnose_document(left_open, 500.0, 300.0)
  assert_eq(lo_rep.ambiguities.length(), 1)
  let a2 = lo_rep.ambiguities[0]
  assert_eq(a2.min_feasible, None)
  assert_close(a2.max_feasible.unwrap(), 350.0)
  assert_true(a2.unbounded_low)
  assert_false(a2.unbounded_high)
  assert_eq(a2.format_interval(), "(-inf, 350]")

  // 4. Unconstrained width & left: H:[box], V:|-20-[box(40)] -> left in (-inf, +inf), width in [0, +inf)
  let open_both = @autolayout.AutoLayoutDocument::new()
  open_both.add_vfl("H:[box]")
  open_both.add_vfl("V:|-20-[box(40)]")
  let ob_rep = @diagnose.diagnose_document(open_both, 500.0, 300.0)
  assert_eq(ob_rep.ambiguities.length(), 2)
  assert_eq(ob_rep.ambiguities[0].attr, @vfl.Attr::Left)
  assert_eq(ob_rep.ambiguities[0].format_interval(), "(-inf, +inf)")
  assert_eq(ob_rep.ambiguities[1].attr, @vfl.Attr::Width)
  assert_close(ob_rep.ambiguities[1].min_feasible.unwrap(), 0.0)
  assert_eq(ob_rep.ambiguities[1].max_feasible, None)
  assert_false(ob_rep.ambiguities[1].unbounded_low)
  assert_true(ob_rep.ambiguities[1].unbounded_high)
  assert_eq(ob_rep.ambiguities[1].format_interval(), "[0, +inf)")
}

///|
test "ambiguity detector handles huge finite viewports and low-priority @1 soft constraints" {
  // Huge 500,000px viewport MUST stay bounded [50, 499850] without clamping or false unboundedness
  let huge = @autolayout.AutoLayoutDocument::new()
  huge.add_vfl("H:|-(>=50)-[wide(100)]-(>=50)-|")
  huge.add_vfl("V:|-100-[wide(50)]")
  let huge_rep = @diagnose.diagnose_document(huge, 500_000.0, 300.0)
  assert_eq(huge_rep.ambiguities.length(), 1)
  let ha = huge_rep.ambiguities[0]
  assert_false(ha.unbounded_low)
  assert_false(ha.unbounded_high)
  assert_close(ha.min_feasible.unwrap(), 50.0)
  assert_close(ha.max_feasible.unwrap(), 499_850.0)

  // Coupled views with lowest VFL priority (@1): probe must NOT break @1 soft width constraint
  let coupled = @autolayout.AutoLayoutDocument::new()
  coupled.add_vfl("H:|-(>=50)-[a(>=100,==150@1)]-10-[b(>=100)]-(>=50)-|")
  coupled.add_vfl("V:|-10-[a(40)]")
  coupled.add_vfl("V:|-10-[b(40)]")
  let c_rep = @diagnose.diagnose_document(coupled, 500.0, 200.0)
  // a.width is fixed to 150 by @1; ambiguous attributes are a.left [50, 190], b.left [210, 350], b.width [100, 240]
  assert_eq(c_rep.ambiguities.length(), 3)
  for amb in c_rep.ambiguities {
    assert_false(amb.is_unbounded())
    if amb.view == "a" && amb.attr == @vfl.Attr::Left {
      assert_close(amb.min_feasible.unwrap(), 50.0)
      assert_close(amb.max_feasible.unwrap(), 190.0)
    } else if amb.view == "b" && amb.attr == @vfl.Attr::Left {
      assert_close(amb.min_feasible.unwrap(), 210.0)
      assert_close(amb.max_feasible.unwrap(), 350.0)
    } else if amb.view == "b" && amb.attr == @vfl.Attr::Width {
      assert_close(amb.min_feasible.unwrap(), 100.0)
      assert_close(amb.max_feasible.unwrap(), 240.0)
    } else {
      assert_true(false)
    }
  }
}

///|
test "unique optimal soft-constraint layouts never report false ambiguities" {
  // 1. Close competing priorities (@250 vs @250.00001 and @250.0000001)
  let close = @autolayout.AutoLayoutDocument::new()
  close.add_vfl("H:|[a(==100@250)][b(==100@250.00001)]|")
  close.add_vfl("V:|[a]|")
  close.add_vfl("V:|[b]|")
  let r_close = @diagnose.diagnose_document(close, 500.0, 200.0)
  assert_false(r_close.has_issues())

  let super_close = @autolayout.AutoLayoutDocument::new()
  super_close.add_vfl("H:|[a(==100@250)][b(==100@250.0000001)]|")
  super_close.add_vfl("V:|[a]|")
  super_close.add_vfl("V:|[b]|")
  assert_false(
    @diagnose.diagnose_document(super_close, 500.0, 200.0).has_issues(),
  )

  // 2. Close intrinsic hugging priorities
  let hug = @autolayout.AutoLayoutDocument::new()
  hug.add_view("a", intrinsic_width=Some(100.0), hugging_h=250.00001)
  hug.add_view("b", intrinsic_width=Some(100.0), hugging_h=250.0)
  hug.add_vfl("H:|[a][b]|")
  hug.add_vfl("V:|[a]|")
  hug.add_vfl("V:|[b]|")
  assert_false(@diagnose.diagnose_document(hug, 500.0, 100.0).has_issues())

  // 3. Very low positive priority (@0.00001)
  let tiny = @autolayout.AutoLayoutDocument::new()
  tiny.add_vfl("H:|-10-[a(==100@0.00001)]")
  tiny.add_vfl("V:|-10-[a(40)]")
  assert_false(@diagnose.diagnose_document(tiny, 500.0, 100.0).has_issues())

  // 4. Integer @250 soft constraint coupled via large required multiplier (*20000) & tiny aspect ratio
  let mult = @autolayout.AutoLayoutDocument::new()
  mult.add_vfl("H:|-10-[a(==100@250)]-10-[b(==a*20000)]")
  mult.add_vfl("V:|-10-[a(40)]")
  mult.add_vfl("V:|-10-[b(40)]")
  assert_false(@diagnose.diagnose_document(mult, 500.0, 100.0).has_issues())

  let aspect = @autolayout.AutoLayoutDocument::new()
  aspect.add_vfl("H:|-10-[a(==100@250)]")
  aspect.add_vfl("V:|-10-[a]")
  aspect.add_aspect_ratio("a.ratio", "a", 0.00001)
  assert_false(@diagnose.diagnose_document(aspect, 500.0, 500.0).has_issues())

  // 5. Violated @999 coupled by position to satisfied @1 width (variable-level component decoupling)
  let decoupled = @autolayout.AutoLayoutDocument::new()
  decoupled.add_vfl("H:|[a(>=200,==100@999)]-10-[b(==100@1)]")
  decoupled.add_vfl("V:|[a]|")
  decoupled.add_vfl("V:|[b]|")
  assert_false(
    @diagnose.diagnose_document(decoupled, 500.0, 100.0).has_issues(),
  )

  // 6. Violated @999 tie broken uniquely by @1 equality
  let broken = @autolayout.AutoLayoutDocument::new()
  broken.add_vfl("H:|[a(==100@999,==75@1)][b(==100@999)]|")
  broken.add_vfl("V:|[a]|")
  broken.add_vfl("V:|[b]|")
  assert_false(@diagnose.diagnose_document(broken, 150.0, 100.0).has_issues())
}

///|
test "equal-strength competing soft constraints report exact tied optimal-face intervals" {
  // Equal @500 competing widths in 500px -> optimal face has a.width in [100, 400]
  let tied = @autolayout.AutoLayoutDocument::new()
  tied.add_vfl("H:|[a(==100@500)][b(==100@500)]|")
  tied.add_vfl("V:|[a]|")
  tied.add_vfl("V:|[b]|")
  let rep = @diagnose.diagnose_document(tied, 500.0, 100.0)
  assert_eq(rep.ambiguities.length(), 3)
  assert_eq(rep.ambiguities[0].view, "a")
  assert_eq(rep.ambiguities[0].attr, @vfl.Attr::Width)
  assert_close(rep.ambiguities[0].min_feasible.unwrap(), 100.0)
  assert_close(rep.ambiguities[0].max_feasible.unwrap(), 400.0)

  // @999 tie [50, 100] narrowed precisely by lower-tier >=60@1 -> a.width in [60, 100], b.width in [50, 90]
  let tiered = @autolayout.AutoLayoutDocument::new()
  tiered.add_vfl("H:|[a(==100@999,>=60@1)][b(==100@999)]|")
  tiered.add_vfl("V:|[a]|")
  tiered.add_vfl("V:|[b]|")
  let trep = @diagnose.diagnose_document(tiered, 150.0, 100.0)
  assert_eq(trep.ambiguities.length(), 3)
  assert_close(trep.ambiguities[0].min_feasible.unwrap(), 60.0)
  assert_close(trep.ambiguities[0].max_feasible.unwrap(), 100.0)
  assert_close(trep.ambiguities[2].min_feasible.unwrap(), 50.0)
  assert_close(trep.ambiguities[2].max_feasible.unwrap(), 90.0)
}

///|
test "fully determined layout produces zero conflicts and zero ambiguities" {
  let doc = @autolayout.AutoLayoutDocument::new()
  doc.add_vfl("H:|-10-[a(100)]-10-[b]-10-|")
  doc.add_vfl("V:|-10-[a]-10-|")
  doc.add_vfl("V:|-10-[b]-10-|")

  let report = @diagnose.diagnose_document(doc, 400.0, 200.0)
  assert_false(report.has_issues())
}
