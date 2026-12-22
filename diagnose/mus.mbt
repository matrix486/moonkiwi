///|
/// A concrete repair suggestion for resolving an unsatisfiable constraint conflict.
#derive(Debug)
pub struct RepairSuggestion {
  constraint_id : String
  source : String
  action : String
  relaxed_violation : Double
}

///|
/// Irreducible conflicting subset (MUS / IIS) report when required constraints are unsatisfiable.
#derive(Debug)
pub struct ConflictReport {
  is_satisfiable : Bool
  mus : Array[@vfl.LayoutConstraint]
  repairs : Array[RepairSuggestion]
}

///|
fn check_subset_satisfiable(
  views : Array[String],
  constraints : Array[@vfl.LayoutConstraint],
  viewport_width : Double,
  viewport_height : Double,
) -> Bool raise @autolayout.LayoutError {
  let solver = @cassowary.Solver::new()
  let view_vars = @autolayout.allocate_view_vars(views)
  for cn in constraints {
    let lowered = @autolayout.lower_constraint(
      cn, view_vars, viewport_width, viewport_height,
    )
    solver.add_constraint(lowered) catch {
      @cassowary.SolverError::UnsatisfiableConstraint => return false
      _ => return false
    }
  }
  true
}

///|
fn measure_relaxed_violation(
  views : Array[String],
  all_required : Array[@vfl.LayoutConstraint],
  relax_id : String,
  viewport_width : Double,
  viewport_height : Double,
) -> Double? raise @autolayout.LayoutError {
  let solver = @cassowary.Solver::new()
  let view_vars = @autolayout.allocate_view_vars(views)
  let mut relaxed_cn : @cassowary.Constraint? = None

  for cn in all_required {
    let effective = if cn.id == relax_id {
      { ..cn, priority: @vfl.PRIORITY_HIGH, }
    } else {
      cn
    }
    let lowered = @autolayout.lower_constraint(
      effective, view_vars, viewport_width, viewport_height,
    )
    solver.add_constraint(lowered) catch {
      _ => return None
    }
    if cn.id == relax_id {
      relaxed_cn = Some(lowered)
    }
  }

  match relaxed_cn {
    Some(rcn) => {
      let viol = rcn.violation(solver) catch { _ => 0.0 }
      Some(viol)
    }
    None => None
  }
}

///|
/// Extracts an exact Minimal Unsatisfiable Subset (MUS / IIS) from `program`'s required
/// constraints using deletion-based minimal core isolation over `sgy1023-crt/cassowary`,
/// and ranks repair suggestions by minimal relaxed violation.
pub fn find_conflict_mus(
  program : @autolayout.CompiledProgram,
) -> ConflictReport raise @autolayout.LayoutError {
  let required : Array[@vfl.LayoutConstraint] = []
  for cn in program.constraints {
    if cn.priority >= @vfl.PRIORITY_REQUIRED {
      required.push(cn)
    }
  }

  if check_subset_satisfiable(
      program.views,
      required,
      program.viewport_width,
      program.viewport_height,
    ) {
    return { is_satisfiable: true, mus: [], repairs: [], }
  }

  // Deletion-based MUS extraction:
  // Maintain active mask; drop constraint i iff remaining active set is still unsatisfiable.
  let n = required.length()
  let keep : Array[Bool] = Array::make(n, true)

  for i = 0; i < n; i = i + 1 {
    keep[i] = false
    let trial : Array[@vfl.LayoutConstraint] = []
    for j = 0; j < n; j = j + 1 {
      if keep[j] {
        trial.push(required[j])
      }
    }
    let sat = check_subset_satisfiable(
      program.views,
      trial,
      program.viewport_width,
      program.viewport_height,
    )
    if sat {
      // Removing required[i] restored satisfiability => required[i] is essential to the MUS.
      keep[i] = true
    }
  }

  let mus : Array[@vfl.LayoutConstraint] = []
  for i = 0; i < n; i = i + 1 {
    if keep[i] {
      mus.push(required[i])
    }
  }

  // Generate repair suggestions for non-implicit user constraints in the MUS
  let repairs : Array[RepairSuggestion] = []
  for cn in mus {
    if cn.id.has_prefix("nonneg.") {
      continue
    }
    match
      measure_relaxed_violation(
        program.views,
        required,
        cn.id,
        program.viewport_width,
        program.viewport_height,
      ) {
      Some(viol) =>
        repairs.push({
          constraint_id: cn.id,
          source: cn.source,
          action: "Relax priority from REQUIRED (1000) to HIGH (750) or remove",
          relaxed_violation: viol,
        })
      None =>
        // If another disjoint conflict exists outside this MUS, measure minimal violation within the MUS itself
        match
          measure_relaxed_violation(
            program.views,
            mus,
            cn.id,
            program.viewport_width,
            program.viewport_height,
          ) {
          Some(viol) =>
            repairs.push({
              constraint_id: cn.id,
              source: cn.source,
              action: "Relax priority from REQUIRED (1000) to HIGH (750) or remove (resolves this MUS core)",
              relaxed_violation: viol,
            })
          None => ()
        }
    }
  }

  // Sort repair suggestions by smallest relaxed violation first (insertion sort, deterministic)
  for i = 1; i < repairs.length(); i = i + 1 {
    let key = repairs[i]
    let mut j = i - 1
    while j >= 0 && repairs[j].relaxed_violation > key.relaxed_violation {
      repairs[j + 1] = repairs[j]
      j = j - 1
    }
    repairs[j + 1] = key
  }

  { is_satisfiable: false, mus, repairs, }
}
