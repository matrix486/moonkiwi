///|
/// Describes a single under-constrained view attribute that has non-zero degrees of freedom.
///
/// - When bounded below, `unbounded_low` is `false` and `min_feasible` is `Some(lower_bound)`.
/// - When unbounded below (`-inf`), `unbounded_low` is `true` and `min_feasible` is `None`.
/// - When bounded above, `unbounded_high` is `false` and `max_feasible` is `Some(upper_bound)`.
/// - When unbounded above (`+inf`), `unbounded_high` is `true` and `max_feasible` is `None`.
#derive(Debug)
pub struct AmbiguousAttribute {
  view : String
  attr : @vfl.Attr
  baseline : Double
  min_feasible : Double?
  max_feasible : Double?
  unbounded_low : Bool
  unbounded_high : Bool
}

///|
/// Returns `true` if either endpoint of the feasible interval is unbounded (`-inf` or `+inf`).
pub fn AmbiguousAttribute::is_unbounded(self : AmbiguousAttribute) -> Bool {
  self.unbounded_low || self.unbounded_high
}

///|
/// Formats the feasible interval in standard mathematical notation, e.g.
/// `"[50, 350]"`, `"[50, +inf)"`, `"(-inf, 350]"`, or `"(-inf, +inf)"`.
pub fn AmbiguousAttribute::format_interval(self : AmbiguousAttribute) -> String {
  let lo = match self.min_feasible {
    Some(v) => "[\{v}"
    None => "(-inf"
  }
  let hi = match self.max_feasible {
    Some(v) => "\{v}]"
    None => "+inf)"
  }
  "\{lo}, \{hi}"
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
const AMBIGUITY_EPS : Double = 1.0e-3

///|
fn clean_zero(v : Double) -> Double {
  if v.abs() < 1.0e-11 {
    0.0
  } else {
    v
  }
}

///|
/// Lowers a constraint into its homogeneous recession-cone form (`constant = 0`, superview
/// terms dropped, required strength). By convex analysis (Rockafellar Theorem 8.7), a direction
/// `d` belongs to the recession cone of the optimal solution face `F*` of a piecewise-linear L1
/// Cassowary system iff `d` satisfies every required AND positive-weight soft constraint in
/// homogeneous form.
fn lower_homogeneous_constraint(
  cn : @vfl.LayoutConstraint,
  view_vars : Map[String, @autolayout.ViewVars],
) -> @cassowary.Constraint? raise @autolayout.LayoutError {
  let terms : Array[(@cassowary.Variable, Double)] = []
  for t in cn.terms {
    let c = t.coeff
    match t.ref_ {
      @vfl.VarRef::Super(_) => ()
      @vfl.VarRef::View(vname, attr) =>
        match view_vars.get(vname) {
          Some(vv) =>
            match attr {
              @vfl.Attr::Left => terms.push((vv.left, c))
              @vfl.Attr::Top => terms.push((vv.top, c))
              @vfl.Attr::Width => terms.push((vv.width, c))
              @vfl.Attr::Height => terms.push((vv.height, c))
              @vfl.Attr::Right => {
                terms.push((vv.left, c))
                terms.push((vv.width, c))
              }
              @vfl.Attr::Bottom => {
                terms.push((vv.top, c))
                terms.push((vv.height, c))
              }
              @vfl.Attr::CenterX => {
                terms.push((vv.left, c))
                terms.push((vv.width, c * 0.5))
              }
              @vfl.Attr::CenterY => {
                terms.push((vv.top, c))
                terms.push((vv.height, c * 0.5))
              }
            }
          None =>
            raise @autolayout.LayoutError::SolverFailure(
              "Missing view variables for '\{vname}'",
            )
        }
    }
  }
  if terms.is_empty() {
    return None
  }
  let expr = @cassowary.Expression::new(terms, constant=0.0)
  let rel = match cn.op {
    @vfl.RelOp::Eq => @cassowary.Relation::Equal
    @vfl.RelOp::Le => @cassowary.Relation::LessEqual
    @vfl.RelOp::Ge => @cassowary.Relation::GreaterEqual
  }
  Some(@cassowary.Constraint::new(expr, rel, strength=@cassowary.required()))
}

///|
/// Builds the homogeneous recession-cone solver `rec(F*)` for exact unboundedness certification.
fn build_recession_solver(
  program : @autolayout.CompiledProgram,
) -> (@cassowary.Solver, Map[String, @autolayout.ViewVars]) raise @autolayout.LayoutError {
  let ray_solver = @cassowary.Solver::new()
  let ray_vars = @autolayout.allocate_view_vars(program.views)
  for cn in program.constraints {
    match lower_homogeneous_constraint(cn, ray_vars) {
      Some(hcn) => ray_solver.add_constraint(hcn) catch { _ => () }
      None => ()
    }
  }
  (ray_solver, ray_vars)
}

///|
/// Certifies whether `v` admits a recession ray with `d_v == direction` (`+1.0` or `-1.0`)
/// in the exact optimal-face recession cone `rec(F*)`.
fn has_recession_ray(
  ray_solver : @cassowary.Solver,
  v : @cassowary.Variable,
  direction : Double,
) -> Bool {
  let probe = @cassowary.Constraint::new(
    @cassowary.Expression::new([(v, 1.0)], constant=-direction),
    @cassowary.Relation::Equal,
    strength=@cassowary.required(),
  )
  let mut sat = true
  ray_solver.add_constraint(probe) catch {
    _ => sat = false
  }
  if sat {
    ray_solver.remove_constraint(probe) catch {
      _ => ()
    }
  }
  sat
}

///|
/// Chooses a probe edit strength strictly smaller than every soft constraint's effective slope
/// while remaining safely above Cassowary's internal `1e-8` zero tolerance.
fn compute_probe_strength(program : @autolayout.CompiledProgram) -> Double {
  let mut min_slope = 1.0
  for cn in program.constraints {
    if cn.priority < @vfl.PRIORITY_REQUIRED {
      let s = @vfl.priority_to_strength(cn.priority)
      let mut min_c = 1.0
      let mut has_view = false
      for t in cn.terms {
        match t.ref_ {
          @vfl.VarRef::View(_, attr) => {
            let eff_c = match attr {
              @vfl.Attr::CenterX | @vfl.Attr::CenterY => t.coeff.abs() * 0.5
              _ => t.coeff.abs()
            }
            if eff_c > 0.0 && (!has_view || eff_c < min_c) {
              min_c = eff_c
              has_view = true
            }
          }
          @vfl.VarRef::Super(_) => ()
        }
      }
      let slope = s * min_c
      if slope > 0.0 && slope < min_slope {
        min_slope = slope
      }
    }
  }
  let candidate = min_slope * 1.0e-3
  if candidate > 1.0e-4 {
    1.0e-4
  } else if candidate < 1.0e-7 {
    1.0e-7
  } else {
    candidate
  }
}

///|
/// Computes a characteristic geometric scale from viewport dimensions and constraint constants
/// so finite-bound probing reaches exact face boundaries in a single step even on huge layouts.
fn compute_problem_scale(program : @autolayout.CompiledProgram) -> Double {
  let mut scale = 1024.0
  if program.viewport_width.abs() > scale {
    scale = program.viewport_width.abs()
  }
  if program.viewport_height.abs() > scale {
    scale = program.viewport_height.abs()
  }
  for cn in program.constraints {
    let c = cn.constant.abs()
    if c > scale {
      scale = c
    }
  }
  scale
}

///|
/// Finds the exact finite extreme (`direction = -1.0` for min, `+1.0` for max) of a variable
/// already certified bounded in that direction by `has_recession_ray`.
/// Escalates the probe target geometrically until the solver stops strictly before `target`,
/// eliminating any fixed cap such as `±100_000`.
fn probe_finite_bound(
  solver : @cassowary.Solver,
  v : @cassowary.Variable,
  baseline : Double,
  direction : Double,
  initial_scale : Double,
  probe_strength : Double,
) -> Double {
  solver.add_edit_variable(v, probe_strength) catch {
    _ => return baseline
  }
  let mut step = initial_scale * 4.0
  let base_step = baseline.abs() + 1024.0
  if base_step > step {
    step = base_step
  }
  let mut best = baseline
  for _iter = 0; _iter < 14; _iter = _iter + 1 {
    let target = baseline + direction * step
    solver.suggest_value(v, target) catch {
      _ => break
    }
    let val = solver.value(v)
    best = val
    let hit_wall = if direction > 0.0 {
      val < target - AMBIGUITY_EPS
    } else {
      val > target + AMBIGUITY_EPS
    }
    if hit_wall {
      break
    }
    if step > 1.0e12 {
      break
    }
    step = step * 10.0
  }
  solver.remove_edit_variable(v) catch {
    _ => ()
  }
  clean_zero(best)
}

///|
/// Detects under-constrained (ambiguous) view attributes (`left`, `top`, `width`, `height`)
/// with exact unboundedness certification via the optimal-face recession cone `rec(F*)`
/// and adaptive finite-bound probing over `sgy1023-crt/cassowary`.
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

  // Snapshot baseline solved values before any probing mutates the tableau basis
  let baselines : Map[String, (Double, Double, Double, Double)] = Map([])
  for vname in program.views {
    match view_vars.get(vname) {
      Some(vv) =>
        baselines.set(
          vname,
          (
            clean_zero(solver.value(vv.left)),
            clean_zero(solver.value(vv.top)),
            clean_zero(solver.value(vv.width)),
            clean_zero(solver.value(vv.height)),
          ),
        )
      None => ()
    }
  }

  let (ray_solver, ray_vars) = build_recession_solver(program)
  let probe_strength = compute_probe_strength(program)
  let problem_scale = compute_problem_scale(program)

  let out : Array[AmbiguousAttribute] = []
  for vname in program.views {
    match (view_vars.get(vname), ray_vars.get(vname), baselines.get(vname)) {
      (Some(vv), Some(rv), Some((b_left, b_top, b_width, b_height))) => {
        let probes : Array[
          (@vfl.Attr, @cassowary.Variable, @cassowary.Variable, Double),
        ] = [
          (@vfl.Attr::Left, vv.left, rv.left, b_left),
          (@vfl.Attr::Top, vv.top, rv.top, b_top),
          (@vfl.Attr::Width, vv.width, rv.width, b_width),
          (@vfl.Attr::Height, vv.height, rv.height, b_height),
        ]
        for entry in probes {
          let (attr, cvar, rvar, baseline) = entry
          let u_lo = has_recession_ray(ray_solver, rvar, -1.0)
          let u_hi = has_recession_ray(ray_solver, rvar, 1.0)
          let min_feasible : Double? = if u_lo {
            None
          } else {
            Some(
              probe_finite_bound(
                solver, cvar, baseline, -1.0, problem_scale, probe_strength,
              ),
            )
          }
          let max_feasible : Double? = if u_hi {
            None
          } else {
            Some(
              probe_finite_bound(
                solver, cvar, baseline, 1.0, problem_scale, probe_strength,
              ),
            )
          }
          let is_ambiguous = match (min_feasible, max_feasible) {
            (Some(lo), Some(hi)) => hi - lo > AMBIGUITY_EPS
            _ => true
          }
          if is_ambiguous {
            out.push({
              view: vname,
              attr,
              baseline,
              min_feasible,
              max_feasible,
              unbounded_low: u_lo,
              unbounded_high: u_hi,
            })
          }
        }
      }
      _ => ()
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
