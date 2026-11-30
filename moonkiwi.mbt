///|
pub using @core {
  EPS,
  STRENGTH_REQUIRED,
  STRENGTH_STRONG,
  STRENGTH_MEDIUM,
  STRENGTH_WEAK,
  near_zero,
  strength_create,
  strength_clip,
  type Variable,
  type Term,
  type Expression,
  type Relation,
  type Constraint,
  type SolverError,
}

///|
pub using @solver {type Solver, type Symbol, type SymbolKind}

///|
pub using @layout {type LayoutBox, type Rect, type LayoutSystem}

///|
pub using @scene {
  type SceneError,
  type TermSpec,
  type ConstraintSpec,
  type EditSpec,
  type StepSpec,
  type SceneSpec,
  type SceneSolution,
  parse_scene,
  solve_scene,
  solve_json,
}

///|
/// Creates a new Cassowary decision variable.
pub fn variable(name? : String = "") -> Variable {
  @core.Variable::new(name~)
}

///|
/// Creates a constant linear expression.
pub fn constant(value : Double) -> Expression {
  @core.Expression::from_constant(value)
}

///|
/// Creates a new Cassowary incremental solver.
pub fn new_solver() -> Solver {
  @solver.Solver::new()
}

///|
/// Creates a new 2D constraint layout system.
pub fn new_layout() -> LayoutSystem {
  @layout.LayoutSystem::new()
}
