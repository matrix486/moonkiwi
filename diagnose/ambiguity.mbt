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
fn attr_of_slot(slot : Int32) -> @vfl.Attr {
  match slot {
    0 => @vfl.Attr::Left
    1 => @vfl.Attr::Top
    2 => @vfl.Attr::Width
    _ => @vfl.Attr::Height
  }
}

///|
fn var_of_slot(vv : @autolayout.ViewVars, slot : Int32) -> @cassowary.Variable {
  match slot {
    0 => vv.left
    1 => vv.top
    2 => vv.width
    _ => vv.height
  }
}

///|
/// Builds the linear expression `(terms, constant)` of `cn` over `view_vars`.
fn build_constraint_terms(
  cn : @vfl.LayoutConstraint,
  view_vars : Map[String, @autolayout.ViewVars],
  viewport_width : Double,
  viewport_height : Double,
) -> (Array[(@cassowary.Variable, Double)], Double) raise @autolayout.LayoutError {
  let terms : Array[(@cassowary.Variable, Double)] = []
  let mut constant = cn.constant
  for t in cn.terms {
    let c = t.coeff
    match t.ref_ {
      @vfl.VarRef::Super(attr) => {
        let sup_val = match attr {
          @vfl.Attr::Left | @vfl.Attr::Top => 0.0
          @vfl.Attr::Right | @vfl.Attr::Width => viewport_width
          @vfl.Attr::Bottom | @vfl.Attr::Height => viewport_height
          @vfl.Attr::CenterX => viewport_width * 0.5
          @vfl.Attr::CenterY => viewport_height * 0.5
        }
        constant = constant + c * sup_val
      }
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
  (terms, constant)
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
  let (terms, _) = build_constraint_terms(cn, view_vars, 0.0, 0.0)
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
  views : Array[String],
  constraints : Array[@vfl.LayoutConstraint],
) -> (@cassowary.Solver, Map[String, @autolayout.ViewVars]) raise @autolayout.LayoutError {
  let ray_solver = @cassowary.Solver::new()
  let ray_vars = @autolayout.allocate_view_vars(views)
  for cn in constraints {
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
/// Computes a characteristic geometric scale from viewport dimensions and constraint constants
/// so finite-bound probing reaches exact face boundaries in a single step even on huge layouts.
fn compute_problem_scale(
  viewport_width : Double,
  viewport_height : Double,
  constraints : Array[@vfl.LayoutConstraint],
) -> Double {
  let mut scale = 1024.0
  if viewport_width.abs() > scale {
    scale = viewport_width.abs()
  }
  if viewport_height.abs() > scale {
    scale = viewport_height.abs()
  }
  for cn in constraints {
    let c = cn.constant.abs()
    if c > scale {
      scale = c
    }
  }
  scale
}

///|
/// Evaluates the exact nonnegative violation of `cn` at the current variable assignments of `solver`.
fn eval_constraint_violation(
  cn : @vfl.LayoutConstraint,
  solver : @cassowary.Solver,
  view_vars : Map[String, @autolayout.ViewVars],
  viewport_width : Double,
  viewport_height : Double,
) -> Double raise @autolayout.LayoutError {
  let mut res = cn.constant
  for t in cn.terms {
    let c = t.coeff
    let val = match t.ref_ {
      @vfl.VarRef::Super(attr) =>
        match attr {
          @vfl.Attr::Left | @vfl.Attr::Top => 0.0
          @vfl.Attr::Right | @vfl.Attr::Width => viewport_width
          @vfl.Attr::Bottom | @vfl.Attr::Height => viewport_height
          @vfl.Attr::CenterX => viewport_width * 0.5
          @vfl.Attr::CenterY => viewport_height * 0.5
        }
      @vfl.VarRef::View(vname, attr) =>
        match view_vars.get(vname) {
          Some(vv) =>
            match attr {
              @vfl.Attr::Left => solver.value(vv.left)
              @vfl.Attr::Top => solver.value(vv.top)
              @vfl.Attr::Width => solver.value(vv.width)
              @vfl.Attr::Height => solver.value(vv.height)
              @vfl.Attr::Right => solver.value(vv.left) + solver.value(vv.width)
              @vfl.Attr::Bottom =>
                solver.value(vv.top) + solver.value(vv.height)
              @vfl.Attr::CenterX =>
                solver.value(vv.left) + solver.value(vv.width) * 0.5
              @vfl.Attr::CenterY =>
                solver.value(vv.top) + solver.value(vv.height) * 0.5
            }
          None =>
            raise @autolayout.LayoutError::SolverFailure(
              "Missing view variables for '\{vname}'",
            )
        }
    }
    res = res + c * val
  }
  match cn.op {
    @vfl.RelOp::Eq => res.abs()
    @vfl.RelOp::Le => if res > 0.0 { res } else { 0.0 }
    @vfl.RelOp::Ge => if res < 0.0 { -res } else { 0.0 }
  }
}

///|
priv struct WeightBand {
  constraints : Array[@vfl.LayoutConstraint]
  weights : Array[Double]
  z_star_raw : Double
}

///|
/// Computes the exact weighted soft objective `Z_band(y) = sum_j w_j * violation_j(y)` for a band.
fn eval_band_objective(
  band : WeightBand,
  solver : @cassowary.Solver,
  view_vars : Map[String, @autolayout.ViewVars],
  viewport_width : Double,
  viewport_height : Double,
) -> Double raise @autolayout.LayoutError {
  let mut total = 0.0
  for i = 0; i < band.constraints.length(); i = i + 1 {
    let viol = eval_constraint_violation(
      band.constraints[i],
      solver,
      view_vars,
      viewport_width,
      viewport_height,
    )
    total = total + band.weights[i] * viol
  }
  total
}

///|
/// Splits soft constraints into descending weight bands whenever adjacent weights are separated
/// by more than `band_gap` (`>= 1e4`), keeping every within-band normalized coefficient strictly
/// in `[1.0, band_gap]` so Cassowary's internal `1e-8` zero cutoff can never drop a lower-tier term.
fn partition_weight_bands(
  soft_cns : Array[@vfl.LayoutConstraint],
  soft_weights : Array[Double],
  soft_viols : Array[Double],
  all_cns : Array[@vfl.LayoutConstraint],
) -> Array[(Array[@vfl.LayoutConstraint], Array[Double], Array[Double])] {
  let m = soft_cns.length()
  if m == 0 {
    return []
  }

  // Estimate maximum coefficient dynamic range in this component to avoid splitting bands
  // that could legitimately trade off through extreme multipliers.
  let mut min_c = 1.0
  let mut max_c = 1.0
  for cn in all_cns {
    for t in cn.terms {
      let c = t.coeff.abs()
      if c > 0.0 {
        if c < min_c {
          min_c = c
        }
        if c > max_c {
          max_c = c
        }
      }
    }
  }
  let coeff_ratio = max_c / min_c
  let raw_gap = 1.0e4 * coeff_ratio
  let band_gap = if raw_gap > 1.0e6 { 1.0e6 } else { raw_gap }

  // Sort indices by weight descending (deterministic insertion sort)
  let order : Array[Int32] = Array::makei(m, fn(i) { i })
  for i = 1; i < m; i = i + 1 {
    let key = order[i]
    let key_w = soft_weights[key]
    let mut j = i - 1
    while j >= 0 && soft_weights[order[j]] < key_w {
      order[j + 1] = order[j]
      j = j - 1
    }
    order[j + 1] = key
  }

  let bands : Array[
    (Array[@vfl.LayoutConstraint], Array[Double], Array[Double]),
  ] = []
  let mut cur_cns : Array[@vfl.LayoutConstraint] = [soft_cns[order[0]]]
  let mut cur_ws : Array[Double] = [soft_weights[order[0]]]
  let mut cur_vs : Array[Double] = [soft_viols[order[0]]]
  let mut band_top_w = soft_weights[order[0]]

  for k = 1; k < m; k = k + 1 {
    let idx = order[k]
    let w = soft_weights[idx]
    if w > 0.0 && band_top_w / w > band_gap {
      bands.push((cur_cns, cur_ws, cur_vs))
      cur_cns = [soft_cns[idx]]
      cur_ws = [w]
      cur_vs = [soft_viols[idx]]
      band_top_w = w
    } else {
      cur_cns.push(soft_cns[idx])
      cur_ws.push(w)
      cur_vs.push(soft_viols[idx])
    }
  }
  bands.push((cur_cns, cur_ws, cur_vs))
  bands
}

///|
/// Locks a single weight band onto `face_solver` using strictly REQUIRED hard constraints.
/// Returns `true` on success, `false` if locking failed.
fn lock_weight_band(
  face_solver : @cassowary.Solver,
  face_vars : Map[String, @autolayout.ViewVars],
  band_idx : Int32,
  band_cns : Array[@vfl.LayoutConstraint],
  band_ws : Array[Double],
  band_vs : Array[Double],
  viewport_width : Double,
  viewport_height : Double,
) -> Bool raise @autolayout.LayoutError {
  let mut max_viol = 0.0
  let mut w_min : Double? = None
  for i = 0; i < band_cns.length(); i = i + 1 {
    if band_vs[i] > max_viol {
      max_viol = band_vs[i]
    }
    let w = band_ws[i]
    match w_min {
      Some(cur) => if w < cur { w_min = Some(w) }
      None => w_min = Some(w)
    }
  }

  // Zero-violation band: promote every constraint in this band directly to REQUIRED
  if max_viol <= 1.0e-10 {
    let mut all_ok = true
    let added : Array[@cassowary.Constraint] = []
    for cn in band_cns {
      let hard_cn : @vfl.LayoutConstraint = {
        ..cn,
        priority: @vfl.PRIORITY_REQUIRED,
      }
      let lowered = @autolayout.lower_constraint(
        hard_cn, face_vars, viewport_width, viewport_height,
      )
      face_solver.add_constraint(lowered) catch {
        _ => {
          all_ok = false
          break
        }
      }
      added.push(lowered)
    }
    if all_ok {
      return true
    }
    // Roll back partial additions and fall through to auxiliary-variable locking
    for cn in added {
      face_solver.remove_constraint(cn) catch {
        _ => ()
      }
    }
  }

  // Positive-violation band: introduce explicit nonnegative violation variables e_j >= 0
  // and lock sum_j (w_j / scale_w) * e_j <= Z*_band / scale_w as a REQUIRED constraint.
  let scale_w = match w_min {
    Some(wm) => if wm > 0.0 { wm } else { 1.0 }
    None => 1.0
  }
  let obj_terms : Array[(@cassowary.Variable, Double)] = []
  let mut z_star_scaled = 0.0

  for j = 0; j < band_cns.length(); j = j + 1 {
    let cn = band_cns[j]
    let nw = band_ws[j] / scale_w
    z_star_scaled = z_star_scaled + nw * band_vs[j]
    let (terms, constant) = build_constraint_terms(
      cn, face_vars, viewport_width, viewport_height,
    )
    match cn.op {
      @vfl.RelOp::Eq => {
        let e_pos = @cassowary.Variable::new("__opt_b\{band_idx}_ep_\{j}")
        let e_neg = @cassowary.Variable::new("__opt_b\{band_idx}_en_\{j}")
        let c_pos_nn = @cassowary.Constraint::new(
          @cassowary.Expression::new([(e_pos, 1.0)]),
          @cassowary.Relation::GreaterEqual,
          strength=@cassowary.required(),
        )
        let c_neg_nn = @cassowary.Constraint::new(
          @cassowary.Expression::new([(e_neg, 1.0)]),
          @cassowary.Relation::GreaterEqual,
          strength=@cassowary.required(),
        )
        terms.push((e_pos, -1.0))
        terms.push((e_neg, 1.0))
        let c_eq = @cassowary.Constraint::new(
          @cassowary.Expression::new(terms, constant~),
          @cassowary.Relation::Equal,
          strength=@cassowary.required(),
        )
        face_solver.add_constraint(c_pos_nn) catch {
          _ => return false
        }
        face_solver.add_constraint(c_neg_nn) catch {
          _ => return false
        }
        face_solver.add_constraint(c_eq) catch {
          _ => return false
        }
        obj_terms.push((e_pos, nw))
        obj_terms.push((e_neg, nw))
      }
      @vfl.RelOp::Le => {
        let e_pos = @cassowary.Variable::new("__opt_b\{band_idx}_ep_\{j}")
        let c_pos_nn = @cassowary.Constraint::new(
          @cassowary.Expression::new([(e_pos, 1.0)]),
          @cassowary.Relation::GreaterEqual,
          strength=@cassowary.required(),
        )
        terms.push((e_pos, -1.0))
        let c_le = @cassowary.Constraint::new(
          @cassowary.Expression::new(terms, constant~),
          @cassowary.Relation::LessEqual,
          strength=@cassowary.required(),
        )
        face_solver.add_constraint(c_pos_nn) catch {
          _ => return false
        }
        face_solver.add_constraint(c_le) catch {
          _ => return false
        }
        obj_terms.push((e_pos, nw))
      }
      @vfl.RelOp::Ge => {
        let e_neg = @cassowary.Variable::new("__opt_b\{band_idx}_en_\{j}")
        let c_neg_nn = @cassowary.Constraint::new(
          @cassowary.Expression::new([(e_neg, 1.0)]),
          @cassowary.Relation::GreaterEqual,
          strength=@cassowary.required(),
        )
        terms.push((e_neg, 1.0))
        let c_ge = @cassowary.Constraint::new(
          @cassowary.Expression::new(terms, constant~),
          @cassowary.Relation::GreaterEqual,
          strength=@cassowary.required(),
        )
        face_solver.add_constraint(c_neg_nn) catch {
          _ => return false
        }
        face_solver.add_constraint(c_ge) catch {
          _ => return false
        }
        obj_terms.push((e_neg, nw))
      }
    }
  }

  let mag = if z_star_scaled > 1.0 { z_star_scaled } else { 1.0 }
  let eps_ladder : Array[Double] = [
    0.0,
    mag * 1.0e-13,
    mag * 1.0e-11,
    mag * 1.0e-9,
  ]
  for eps in eps_ladder {
    let lock_cn = @cassowary.Constraint::new(
      @cassowary.Expression::new(obj_terms, constant=-(z_star_scaled + eps)),
      @cassowary.Relation::LessEqual,
      strength=@cassowary.required(),
    )
    let mut ok = true
    face_solver.add_constraint(lock_cn) catch {
      _ => ok = false
    }
    if ok {
      return true
    }
  }
  false
}

///|
/// Builds the exact optimal-face solver `F* = { y in P | Z(y) <= Z* }` using 100% REQUIRED
/// constraints (zero soft constraints in the objective), grouped into numerically conditioned
/// weight bands so extreme priority ratios (e.g. `@999` vs `@1`) never lose precision.
fn build_optimal_face_solver(
  views : Array[String],
  constraints : Array[@vfl.LayoutConstraint],
  base_solver : @cassowary.Solver,
  base_vars : Map[String, @autolayout.ViewVars],
  viewport_width : Double,
  viewport_height : Double,
) -> (@cassowary.Solver, Map[String, @autolayout.ViewVars], Array[WeightBand])? raise @autolayout.LayoutError {
  let req_cns : Array[@vfl.LayoutConstraint] = []
  let soft_cns : Array[@vfl.LayoutConstraint] = []
  let soft_weights : Array[Double] = []
  let soft_viols : Array[Double] = []

  for cn in constraints {
    if cn.priority >= @vfl.PRIORITY_REQUIRED {
      req_cns.push(cn)
    } else {
      let w = @vfl.priority_to_strength(cn.priority)
      let viol = eval_constraint_violation(
        cn, base_solver, base_vars, viewport_width, viewport_height,
      )
      soft_cns.push(cn)
      soft_weights.push(w)
      soft_viols.push(viol)
    }
  }

  let face_solver = @cassowary.Solver::new()
  let face_vars = @autolayout.allocate_view_vars(views)

  for cn in req_cns {
    let lowered = @autolayout.lower_constraint(
      cn, face_vars, viewport_width, viewport_height,
    )
    face_solver.add_constraint(lowered) catch {
      _ => return None
    }
  }

  let raw_bands = partition_weight_bands(
    soft_cns, soft_weights, soft_viols, constraints,
  )
  let verify_bands : Array[WeightBand] = []

  for b_idx = 0; b_idx < raw_bands.length(); b_idx = b_idx + 1 {
    let (bcns, bws, bvs) = raw_bands[b_idx]
    if !lock_weight_band(
        face_solver, face_vars, b_idx, bcns, bws, bvs, viewport_width, viewport_height,
      ) {
      return None
    }
    let mut z_band = 0.0
    for i = 0; i < bcns.length(); i = i + 1 {
      z_band = z_band + bws[i] * bvs[i]
    }
    verify_bands.push({ constraints: bcns, weights: bws, z_star_raw: z_band, })
  }

  Some((face_solver, face_vars, verify_bands))
}

///|
/// Finds the exact finite extreme (`direction = -1.0` for min, `+1.0` for max) of a variable
/// already certified bounded in that direction by `has_recession_ray`, over the REQUIRED-only
/// optimal-face solver `face_solver`.
/// Because `face_solver` contains ZERO soft constraints, probing with `@cassowary.weak()`
/// cannot trade off against any layout soft constraint and stays strictly inside `F*`.
fn probe_optimal_face_bound(
  face_solver : @cassowary.Solver,
  face_vars : Map[String, @autolayout.ViewVars],
  verify_bands : Array[WeightBand],
  viewport_width : Double,
  viewport_height : Double,
  v : @cassowary.Variable,
  baseline : Double,
  direction : Double,
  initial_scale : Double,
) -> Double raise @autolayout.LayoutError {
  face_solver.add_edit_variable(v, @cassowary.weak()) catch {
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
    face_solver.suggest_value(v, target) catch {
      _ => break
    }
    let val = face_solver.value(v)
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

  // Independent per-band optimality verification before releasing edit variable
  let mut verified = best
  if !verify_bands.is_empty() && (best - baseline).abs() > AMBIGUITY_EPS {
    for band in verify_bands {
      let z_cand = eval_band_objective(
        band, face_solver, face_vars, viewport_width, viewport_height,
      )
      let tol = 1.0e-8 *
        (if band.z_star_raw > 1.0 { band.z_star_raw } else { 1.0 })
      if z_cand > band.z_star_raw + tol {
        verified = baseline
        break
      }
    }
  }

  face_solver.remove_edit_variable(v) catch {
    _ => ()
  }
  clean_zero(verified)
}

///|
/// Union-find root lookup with path halving.
fn uf_find(parent : Array[Int32], x : Int32) -> Int32 {
  let mut cur = x
  while parent[cur] != cur {
    parent[cur] = parent[parent[cur]]
    cur = parent[cur]
  }
  cur
}

///|
/// Returns the scalar variable node IDs (`view_idx * 4 + slot`) touched by a constraint.
/// Slots: `0 = Left`, `1 = Top`, `2 = Width`, `3 = Height`.
fn constraint_var_nodes(
  cn : @vfl.LayoutConstraint,
  view_idx : Map[String, Int32],
) -> Array[Int32] {
  let nodes : Array[Int32] = []
  for t in cn.terms {
    match t.ref_ {
      @vfl.VarRef::View(vname, attr) =>
        match view_idx.get(vname) {
          Some(vi) => {
            let base = vi * 4
            match attr {
              @vfl.Attr::Left => nodes.push(base + 0)
              @vfl.Attr::Top => nodes.push(base + 1)
              @vfl.Attr::Width => nodes.push(base + 2)
              @vfl.Attr::Height => nodes.push(base + 3)
              @vfl.Attr::Right | @vfl.Attr::CenterX => {
                nodes.push(base + 0)
                nodes.push(base + 2)
              }
              @vfl.Attr::Bottom | @vfl.Attr::CenterY => {
                nodes.push(base + 1)
                nodes.push(base + 3)
              }
            }
          }
          None => ()
        }
      @vfl.VarRef::Super(_) => ()
    }
  }
  nodes
}

///|
priv struct VarComponent {
  views : Array[String]
  slots : Array[(String, Int32)]
  constraints : Array[@vfl.LayoutConstraint]
}

///|
/// Partitions individual scalar view attributes `(view, Left/Top/Width/Height)` and constraints
/// into independent connected components. Decoupling at the scalar variable level prevents
/// unrelated axes or independent width/position constraints from numerically interfering.
fn partition_var_components(
  program : @autolayout.CompiledProgram,
) -> Array[VarComponent] {
  let nv = program.views.length()
  let total_nodes = nv * 4
  let view_idx : Map[String, Int32] = Map([])
  for i = 0; i < nv; i = i + 1 {
    view_idx.set(program.views[i], i)
  }
  let parent : Array[Int32] = Array::makei(total_nodes, fn(i) { i })

  for cn in program.constraints {
    let nodes = constraint_var_nodes(cn, view_idx)
    if nodes.length() >= 2 {
      let first = nodes[0]
      for k = 1; k < nodes.length(); k = k + 1 {
        let ra = uf_find(parent, first)
        let rb = uf_find(parent, nodes[k])
        if ra != rb {
          parent[rb] = ra
        }
      }
    }
  }

  let root_to_comp : Map[Int32, Int32] = Map([])
  let comp_views : Array[Array[String]] = []
  let comp_view_seen : Array[Map[String, Bool]] = []
  let comp_slots : Array[Array[(String, Int32)]] = []
  let comp_cns : Array[Array[@vfl.LayoutConstraint]] = []

  for vi = 0; vi < nv; vi = vi + 1 {
    let vname = program.views[vi]
    for slot = 0; slot < 4; slot = slot + 1 {
      let node = vi * 4 + slot
      let r = uf_find(parent, node)
      match root_to_comp.get(r) {
        Some(cid) => {
          if !comp_view_seen[cid].contains(vname) {
            comp_view_seen[cid].set(vname, true)
            comp_views[cid].push(vname)
          }
          comp_slots[cid].push((vname, slot))
        }
        None => {
          let cid = comp_views.length()
          root_to_comp.set(r, cid)
          let seen : Map[String, Bool] = Map([(vname, true)])
          comp_view_seen.push(seen)
          comp_views.push([vname])
          comp_slots.push([(vname, slot)])
          comp_cns.push([])
        }
      }
    }
  }

  for cn in program.constraints {
    let nodes = constraint_var_nodes(cn, view_idx)
    if !nodes.is_empty() {
      let r = uf_find(parent, nodes[0])
      match root_to_comp.get(r) {
        Some(cid) => comp_cns[cid].push(cn)
        None => ()
      }
    }
  }

  let out : Array[VarComponent] = []
  for i = 0; i < comp_views.length(); i = i + 1 {
    out.push({
      views: comp_views[i],
      slots: comp_slots[i],
      constraints: comp_cns[i],
    })
  }
  out
}

///|
/// Detects under-constrained (ambiguous) view attributes (`left`, `top`, `width`, `height`)
/// with exact unboundedness certification via the optimal-face recession cone `rec(F*)`
/// and exact REQUIRED optimal-face locking (`Z(y) <= Z*`) over `sgy1023-crt/cassowary`.
pub fn detect_ambiguities(
  program : @autolayout.CompiledProgram,
) -> Array[AmbiguousAttribute] raise @autolayout.LayoutError {
  let base_solver = @cassowary.Solver::new()
  let base_vars = @autolayout.allocate_view_vars(program.views)

  for cn in program.constraints {
    let lowered = @autolayout.lower_constraint(
      cn,
      base_vars,
      program.viewport_width,
      program.viewport_height,
    )
    base_solver.add_constraint(lowered) catch {
      _ => return []
    }
  }

  // Snapshot baseline solved values once before any component analysis
  let baselines : Map[String, Array[Double]] = Map([])
  for vname in program.views {
    match base_vars.get(vname) {
      Some(vv) =>
        baselines.set(vname, [
          clean_zero(base_solver.value(vv.left)),
          clean_zero(base_solver.value(vv.top)),
          clean_zero(base_solver.value(vv.width)),
          clean_zero(base_solver.value(vv.height)),
        ])
      None => ()
    }
  }

  let components = partition_var_components(program)
  let by_key : Map[String, AmbiguousAttribute] = Map([])

  for comp in components {
    let (ray_solver, ray_vars) = build_recession_solver(
      comp.views,
      comp.constraints,
    )
    let problem_scale = compute_problem_scale(
      program.viewport_width,
      program.viewport_height,
      comp.constraints,
    )
    let face_opt = build_optimal_face_solver(
      comp.views,
      comp.constraints,
      base_solver,
      base_vars,
      program.viewport_width,
      program.viewport_height,
    )

    for pair in comp.slots {
      let (vname, slot) = pair
      let attr = attr_of_slot(slot)
      match (ray_vars.get(vname), baselines.get(vname), face_opt) {
        (Some(rv), Some(bvals), Some((face_solver, face_vars, verify_bands))) =>
          match face_vars.get(vname) {
            Some(fv) => {
              let baseline = bvals[slot]
              let rvar = var_of_slot(rv, slot)
              let fvar = var_of_slot(fv, slot)
              let u_lo = has_recession_ray(ray_solver, rvar, -1.0)
              let u_hi = has_recession_ray(ray_solver, rvar, 1.0)
              let min_feasible : Double? = if u_lo {
                None
              } else {
                Some(
                  probe_optimal_face_bound(
                    face_solver,
                    face_vars,
                    verify_bands,
                    program.viewport_width,
                    program.viewport_height,
                    fvar,
                    baseline,
                    -1.0,
                    problem_scale,
                  ),
                )
              }
              let max_feasible : Double? = if u_hi {
                None
              } else {
                Some(
                  probe_optimal_face_bound(
                    face_solver,
                    face_vars,
                    verify_bands,
                    program.viewport_width,
                    program.viewport_height,
                    fvar,
                    baseline,
                    1.0,
                    problem_scale,
                  ),
                )
              }
              let is_ambiguous = match (min_feasible, max_feasible) {
                (Some(lo), Some(hi)) => hi - lo > AMBIGUITY_EPS
                _ => true
              }
              if is_ambiguous {
                by_key.set("\{vname}:\{slot}", {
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
            None => ()
          }
        _ => ()
      }
    }
  }

  // Emit in deterministic (program.views order, Left/Top/Width/Height order)
  let out : Array[AmbiguousAttribute] = []
  for vname in program.views {
    for slot = 0; slot < 4; slot = slot + 1 {
      match by_key.get("\{vname}:\{slot}") {
        Some(item) => out.push(item)
        None => ()
      }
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
