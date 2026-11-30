///|
/// A 2D rectangular region whose geometry is governed by Cassowary variables.
#derive(Debug)
pub struct LayoutBox {
  name : String
  left : @core.Variable
  top : @core.Variable
  width : @core.Variable
  height : @core.Variable
}

///|
/// Solved numeric geometry for a `LayoutBox`.
#derive(Eq, Debug)
pub struct Rect {
  name : String
  left : Double
  top : Double
  width : Double
  height : Double
}

///|
pub fn Rect::right(self : Rect) -> Double {
  self.left + self.width
}

///|
pub fn Rect::bottom(self : Rect) -> Double {
  self.top + self.height
}

///|
pub fn LayoutBox::name(self : LayoutBox) -> String {
  self.name
}

///|
pub fn LayoutBox::left(self : LayoutBox) -> @core.Variable {
  self.left
}

///|
pub fn LayoutBox::top(self : LayoutBox) -> @core.Variable {
  self.top
}

///|
pub fn LayoutBox::width(self : LayoutBox) -> @core.Variable {
  self.width
}

///|
pub fn LayoutBox::height(self : LayoutBox) -> @core.Variable {
  self.height
}

///|
/// Derived linear expression for the right edge (`left + width`).
pub fn LayoutBox::right_expr(self : LayoutBox) -> @core.Expression {
  self.left.to_expr().add(self.width.to_expr())
}

///|
/// Derived linear expression for the bottom edge (`top + height`).
pub fn LayoutBox::bottom_expr(self : LayoutBox) -> @core.Expression {
  self.top.to_expr().add(self.height.to_expr())
}

///|
/// Derived linear expression for the horizontal center (`left + 0.5 * width`).
pub fn LayoutBox::center_x_expr(self : LayoutBox) -> @core.Expression {
  self.left.to_expr().add(self.width.to_expr().scale(0.5))
}

///|
/// Derived linear expression for the vertical center (`top + 0.5 * height`).
pub fn LayoutBox::center_y_expr(self : LayoutBox) -> @core.Expression {
  self.top.to_expr().add(self.height.to_expr().scale(0.5))
}

///|
/// High-level 2D constraint layout manager backed by a Cassowary `Solver`.
pub struct LayoutSystem {
  solver : @solver.Solver
  boxes : Array[LayoutBox]
}

///|
pub fn LayoutSystem::new() -> LayoutSystem {
  { solver: @solver.Solver::new(), boxes: [] }
}

///|
pub fn LayoutSystem::solver(self : LayoutSystem) -> @solver.Solver {
  self.solver
}

///|
/// Creates a new `LayoutBox` with non-negative `width >= 0` and `height >= 0` constraints.
pub fn LayoutSystem::add_box(
  self : LayoutSystem,
  name : String,
) -> LayoutBox raise @core.SolverError {
  let b : LayoutBox = {
    name,
    left: @core.Variable::new(name="\{name}.left"),
    top: @core.Variable::new(name="\{name}.top"),
    width: @core.Variable::new(name="\{name}.width"),
    height: @core.Variable::new(name="\{name}.height"),
  }
  self.solver.add_constraint(
    b.width.to_expr().ge(@core.Expression::from_constant(0.0)),
  )
  self.solver.add_constraint(
    b.height.to_expr().ge(@core.Expression::from_constant(0.0)),
  )
  self.boxes.push(b)
  b
}

///|
pub fn LayoutSystem::add_constraint(
  self : LayoutSystem,
  constraint : @core.Constraint,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(constraint)
}

///|
pub fn LayoutSystem::remove_constraint(
  self : LayoutSystem,
  constraint : @core.Constraint,
) -> Unit raise @core.SolverError {
  self.solver.remove_constraint(constraint)
}

///|
/// Pins a box's origin and dimensions (typically for a root viewport).
pub fn LayoutSystem::pin_bounds(
  self : LayoutSystem,
  b : LayoutBox,
  left : Double,
  top : Double,
  width : Double,
  height : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.left.to_expr().eq(@core.Expression::from_constant(left), strength~),
  )
  self.solver.add_constraint(
    b.top.to_expr().eq(@core.Expression::from_constant(top), strength~),
  )
  self.solver.add_constraint(
    b.width.to_expr().eq(@core.Expression::from_constant(width), strength~),
  )
  self.solver.add_constraint(
    b.height.to_expr().eq(@core.Expression::from_constant(height), strength~),
  )
}

///|
pub fn LayoutSystem::set_width(
  self : LayoutSystem,
  b : LayoutBox,
  width : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.width.to_expr().eq(@core.Expression::from_constant(width), strength~),
  )
}

///|
pub fn LayoutSystem::set_min_width(
  self : LayoutSystem,
  b : LayoutBox,
  min_width : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.width.to_expr().ge(@core.Expression::from_constant(min_width), strength~),
  )
}

///|
pub fn LayoutSystem::set_max_width(
  self : LayoutSystem,
  b : LayoutBox,
  max_width : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.width.to_expr().le(@core.Expression::from_constant(max_width), strength~),
  )
}

///|
pub fn LayoutSystem::set_height(
  self : LayoutSystem,
  b : LayoutBox,
  height : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.height.to_expr().eq(@core.Expression::from_constant(height), strength~),
  )
}

///|
pub fn LayoutSystem::set_min_height(
  self : LayoutSystem,
  b : LayoutBox,
  min_height : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.height
    .to_expr()
    .ge(@core.Expression::from_constant(min_height), strength~),
  )
}

