///|
/// High-level Apple AutoLayout document combining VFL rules, intrinsic view sizing,
/// hugging/compression priorities, explicit constraints, and responsive breakpoints.
pub struct AutoLayoutDocument {
  views : Map[String, ViewConfig]
  view_order : Array[String]
  vfl_rules : Array[String]
  extra_constraints : Array[@vfl.LayoutConstraint]
  metrics : Map[String, Double]
  options : @vfl.CompileOptions
  breakpoints : Array[BreakpointRule]
}

///|
pub fn AutoLayoutDocument::new(
  options~ : @vfl.CompileOptions = @vfl.CompileOptions::default(),
) -> AutoLayoutDocument {
  {
    views: Map([]),
    view_order: [],
    vfl_rules: [],
    extra_constraints: [],
    metrics: Map([]),
    options,
    breakpoints: [],
  }
}

///|
/// Registers or updates a named view with optional intrinsic dimensions and
/// AutoLayout hugging / compression-resistance priorities.
pub fn AutoLayoutDocument::add_view(
  self : AutoLayoutDocument,
  name : String,
  intrinsic_width~ : Double? = None,
  intrinsic_height~ : Double? = None,
  hugging_h~ : Double = @vfl.PRIORITY_LOW,
  hugging_v~ : Double = @vfl.PRIORITY_LOW,
  compression_h~ : Double = @vfl.PRIORITY_HIGH,
  compression_v~ : Double = @vfl.PRIORITY_HIGH,
) -> Unit {
  if !self.views.contains(name) {
    self.view_order.push(name)
  }
  self.views.set(
    name,
    ViewConfig::new(
      name,
      intrinsic_width~,
      intrinsic_height~,
      hugging_h~,
      hugging_v~,
      compression_h~,
      compression_v~,
    ),
  )
}

///|
pub fn AutoLayoutDocument::set_metric(
  self : AutoLayoutDocument,
  name : String,
  value : Double,
) -> Unit {
  self.metrics.set(name, value)
}

///|
pub fn AutoLayoutDocument::add_vfl(
  self : AutoLayoutDocument,
  rule : String,
) -> Unit {
  self.vfl_rules.push(rule)
}

///|
pub fn AutoLayoutDocument::add_vfl_rules(
  self : AutoLayoutDocument,
  rules : Array[String],
) -> Unit {
  for r in rules {
    self.vfl_rules.push(r)
  }
}

///|
pub fn AutoLayoutDocument::add_constraint(
  self : AutoLayoutDocument,
  constraint : @vfl.LayoutConstraint,
) -> Unit {
  self.extra_constraints.push(constraint)
}

///|
/// Adds an explicit linear relation `a == b + offset` (or `<=`/`>=`) with provenance id.
pub fn AutoLayoutDocument::add_relation(
  self : AutoLayoutDocument,
  id : String,
  a : @vfl.VarRef,
  op : @vfl.RelOp,
  b : @vfl.VarRef,
  offset~ : Double = 0.0,
  priority~ : Double = @vfl.PRIORITY_REQUIRED,
) -> Unit {
  self.extra_constraints.push({
    id,
    source: "\{id}: \{a.label()} \{rel_label(op)} \{b.label()} + \{offset} @\{priority}",
    span: None,
    terms: [{ ref_: a, coeff: 1.0, }, { ref_: b, coeff: -1.0, }],
    constant: -offset,
    op,
    priority,
  })
}

///|
/// Constrains `view.width == ratio * view.height`.
pub fn AutoLayoutDocument::add_aspect_ratio(
  self : AutoLayoutDocument,
  id : String,
  view_name : String,
  ratio : Double,
  priority~ : Double = @vfl.PRIORITY_REQUIRED,
) -> Unit {
  self.extra_constraints.push({
    id,
    source: "\{id}: \{view_name}.width == \{ratio} * \{view_name}.height @\{priority}",
    span: None,
    terms: [
      { ref_: @vfl.VarRef::View(view_name, @vfl.Attr::Width), coeff: 1.0, },
      { ref_: @vfl.VarRef::View(view_name, @vfl.Attr::Height), coeff: -ratio, },
    ],
    constant: 0.0,
    op: @vfl.RelOp::Eq,
    priority,
  })
}

///|
/// Registers a responsive breakpoint rule set evaluated by viewport width.
pub fn AutoLayoutDocument::add_breakpoint(
  self : AutoLayoutDocument,
  bp : BreakpointRule,
) -> Unit {
  self.breakpoints.push(bp)
}

///|
fn rel_label(op : @vfl.RelOp) -> String {
  match op {
    @vfl.RelOp::Eq => "=="
    @vfl.RelOp::Le => "<="
    @vfl.RelOp::Ge => ">="
  }
}

