///|
pub using @vfl {
  PRIORITY_REQUIRED,
  PRIORITY_HIGH,
  PRIORITY_MEDIUM,
  PRIORITY_LOW,
  priority_to_strength,
  parse_vfl,
  compile_vfl,
  type Span,
  type VflError,
  type Orientation,
  type AlignOption,
  type RelOp,
  type ValueRef,
  type Predicate,
  type Connection,
  type ViewClause,
  type VflRule,
  type Attr,
  type VarRef,
  type LinearTerm,
  type LayoutConstraint,
  type CompiledVfl,
  type CompileOptions,
}

///|
pub using @autolayout {
  type Rect,
  type ViewConfig,
  type BreakpointRule,
  type LayoutError,
  type CompiledProgram,
  type LayoutResult,
  type AutoLayoutDocument,
  solve_program,
}

///|
pub using @diagnose {
  type RepairSuggestion,
  type ConflictReport,
  type AmbiguousAttribute,
  type DiagnosticReport,
  find_conflict_mus,
  detect_ambiguities,
  diagnose_program,
  diagnose_document,
}

///|
pub using @svg {render_layout_svg, render_conflict_svg}

///|
pub using @scene {type SceneError, type SceneOutput, parse_document, run_json}

///|
/// Creates a new `AutoLayoutDocument`.
pub fn new_document(
  options~ : CompileOptions = CompileOptions::default(),
) -> AutoLayoutDocument {
  AutoLayoutDocument::new(options~)
}