///|
pub fn LayoutSystem::set_max_height(
  self : LayoutSystem,
  b : LayoutBox,
  max_height : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.height
    .to_expr()
    .le(@core.Expression::from_constant(max_height), strength~),
  )
}

///|
/// Constrains `child` to stay inside `parent` with optional uniform `padding`.
pub fn LayoutSystem::contain(
  self : LayoutSystem,
  parent : LayoutBox,
  child : LayoutBox,
  padding? : Double = 0.0,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    child.left
    .to_expr()
    .ge(parent.left.to_expr().add_constant(padding), strength~),
  )
  self.solver.add_constraint(
    child.top
    .to_expr()
    .ge(parent.top.to_expr().add_constant(padding), strength~),
  )
  self.solver.add_constraint(
    child
    .right_expr()
    .le(parent.right_expr().add_constant(-padding), strength~),
  )
  self.solver.add_constraint(
    child
    .bottom_expr()
    .le(parent.bottom_expr().add_constant(-padding), strength~),
  )
}

///|
pub fn LayoutSystem::align_left(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.left.to_expr().eq(b.left.to_expr(), strength~))
}

///|
pub fn LayoutSystem::align_top(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.top.to_expr().eq(b.top.to_expr(), strength~))
}

///|
pub fn LayoutSystem::align_right(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.right_expr().eq(b.right_expr(), strength~))
}

///|
pub fn LayoutSystem::align_bottom(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.bottom_expr().eq(b.bottom_expr(), strength~))
}

///|
pub fn LayoutSystem::align_center_x(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.center_x_expr().eq(b.center_x_expr(), strength~))
}

///|
pub fn LayoutSystem::align_center_y(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.center_y_expr().eq(b.center_y_expr(), strength~))
}

///|
pub fn LayoutSystem::equal_width(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(a.width.to_expr().eq(b.width.to_expr(), strength~))
}

///|
pub fn LayoutSystem::equal_height(
  self : LayoutSystem,
  a : LayoutBox,
  b : LayoutBox,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    a.height.to_expr().eq(b.height.to_expr(), strength~),
  )
}

///|
/// Enforces `width == ratio * height`.
pub fn LayoutSystem::aspect_ratio(
  self : LayoutSystem,
  b : LayoutBox,
  ratio : Double,
  strength? : Double = @core.STRENGTH_REQUIRED,
) -> Unit raise @core.SolverError {
  self.solver.add_constraint(
    b.width.to_expr().eq(b.height.to_expr().scale(ratio), strength~),
  )
}

///|
/// Arranges `children` left-to-right filling `parent` with uniform `gap` and `padding`.
pub fn LayoutSystem::hstack(
  self : LayoutSystem,
  parent : LayoutBox,
  children : Array[LayoutBox],
  gap? : Double = 0.0,
  padding? : Double = 0.0,
) -> Unit raise @core.SolverError {
  let n = children.length()
  if n == 0 {
    return
  }
  for i = 0; i < n; i = i + 1 {
    let child = children[i]
    self.solver.add_constraint(
      child.top.to_expr().eq(parent.top.to_expr().add_constant(padding)),
    )
    self.solver.add_constraint(
      child.bottom_expr().eq(parent.bottom_expr().add_constant(-padding)),
    )
    if i == 0 {
      self.solver.add_constraint(
        child.left.to_expr().eq(parent.left.to_expr().add_constant(padding)),
      )
    } else {
      let prev = children[i - 1]
      self.solver.add_constraint(
        child.left.to_expr().eq(prev.right_expr().add_constant(gap)),
      )
    }
    if i == n - 1 {
      self.solver.add_constraint(
        child.right_expr().eq(parent.right_expr().add_constant(-padding)),
      )
    }
  }
}

///|
/// Arranges `children` top-to-bottom filling `parent` with uniform `gap` and `padding`.
pub fn LayoutSystem::vstack(
  self : LayoutSystem,
  parent : LayoutBox,
  children : Array[LayoutBox],
  gap? : Double = 0.0,
  padding? : Double = 0.0,
) -> Unit raise @core.SolverError {
  let n = children.length()
  if n == 0 {
    return
  }
  for i = 0; i < n; i = i + 1 {
    let child = children[i]
    self.solver.add_constraint(
      child.left.to_expr().eq(parent.left.to_expr().add_constant(padding)),
    )
    self.solver.add_constraint(
      child.right_expr().eq(parent.right_expr().add_constant(-padding)),
    )
    if i == 0 {
      self.solver.add_constraint(
        child.top.to_expr().eq(parent.top.to_expr().add_constant(padding)),
      )
    } else {
      let prev = children[i - 1]
      self.solver.add_constraint(
        child.top.to_expr().eq(prev.bottom_expr().add_constant(gap)),
      )
    }
    if i == n - 1 {
      self.solver.add_constraint(
        child.bottom_expr().eq(parent.bottom_expr().add_constant(-padding)),
      )
    }
  }
}

///|
/// Updates all underlying solver variables and returns the solved `Rect` for `b`.
pub fn LayoutSystem::solve(self : LayoutSystem) -> Unit {
  self.solver.update_variables()
}

///|
pub fn LayoutSystem::rect(self : LayoutSystem, b : LayoutBox) -> Rect {
  {
    name: b.name,
    left: self.solver.value(b.left),
    top: self.solver.value(b.top),
    width: self.solver.value(b.width),
    height: self.solver.value(b.height),
  }
}

///|
pub fn LayoutSystem::all_rects(self : LayoutSystem) -> Array[Rect] {
  let out : Array[Rect] = Array(capacity=self.boxes.length())
  for b in self.boxes {
    out.push(self.rect(b))
  }
  out
}
