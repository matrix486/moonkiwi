///|
/// Byte/character offset span in a VFL input string for precise diagnostics.
#derive(Eq, Debug)
pub struct Span {
  start : Int32
  end : Int32
}

///|
/// Errors raised while lexing, parsing, or compiling a VFL expression.
#derive(Eq, Debug)
pub(all) suberror VflError {
  EmptyFormat(String)
  UnexpectedChar(Span, String)
  UnexpectedToken(Span, String)
  InvalidNumber(Span, String)
  UnknownMetric(Span, String)
  InvalidPriority(Span, Double)
}

///|
/// Formats a `VflError` into a human-readable diagnostic string.
pub fn VflError::message(self : VflError) -> String {
  match self {
    EmptyFormat(m) => "EmptyFormat: \{m}"
    UnexpectedChar(sp, m) => "UnexpectedChar[\{sp.start}..\{sp.end}]: \{m}"
    UnexpectedToken(sp, m) => "UnexpectedToken[\{sp.start}..\{sp.end}]: \{m}"
    InvalidNumber(sp, m) => "InvalidNumber[\{sp.start}..\{sp.end}]: \{m}"
    UnknownMetric(sp, m) => "UnknownMetric[\{sp.start}..\{sp.end}]: \{m}"
    InvalidPriority(sp, p) =>
      "InvalidPriority[\{sp.start}..\{sp.end}]: priority \{p} must be in (0, 1000]"
  }
}

///|
/// Layout axis orientation of a VFL rule.
#derive(Eq, Debug)
pub(all) enum Orientation {
  Horizontal
  Vertical
  Both
}

///|
/// Cross-axis alignment options applied across views in a VFL rule (Apple NSLayoutFormatOptions).
#derive(Eq, Debug)
pub(all) enum AlignOption {
  AlignAllTop
  AlignAllBottom
  AlignAllLeft
  AlignAllRight
  AlignAllCenterX
  AlignAllCenterY
}

///|
/// Relational predicate operator.
#derive(Eq, Debug)
pub(all) enum RelOp {
  Eq
  Le
  Ge
}

///|
/// Target value in a VFL size or spacing predicate.
#derive(Eq, Debug)
pub(all) enum ValueRef {
  Number(Double)
  Metric(String)
  ViewRef(String, Double)
}

///|
/// A single predicate inside `(...)` such as `>=180@750` or `==other*0.5`.
#derive(Eq, Debug)
pub struct Predicate {
  op : RelOp
  target : ValueRef
  priority : Double
  span : Span
}

///|
/// Spacing connection between adjacent items or superview edge.
#derive(Eq, Debug)
pub(all) enum Connection {
  Flush
  Standard
  Predicates(Array[Predicate])
}

///|
/// A view segment `[name]` or `[name(pred1,pred2)]`.
#derive(Eq, Debug)
pub struct ViewClause {
  name : String
  predicates : Array[Predicate]
  span : Span
}

///|
/// Parsed Visual Format Language rule AST.
#derive(Eq, Debug)
pub struct VflRule {
  orientation : Orientation
  leading_superview : Bool
  leading_conn : Connection?
  items : Array[(ViewClause, Connection?)]
  trailing_superview : Bool
  raw : String
}

///|
/// AutoLayout view attribute.
#derive(Eq, Debug)
pub(all) enum Attr {
  Left
  Top
  Right
  Bottom
  Width
  Height
  CenterX
  CenterY
}

///|
pub fn Attr::label(self : Attr) -> String {
  match self {
    Left => "left"
    Top => "top"
    Right => "right"
    Bottom => "bottom"
    Width => "width"
    Height => "height"
    CenterX => "centerX"
    CenterY => "centerY"
  }
}

///|
/// Reference to either a superview attribute or a named child view attribute.
#derive(Eq, Debug)
pub(all) enum VarRef {
  Super(Attr)
  View(String, Attr)
}

///|
pub fn VarRef::label(self : VarRef) -> String {
  match self {
    Super(a) => "super.\{a.label()}"
    View(name, a) => "\{name}.\{a.label()}"
  }
}

///|
/// Single linear term in compiled layout constraint IR.
#derive(Eq, Debug)
pub(all) struct LinearTerm {
  ref_ : VarRef
  coeff : Double
}

///|
/// Compiled symbolic layout constraint with provenance metadata for conflict diagnostics.
#derive(Eq, Debug)
pub(all) struct LayoutConstraint {
  id : String
  source : String
  span : Span?
  terms : Array[LinearTerm]
  constant : Double
  op : RelOp
  priority : Double
}

///|
/// Output of compiling one or more VFL rules.
#derive(Debug)
pub struct CompiledVfl {
  views : Array[String]
  constraints : Array[LayoutConstraint]
}

///|
/// Standard spacing configuration matching Apple AutoLayout defaults (8pt sibling, 20pt superview).
#derive(Eq, Debug)
pub struct CompileOptions {
  sibling_spacing : Double
  superview_spacing : Double
  align : Array[AlignOption]
}

///|
pub fn CompileOptions::default() -> CompileOptions {
  { sibling_spacing: 8.0, superview_spacing: 20.0, align: [], }
}

///|
pub fn CompileOptions::new(
  sibling_spacing~ : Double = 8.0,
  superview_spacing~ : Double = 20.0,
  align~ : Array[AlignOption] = [],
) -> CompileOptions {
  { sibling_spacing, superview_spacing, align, }
}

///|
/// Standard Apple AutoLayout priority constants (`1..=1000`).
pub const PRIORITY_REQUIRED : Double = 1000.0

///|
pub const PRIORITY_HIGH : Double = 750.0

///|
pub const PRIORITY_MEDIUM : Double = 500.0

///|
pub const PRIORITY_LOW : Double = 250.0

///|
/// Maps Apple AutoLayout priority `(0, 1000]` monotonically onto `sgy1023-crt/cassowary` strengths.
/// - `1000.0` -> `required()`
/// - `750.0`  -> `strong()`
/// - `500.0`  -> `medium()`
/// - `250.0`  -> `weak()`
/// Intermediate values preserve strict monotonic hierarchy without exceeding `required()`.
pub fn priority_to_strength(priority : Double) -> Double {
  if priority >= 1000.0 {
    @cassowary.required()
  } else if priority <= 0.0 {
    1.0e-6
  } else if priority == 750.0 {
    @cassowary.strong()
  } else if priority == 500.0 {
    @cassowary.medium()
  } else if priority == 250.0 {
    @cassowary.weak()
  } else if priority > 750.0 {
    // Map (750, 1000) smoothly into (strong, strong * 100) staying well below required
    let ratio = (priority - 750.0) / 250.0
    @cassowary.strong() * (1.0 + ratio * 99.0)
  } else if priority > 500.0 {
    let ratio = (priority - 500.0) / 250.0
    @cassowary.medium() + ratio * (@cassowary.strong() - @cassowary.medium())
  } else if priority > 250.0 {
    let ratio = (priority - 250.0) / 250.0
    @cassowary.weak() + ratio * (@cassowary.medium() - @cassowary.weak())
  } else {
    // Keep all positive (0, 250) priorities strictly monotonic and safely above Cassowary's 1e-8 near_zero cutoff
    let floor = 1.0e-6
    let ratio = priority / 250.0
    floor + ratio * (@cassowary.weak() - floor)
  }
}
