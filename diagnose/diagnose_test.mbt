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
test "ambiguity detector distinguishes fully-constrained vs floating views" {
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
  assert_close(amb.min_feasible, 50.0)
  assert_close(amb.max_feasible, 350.0)
  assert_false(amb.unbounded_low)
  assert_false(amb.unbounded_high)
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