///|
/// Compiles the document (selecting the matching responsive breakpoint if any)
/// into a flat, provenance-annotated `CompiledProgram`.
pub fn AutoLayoutDocument::compile(
  self : AutoLayoutDocument,
  viewport_width : Double,
  viewport_height : Double,
) -> CompiledProgram raise LayoutError {
  if viewport_width < 0.0 || viewport_height < 0.0 {
    raise LayoutError::InvalidViewport(
      "Viewport dimensions must be non-negative (got \{viewport_width}x\{viewport_height}).",
    )
  }

  let mut active_bp : BreakpointRule? = None
  for bp in self.breakpoints {
    if bp.matches(viewport_width) {
      active_bp = Some(bp)
      break
    }
  }

  let merged_metrics : Map[String, Double] = Map([])
  for k, v in self.metrics {
    merged_metrics.set(k, v)
  }
  let rules : Array[String] = self.vfl_rules.copy()
  let mut opts = self.options
  let mut bp_name : String? = None

  match active_bp {
    Some(bp) => {
      bp_name = Some(bp.name)
      for k, v in bp.metrics {
        merged_metrics.set(k, v)
      }
      for r in bp.vfl {
        rules.push(r)
      }
      opts = bp.options
    }
    None => ()
  }

  let compiled = @vfl.compile_vfl(rules, metrics=merged_metrics, options=opts) catch {
    e => raise LayoutError::VflFailure(e)
  }

  let all_views : Array[String] = []
  let seen : Map[String, Bool] = Map([])
  for v in self.view_order {
    if !seen.contains(v) {
      seen.set(v, true)
      all_views.push(v)
    }
  }
  for v in compiled.views {
    if !seen.contains(v) {
      seen.set(v, true)
      all_views.push(v)
    }
  }
  for cn in self.extra_constraints {
    for t in cn.terms {
      match t.ref_ {
        @vfl.VarRef::View(name, _) =>
          if !seen.contains(name) {
            seen.set(name, true)
            all_views.push(name)
          }
        @vfl.VarRef::Super(_) => ()
      }
    }
  }

  let all_cns : Array[@vfl.LayoutConstraint] = []

  // View non-negativity + Apple AutoLayout intrinsic hugging & compression resistance
  for vname in all_views {
    all_cns.push({
      id: "nonneg.\{vname}.width",
      source: "implicit: \{vname}.width >= 0",
      span: None,
      terms: [{ ref_: @vfl.VarRef::View(vname, @vfl.Attr::Width), coeff: 1.0, }],
      constant: 0.0,
      op: @vfl.RelOp::Ge,
      priority: @vfl.PRIORITY_REQUIRED,
    })
    all_cns.push({
      id: "nonneg.\{vname}.height",
      source: "implicit: \{vname}.height >= 0",
      span: None,
      terms: [
        { ref_: @vfl.VarRef::View(vname, @vfl.Attr::Height), coeff: 1.0, },
      ],
      constant: 0.0,
      op: @vfl.RelOp::Ge,
      priority: @vfl.PRIORITY_REQUIRED,
    })

    match self.views.get(vname) {
      Some(cfg) => {
        match cfg.intrinsic_width {
          Some(iw) => {
            all_cns.push({
              id: "hug.\{vname}.width",
              source: "intrinsic hugging: \{vname}.width <= \{iw} @\{cfg.hugging_h}",
              span: None,
              terms: [
                {
                  ref_: @vfl.VarRef::View(vname, @vfl.Attr::Width),
                  coeff: 1.0,
                },
              ],
              constant: -iw,
              op: @vfl.RelOp::Le,
              priority: cfg.hugging_h,
            })
            all_cns.push({
              id: "compress.\{vname}.width",
              source: "compression resistance: \{vname}.width >= \{iw} @\{cfg.compression_h}",
              span: None,
              terms: [
                {
                  ref_: @vfl.VarRef::View(vname, @vfl.Attr::Width),
                  coeff: 1.0,
                },
              ],
              constant: -iw,
              op: @vfl.RelOp::Ge,
              priority: cfg.compression_h,
            })
          }
          None => ()
        }
        match cfg.intrinsic_height {
          Some(ih) => {
            all_cns.push({
              id: "hug.\{vname}.height",
              source: "intrinsic hugging: \{vname}.height <= \{ih} @\{cfg.hugging_v}",
              span: None,
              terms: [
                {
                  ref_: @vfl.VarRef::View(vname, @vfl.Attr::Height),
                  coeff: 1.0,
                },
              ],
              constant: -ih,
              op: @vfl.RelOp::Le,
              priority: cfg.hugging_v,
            })
            all_cns.push({
              id: "compress.\{vname}.height",
              source: "compression resistance: \{vname}.height >= \{ih} @\{cfg.compression_v}",
              span: None,
              terms: [
                {
                  ref_: @vfl.VarRef::View(vname, @vfl.Attr::Height),
                  coeff: 1.0,
                },
              ],
              constant: -ih,
              op: @vfl.RelOp::Ge,
              priority: cfg.compression_v,
            })
          }
          None => ()
        }
      }
      None => ()
    }
  }

  for cn in compiled.constraints {
    all_cns.push(cn)
  }
  for cn in self.extra_constraints {
    all_cns.push(cn)
  }

  {
    viewport_width,
    viewport_height,
    active_breakpoint: bp_name,
    views: all_views,
    constraints: all_cns,
  }
}

