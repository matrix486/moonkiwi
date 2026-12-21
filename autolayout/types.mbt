///|
/// Solved 2D rectangle for a named view.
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
pub fn Rect::center_x(self : Rect) -> Double {
  self.left + self.width * 0.5
}

///|
pub fn Rect::center_y(self : Rect) -> Double {
  self.top + self.height * 0.5
}

///|
/// View configuration modeling Apple AutoLayout intrinsic content sizing,
/// content hugging priorities, and compression resistance priorities.
#derive(Eq, Debug)
pub struct ViewConfig {
  name : String
  intrinsic_width : Double?
  intrinsic_height : Double?
  hugging_h : Double
  hugging_v : Double
  compression_h : Double
  compression_v : Double
}

///|
pub fn ViewConfig::new(
  name : String,
  intrinsic_width~ : Double? = None,
  intrinsic_height~ : Double? = None,
  hugging_h~ : Double = @vfl.PRIORITY_LOW,
  hugging_v~ : Double = @vfl.PRIORITY_LOW,
  compression_h~ : Double = @vfl.PRIORITY_HIGH,
  compression_v~ : Double = @vfl.PRIORITY_HIGH,
) -> ViewConfig {
  {
    name,
    intrinsic_width,
    intrinsic_height,
    hugging_h,
    hugging_v,
    compression_h,
    compression_v,
  }
}

///|
/// Responsive breakpoint rule set activated when viewport width falls in `[min_width, max_width]`.
#derive(Debug)
pub struct BreakpointRule {
  name : String
  min_width : Double?
  max_width : Double?
  vfl : Array[String]
  metrics : Map[String, Double]
  options : @vfl.CompileOptions
}

///|
pub fn BreakpointRule::new(
  name : String,
  vfl : Array[String],
  min_width~ : Double? = None,
  max_width~ : Double? = None,
  metrics~ : Map[String, Double] = Map([]),
  options~ : @vfl.CompileOptions = @vfl.CompileOptions::default(),
) -> BreakpointRule {
  { name, min_width, max_width, vfl, metrics, options, }
}

///|
pub fn BreakpointRule::matches(self : BreakpointRule, width : Double) -> Bool {
  let ok_min = match self.min_width {
    Some(lo) => width >= lo
    None => true
  }
  let ok_max = match self.max_width {
    Some(hi) => width <= hi
    None => true
  }
  ok_min && ok_max
}

///|
/// Errors raised while compiling or solving an AutoLayout document.
#derive(Eq, Debug)
pub(all) suberror LayoutError {
  VflFailure(@vfl.VflError)
  SolverFailure(String)
  InvalidViewport(String)
}

///|
pub fn LayoutError::message(self : LayoutError) -> String {
  match self {
    VflFailure(e) => e.message()
    SolverFailure(m) => "SolverFailure: \{m}"
    InvalidViewport(m) => "InvalidViewport: \{m}"
  }
}

///|
/// Compiled layout program ready for solving or conflict/ambiguity diagnosis.
#derive(Debug)
pub(all) struct CompiledProgram {
  viewport_width : Double
  viewport_height : Double
  active_breakpoint : String?
  views : Array[String]
  constraints : Array[@vfl.LayoutConstraint]
}

///|
/// Solved geometry and verification statistics for an AutoLayout viewport solve.
#derive(Debug)
pub struct LayoutResult {
  viewport_width : Double
  viewport_height : Double
  active_breakpoint : String?
  view_order : Array[String]
  rects : Map[String, Rect]
  constraint_count : Int32
  max_required_violation : Double
  compiled_constraints : Array[@vfl.LayoutConstraint]
}

///|
pub fn LayoutResult::rect(self : LayoutResult, name : String) -> Rect? {
  self.rects.get(name)
}
