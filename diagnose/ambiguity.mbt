///|
/// Describes a single under-constrained view attribute that has non-zero degrees of freedom.
#derive(Debug)
pub struct AmbiguousAttribute {
  view : String
  attr : @vfl.Attr
  baseline : Double
  min_feasible : Double
  max_feasible : Double
  unbounded_low : Bool
  unbounded_high : Bool
}

///|
/// Combined diagnostic report covering both unsatisfiable conflict cores (MUS)
/// and under-constrained ambiguity intervals.
#derive(Debug)
pub struct DiagnosticReport {
  conflict : ConflictReport
  ambiguities : Array[AmbiguousAttribute]
}

///|
pub fn DiagnosticReport::has_issues(self : DiagnosticReport) -> Bool {
  !self.conflict.is_satisfiable || !self.ambiguities.is_empty()
}

///|
const PROBE_STRENGTH : Double = 0.0001

///|
const PROBE_BOUND : Double = 100_000.0

///|
const AMBIGUITY_EPS : Double = 1.0e-3

///|
fn probe_variable_range(
  solver : @cassowary.Solver,
  v : @cassowary.Variable,
) -> (Double, Double, Double, Bool, Bool) {
  let baseline = solver.value(v)
  solver.add_edit_variable(v, PROBE_STRENGTH) catch {
    _ => return (baseline, baseline, baseline, false, false)
  }

  solver.suggest_value(v, -PROBE_BOUND) catch {
    _ => ()
  }
  let min_val = solver.value(v)

  solver.suggest_value(v, PROBE_BOUND) catch {
    _ => ()
  }
  let max_val = solver.value(v)

  solver.remove_edit_variable(v) catch {
    _ => ()
  }

  let unbounded_low = min_val <= -PROBE_BOUND * 0.5
  let unbounded_high = max_val >= PROBE_BOUND * 0.5
  (baseline, min_val, max_val, unbounded_low, unbounded_high)
}

///|
/// Detects under-constrained (ambiguous) view attributes (`left`, `top`, `width`, `height`)
/// by probing opposing ultra-low-strength perturbations over `sgy1023-crt/cassowary`.
pub fn detect_ambiguities(
  program : @autolayout.CompiledProgram,
) -> Array[AmbiguousAttribute] raise @autolayout.LayoutError {
  let solver = @cassowary.Solver::new()
  let view_vars = @autolayout.allocate_view_vars(program.views)

  for cn in program.constraints {
    let lowered = @autolayout.lower_constraint(
      cn,
      view_vars,
      program.viewport_width,
      program.viewport_height,
    )
    solver.add_constraint(lowered) catch {
      _ => return []
    }
  }

  let out : Array[AmbiguousAttribute] = []
  for vname in program.views {
    match view_vars.get(vname) {
      Some(vv) => {
        let probes : Array[(@vfl.Attr, @cassowary.Variable)] = [
          (@vfl.Attr::Left, vv.left),
          (@vfl.Attr::Top, vv.top),
          (@vfl.Attr::Width, vv.width),
          (@vfl.Attr::Height, vv.height),
        ]
        for pair in probes {
          let (attr, cvar) = pair
          let (baseline, min_v, max_v, u_lo, u_hi) = probe_variable_range(
            solver, cvar,
          )
          if max_v - min_v > AMBIGUITY_EPS {
            out.push({
              view: vname,
              attr,
              baseline,
              min_feasible: min_v,
              max_feasible: max_v,
              unbounded_low: u_lo,
              unbounded_high: u_hi,
            })
          }
        }
      }
      None => ()
    }
  }
  out
}

///|
/// Runs complete AutoLayout diagnosis: first isolates any unsatisfiable conflict core (MUS)
/// and repair suggestions; if satisfiable, detects all ambiguous view attributes and feasible intervals.
pub fn diagnose_program(
  program : @autolayout.CompiledProgram,
) -> DiagnosticReport raise @autolayout.LayoutError {
  let conflict = find_conflict_mus(program)
  if !conflict.is_satisfiable {
    return { conflict, ambiguities: [], }
  }
  let ambiguities = detect_ambiguities(program)
  { conflict, ambiguities, }
}

///|
/// Convenience entry point to compile and diagnose an `AutoLayoutDocument` at a given viewport.
pub fn diagnose_document(
  doc : @autolayout.AutoLayoutDocument,
  viewport_width : Double,
  viewport_height : Double,
) -> DiagnosticReport raise @autolayout.LayoutError {
  let prog = doc.compile(viewport_width, viewport_height)
  diagnose_program(prog)
}