///|
/// Internal view variable bundle backed directly by `sgy1023-crt/cassowary`.
pub struct ViewVars {
  left : @cassowary.Variable
  top : @cassowary.Variable
  width : @cassowary.Variable
  height : @cassowary.Variable
}

///|
/// Lowers a `@vfl.LayoutConstraint` into a `@cassowary.Constraint` over `view_vars` and viewport dimensions.
pub fn lower_constraint(
  cn : @vfl.LayoutConstraint,
  view_vars : Map[String, ViewVars],
  viewport_width : Double,
  viewport_height : Double,
) -> @cassowary.Constraint raise LayoutError {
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
            raise LayoutError::SolverFailure(
              "Missing view variables for '\{vname}'",
            )
        }
    }
  }

  let expr = @cassowary.Expression::new(terms, constant~)
  let rel = match cn.op {
    @vfl.RelOp::Eq => @cassowary.Relation::Equal
    @vfl.RelOp::Le => @cassowary.Relation::LessEqual
    @vfl.RelOp::Ge => @cassowary.Relation::GreaterEqual
  }
  let strength = @vfl.priority_to_strength(cn.priority)
  @cassowary.Constraint::new(expr, rel, strength~)
}

///|
/// Allocates `@cassowary.Variable` quadruples for every view in `views`.
pub fn allocate_view_vars(views : Array[String]) -> Map[String, ViewVars] {
  let out : Map[String, ViewVars] = Map([])
  for name in views {
    out.set(name, {
      left: @cassowary.Variable::new("\{name}.left"),
      top: @cassowary.Variable::new("\{name}.top"),
      width: @cassowary.Variable::new("\{name}.width"),
      height: @cassowary.Variable::new("\{name}.height"),
    })
  }
  out
}

///|
fn format_cassowary_error(e : @cassowary.SolverError) -> String {
  match e {
    @cassowary.SolverError::UnsatisfiableConstraint => "UnsatisfiableConstraint"
    @cassowary.SolverError::DuplicateConstraint => "DuplicateConstraint"
    @cassowary.SolverError::UnknownConstraint => "UnknownConstraint"
    @cassowary.SolverError::DuplicateEditVariable => "DuplicateEditVariable"
    @cassowary.SolverError::UnknownEditVariable => "UnknownEditVariable"
    @cassowary.SolverError::InvalidStrength => "InvalidStrength"
    @cassowary.SolverError::InvalidNumber => "InvalidNumber"
    @cassowary.SolverError::NumericalFailure(m) => "NumericalFailure(\{m})"
    @cassowary.SolverError::PivotLimit => "PivotLimit"
  }
}

///|
/// Solves a `CompiledProgram` using `sgy1023-crt/cassowary` and returns solved view `Rect`s.
pub fn solve_program(
  program : CompiledProgram,
) -> LayoutResult raise LayoutError {
  let solver = @cassowary.Solver::new()
  let view_vars = allocate_view_vars(program.views)

  for cn in program.constraints {
    let lowered = lower_constraint(
      cn,
      view_vars,
      program.viewport_width,
      program.viewport_height,
    )
    solver.add_constraint(lowered) catch {
      e =>
        raise LayoutError::SolverFailure(
          "\{format_cassowary_error(e)} while adding '\{cn.source}'",
        )
    }
  }

  let max_viol = solver.maximum_required_violation() catch {
    e => raise LayoutError::SolverFailure(format_cassowary_error(e))
  }

  let rects : Map[String, Rect] = Map([])
  for name in program.views {
    match view_vars.get(name) {
      Some(vv) =>
        rects.set(name, {
          name,
          left: solver.value(vv.left),
          top: solver.value(vv.top),
          width: solver.value(vv.width),
          height: solver.value(vv.height),
        })
      None => ()
    }
  }

  {
    viewport_width: program.viewport_width,
    viewport_height: program.viewport_height,
    active_breakpoint: program.active_breakpoint,
    view_order: program.views,
    rects,
    constraint_count: program.constraints.length(),
    max_required_violation: max_viol,
    compiled_constraints: program.constraints,
  }
}

///|
/// Compiles and solves the AutoLayout document for the given viewport size.
pub fn AutoLayoutDocument::solve(
  self : AutoLayoutDocument,
  viewport_width : Double,
  viewport_height : Double,
) -> LayoutResult raise LayoutError {
  let prog = self.compile(viewport_width, viewport_height)
  solve_program(prog)
}
