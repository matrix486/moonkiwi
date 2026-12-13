// Ported and adapted to MoonBit from Kiwi (nucleic/kiwi) v1.4.9
// (https://github.com/nucleic/kiwi).
//
// Upstream Copyright (c) 2013-2025, Nucleic Development Team.
// Distributed under the terms of the Modified BSD License (BSD-3-Clause).
// The full upstream copyright notice, conditions, and disclaimer are retained
// in LICENSES/LICENSE-KIWI-BSD-3-Clause.txt, NOTICE, and THIRD_PARTY_NOTICES.md.
//
// MoonBit port and additional modifications Copyright (c) 2026 matrix486,
// licensed under the Apache License, Version 2.0 (see LICENSE).

///|
struct Tag {
  mut marker : Symbol
  mut other : Symbol
}

///|
fn Tag::empty() -> Tag {
  { marker: Symbol::invalid(), other: Symbol::invalid(), }
}

///|
struct EditInfo {
  tag : Tag
  constraint : @core.Constraint
  mut constant : Double
}

///|
/// Incremental Cassowary dual-simplex linear constraint solver.
pub struct Solver {
  cns : Map[@core.Constraint, Tag]
  rows : Map[Symbol, Row]
  vars : Map[@core.Variable, Symbol]
  edits : Map[@core.Variable, EditInfo]
  infeasible_rows : Array[Symbol]
  mut objective : Row
  mut artificial : Row?
  mut next_sym_id : Int32
  values : Map[@core.Variable, Double]
}

///|
/// Creates a new empty Cassowary solver.
pub fn Solver::new() -> Solver {
  {
    cns: Map([]),
    rows: Map([]),
    vars: Map([]),
    edits: Map([]),
    infeasible_rows: [],
    objective: Row::new(0.0),
    artificial: None,
    next_sym_id: 1,
    values: Map([]),
  }
}

///|
/// Resets the solver to an empty initial state.
pub fn Solver::reset(self : Solver) -> Unit {
  self.cns.clear()
  self.rows.clear()
  self.vars.clear()
  self.edits.clear()
  self.infeasible_rows.clear()
  self.objective = Row::new(0.0)
  self.artificial = None
  self.next_sym_id = 1
  self.values.clear()
}

///|
pub fn Solver::constraint_count(self : Solver) -> Int32 {
  self.cns.length()
}

///|
pub fn Solver::edit_variable_count(self : Solver) -> Int32 {
  self.edits.length()
}

///|
pub fn Solver::variable_count(self : Solver) -> Int32 {
  self.vars.length()
}

///|
pub fn Solver::row_count(self : Solver) -> Int32 {
  self.rows.length()
}

///|
/// Returns `true` if `variable` is currently tracked in the solver.
pub fn Solver::has_variable(self : Solver, variable : @core.Variable) -> Bool {
  self.vars.contains(variable)
}

///|
/// Returns a concise diagnostic summary of the current simplex tableau state.
pub fn Solver::dump_summary(self : Solver) -> String {
  "Solver(variables=\{self.vars.length()}, constraints=\{self.cns.length()}, edits=\{self.edits.length()}, rows=\{self.rows.length()}, objective_constant=\{self.objective.constant})"
}

///|
fn Solver::alloc_symbol(self : Solver, kind : SymbolKind) -> Symbol {
  let id = self.next_sym_id
  self.next_sym_id = id + 1
  Symbol::new(id, kind)
}

///|
fn Solver::get_var_symbol(self : Solver, variable : @core.Variable) -> Symbol {
  match self.vars.get(variable) {
    Some(sym) => sym
    None => {
      let sym = self.alloc_symbol(SymbolKind::External)
      self.vars.set(variable, sym)
      sym
    }
  }
}

///|
fn all_dummies(row : Row) -> Bool {
  for sym, _ in row.cells {
    if sym.kind != SymbolKind::Dummy {
      return false
    }
  }
  true
}

///|
fn any_pivotable_symbol(row : Row) -> Symbol {
  for sym, _ in row.cells {
    if sym.kind == SymbolKind::Slack || sym.kind == SymbolKind::Error {
      return sym
    }
  }
  Symbol::invalid()
}

///|
fn choose_subject(row : Row, tag : Tag) -> Symbol {
  for sym, _ in row.cells {
    if sym.kind == SymbolKind::External {
      return sym
    }
  }
  if tag.marker.kind == SymbolKind::Slack ||
    tag.marker.kind == SymbolKind::Error {
    if row.coefficient_for(tag.marker) < 0.0 {
      return tag.marker
    }
  }
  if tag.other.kind == SymbolKind::Slack || tag.other.kind == SymbolKind::Error {
    if row.coefficient_for(tag.other) < 0.0 {
      return tag.other
    }
  }
  Symbol::invalid()
}

///|
fn Solver::create_row(
  self : Solver,
  constraint : @core.Constraint,
) -> (Row, Tag) {
  let expr = constraint.expression()
  let row = Row::new(expr.constant())
  for term in expr.terms() {
    if !@core.near_zero(term.coefficient()) {
      let sym = self.get_var_symbol(term.variable())
      match self.rows.get(sym) {
        Some(existing) => row.insert_row(existing, term.coefficient())
        None => row.insert_symbol(sym, term.coefficient())
      }
    }
  }

  let tag = Tag::empty()
  let strength = constraint.strength()
  match constraint.relation() {
    @core.Relation::Le | @core.Relation::Ge => {
      let coeff = if constraint.relation() == @core.Relation::Le {
        1.0
      } else {
        -1.0
      }
      let slack = self.alloc_symbol(SymbolKind::Slack)
      tag.marker = slack
      row.insert_symbol(slack, coeff)
      if strength < @core.STRENGTH_REQUIRED {
        let error = self.alloc_symbol(SymbolKind::Error)
        tag.other = error
        row.insert_symbol(error, -coeff)
        self.objective.insert_symbol(error, strength)
      }
    }
    @core.Relation::Eq =>
      if strength < @core.STRENGTH_REQUIRED {
        let errplus = self.alloc_symbol(SymbolKind::Error)
        let errminus = self.alloc_symbol(SymbolKind::Error)
        tag.marker = errplus
        tag.other = errminus
        row.insert_symbol(errplus, -1.0)
        row.insert_symbol(errminus, 1.0)
        self.objective.insert_symbol(errplus, strength)
        self.objective.insert_symbol(errminus, strength)
      } else {
        let dummy = self.alloc_symbol(SymbolKind::Dummy)
        tag.marker = dummy
        row.insert_symbol(dummy, 1.0)
      }
  }

  if row.constant < 0.0 {
    row.reverse_sign()
  }
  (row, tag)
}

///|
fn Solver::substitute(self : Solver, symbol : Symbol, row : Row) -> Unit {
  for sym, r in self.rows {
    r.substitute(symbol, row)
    if sym.kind != SymbolKind::External && r.constant < 0.0 {
      self.infeasible_rows.push(sym)
    }
  }
  self.objective.substitute(symbol, row)
  match self.artificial {
    Some(art) => art.substitute(symbol, row)
    None => ()
  }
}

///|
fn get_entering_symbol(objective : Row) -> Symbol {
  for sym, coeff in objective.cells {
    if sym.kind != SymbolKind::Dummy && coeff < 0.0 {
      return sym
    }
  }
  Symbol::invalid()
}

///|
fn Solver::get_leaving_row(self : Solver, entering : Symbol) -> Symbol {
  let mut ratio = 1.0 / 0.0
  let mut found = Symbol::invalid()
  for sym, row in self.rows {
    if sym.kind != SymbolKind::External {
      let temp = row.coefficient_for(entering)
      if temp < 0.0 {
        let temp_ratio = -row.constant / temp
        if temp_ratio < ratio {
          ratio = temp_ratio
          found = sym
        }
      }
    }
  }
  found
}

///|
fn Solver::optimize(
  self : Solver,
  objective : Row,
) -> Unit raise @core.SolverError {
  while true {
    let entering = get_entering_symbol(objective)
    if entering.kind == SymbolKind::Invalid {
      return
    }
    let leaving = self.get_leaving_row(entering)
    if leaving.kind == SymbolKind::Invalid {
      raise @core.SolverError::InternalSolverError(
        "The objective is unbounded.",
      )
    }
    match self.rows.get(leaving) {
      Some(row) => {
        self.rows.remove(leaving)
        row.solve_for_symbols(leaving, entering)
        self.substitute(entering, row)
        self.rows.set(entering, row)
      }
      None =>
        raise @core.SolverError::InternalSolverError(
          "Leaving row missing from tableau.",
        )
    }
  }
}

///|
fn Solver::add_with_artificial_variable(
  self : Solver,
  row : Row,
) -> Bool raise @core.SolverError {
  let art = self.alloc_symbol(SymbolKind::Slack)
  self.rows.set(art, row.clone())
  let art_obj = row.clone()
  self.artificial = Some(art_obj)

  self.optimize(art_obj)
  let success = @core.near_zero(art_obj.constant)
  self.artificial = None

  match self.rows.get(art) {
    Some(rowptr) => {
      self.rows.remove(art)
      if rowptr.cells.is_empty() {
        return success
      }
      let entering = any_pivotable_symbol(rowptr)
      if entering.kind == SymbolKind::Invalid {
        return false
      }
      rowptr.solve_for_symbols(art, entering)
      self.substitute(entering, rowptr)
      self.rows.set(entering, rowptr)
    }
    None => ()
  }

  for _, r in self.rows {
    r.remove(art)
  }
  self.objective.remove(art)
  success
}

///|
fn Solver::remove_marker_effects(
  self : Solver,
  marker : Symbol,
  strength : Double,
) -> Unit {
  match self.rows.get(marker) {
    Some(row) => self.objective.insert_row(row, -strength)
    None => self.objective.insert_symbol(marker, -strength)
  }
}

///|
fn Solver::remove_constraint_effects(
  self : Solver,
  constraint : @core.Constraint,
  tag : Tag,
) -> Unit {
  if tag.marker.kind == SymbolKind::Error {
    self.remove_marker_effects(tag.marker, constraint.strength())
  }
  if tag.other.kind == SymbolKind::Error {
    self.remove_marker_effects(tag.other, constraint.strength())
  }
}

///|
fn Solver::get_marker_leaving_row(self : Solver, marker : Symbol) -> Symbol {
  let mut r1 = 1.0 / 0.0
  let mut r2 = 1.0 / 0.0
  let mut first = Symbol::invalid()
  let mut second = Symbol::invalid()
  let mut third = Symbol::invalid()

  for sym, row in self.rows {
    let c = row.coefficient_for(marker)
    if c == 0.0 {
      continue
    }
    if sym.kind == SymbolKind::External {
      third = sym
    } else if c < 0.0 {
      let r = -row.constant / c
      if r < r1 {
        r1 = r
        first = sym
      }
    } else {
      let r = row.constant / c
      if r < r2 {
        r2 = r
        second = sym
      }
    }
  }

  if first.kind != SymbolKind::Invalid {
    first
  } else if second.kind != SymbolKind::Invalid {
    second
  } else {
    third
  }
}

///|
fn Solver::get_dual_entering_symbol(self : Solver, row : Row) -> Symbol {
  let mut ratio = 1.0 / 0.0
  let mut entering = Symbol::invalid()
  for sym, coeff in row.cells {
    if coeff > 0.0 && sym.kind != SymbolKind::Dummy {
      let obj_coeff = self.objective.coefficient_for(sym)
      let r = obj_coeff / coeff
      if r < ratio {
        ratio = r
        entering = sym
      }
    }
  }
  entering
}

///|
fn Solver::dual_optimize(self : Solver) -> Unit raise @core.SolverError {
  while !self.infeasible_rows.is_empty() {
    match self.infeasible_rows.pop() {
      Some(leaving) =>
        match self.rows.get(leaving) {
          Some(row) =>
            if !@core.near_zero(row.constant) && row.constant < 0.0 {
              let entering = self.get_dual_entering_symbol(row)
              if entering.kind == SymbolKind::Invalid {
                raise @core.SolverError::InternalSolverError(
                  "Dual optimize failed: no entering symbol.",
                )
              }
              self.rows.remove(leaving)
              row.solve_for_symbols(leaving, entering)
              self.substitute(entering, row)
              self.rows.set(entering, row)
            }
          None => ()
        }
      None => ()
    }
  }
}

///|
/// Returns `true` if `constraint` is currently active in the solver.
pub fn Solver::has_constraint(
  self : Solver,
  constraint : @core.Constraint,
) -> Bool {
  self.cns.contains(constraint)
}

///|
/// Adds a linear constraint to the solver.
/// Raises `DuplicateConstraint` or `UnsatisfiableConstraint` without corrupting solver state.
pub fn Solver::add_constraint(
  self : Solver,
  constraint : @core.Constraint,
) -> Unit raise @core.SolverError {
  if self.cns.contains(constraint) {
    raise @core.SolverError::DuplicateConstraint(
      "Constraint is already registered in solver.",
    )
  }

  let saved_vars : Map[@core.Variable, Symbol] = Map([])
  for v, sym in self.vars {
    saved_vars.set(v, sym)
  }
  let (row, tag) = self.create_row(constraint)
  let mut subject = choose_subject(row, tag)

  if subject.kind == SymbolKind::Invalid && all_dummies(row) {
    if !@core.near_zero(row.constant) {
      self.vars.clear()
      for v, sym in saved_vars {
        self.vars.set(v, sym)
      }
      raise @core.SolverError::UnsatisfiableConstraint(
        "Required constraint is unsatisfiable.",
      )
    } else {
      subject = tag.marker
    }
  }

  if subject.kind == SymbolKind::Invalid {
    let saved_rows : Map[Symbol, Row] = Map([])
    for sym, r in self.rows {
      saved_rows.set(sym, r.clone())
    }
    let saved_objective = self.objective.clone()
    let saved_infeasible = self.infeasible_rows.copy()
    if !self.add_with_artificial_variable(row) {
      self.rows.clear()
      for sym, r in saved_rows {
        self.rows.set(sym, r)
      }
      self.vars.clear()
      for v, sym in saved_vars {
        self.vars.set(v, sym)
      }
      self.objective = saved_objective
      self.infeasible_rows.clear()
      for sym in saved_infeasible {
        self.infeasible_rows.push(sym)
      }
      raise @core.SolverError::UnsatisfiableConstraint(
        "Required constraint is unsatisfiable.",
      )
    }
  } else {
    row.solve_for_symbol(subject)
    self.substitute(subject, row)
    self.rows.set(subject, row)
  }

  self.cns.set(constraint, tag)
  self.optimize(self.objective)
}

///|
/// Transactionally adds all constraints in `constraints`.
/// If any constraint fails, previously added constraints from this batch are rolled back.
pub fn Solver::add_constraints(
  self : Solver,
  constraints : Array[@core.Constraint],
) -> Unit raise @core.SolverError {
  let added : Array[@core.Constraint] = []
  errdefer {
    let mut i = added.length() - 1
    while i >= 0 {
      self.remove_constraint(added[i]) catch {
        _ => ()
      }
      i = i - 1
    }
  }
  for cn in constraints {
    self.add_constraint(cn)
    added.push(cn)
  }
}

///|
/// Removes a previously added constraint from the solver.
pub fn Solver::remove_constraint(
  self : Solver,
  constraint : @core.Constraint,
) -> Unit raise @core.SolverError {
  let tag = match self.cns.get(constraint) {
    Some(t) => t
    None =>
      raise @core.SolverError::UnknownConstraint(
        "Constraint is not registered in solver.",
      )
  }

  self.cns.remove(constraint)
  self.remove_constraint_effects(constraint, tag)

  match self.rows.get(tag.marker) {
    Some(_) => self.rows.remove(tag.marker)
    None => {
      let leaving = self.get_marker_leaving_row(tag.marker)
      if leaving.kind == SymbolKind::Invalid {
        raise @core.SolverError::InternalSolverError(
          "Failed to find leaving row while removing constraint.",
        )
      }
      match self.rows.get(leaving) {
        Some(row) => {
          self.rows.remove(leaving)
          row.solve_for_symbols(leaving, tag.marker)
          self.substitute(tag.marker, row)
        }
        None =>
          raise @core.SolverError::InternalSolverError(
            "Leaving row missing during constraint removal.",
          )
      }
    }
  }

  self.optimize(self.objective)
}

///|
/// Returns `true` if `variable` is registered as an edit variable.
pub fn Solver::has_edit_variable(
  self : Solver,
  variable : @core.Variable,
) -> Bool {
  self.edits.contains(variable)
}

///|
/// Registers an edit variable with a non-required strength for incremental `suggest_value` updates.
pub fn Solver::add_edit_variable(
  self : Solver,
  variable : @core.Variable,
  strength : Double,
) -> Unit raise @core.SolverError {
  if self.edits.contains(variable) {
    raise @core.SolverError::DuplicateEditVariable(
      "Edit variable is already registered.",
    )
  }
  let clipped = @core.strength_clip(strength)
  if clipped == @core.STRENGTH_REQUIRED {
    raise @core.SolverError::BadRequiredStrength(
      "Edit variable strength cannot be REQUIRED.",
    )
  }
  let cn = @core.Constraint::new(
    @core.Expression::from_variable(variable),
    @core.Relation::Eq,
    strength=clipped,
  )
  self.add_constraint(cn)
  match self.cns.get(cn) {
    Some(tag) =>
      self.edits.set(variable, { tag, constraint: cn, constant: 0.0, })
    None =>
      raise @core.SolverError::InternalSolverError(
        "Edit constraint tag missing after add_constraint.",
      )
  }
}

///|
/// Unregisters a previously registered edit variable.
pub fn Solver::remove_edit_variable(
  self : Solver,
  variable : @core.Variable,
) -> Unit raise @core.SolverError {
  let info = match self.edits.get(variable) {
    Some(e) => e
    None =>
      raise @core.SolverError::UnknownEditVariable(
        "Edit variable is not registered.",
      )
  }
  self.remove_constraint(info.constraint)
  self.edits.remove(variable)
}

///|
/// Incrementally suggests a new target value for a registered edit variable using dual simplex.
pub fn Solver::suggest_value(
  self : Solver,
  variable : @core.Variable,
  value : Double,
) -> Unit raise @core.SolverError {
  let info = match self.edits.get(variable) {
    Some(e) => e
    None =>
      raise @core.SolverError::UnknownEditVariable(
        "Edit variable is not registered.",
      )
  }
  let delta = value - info.constant
  info.constant = value

  match self.rows.get(info.tag.marker) {
    Some(row) =>
      if row.add(-delta) < 0.0 {
        self.infeasible_rows.push(info.tag.marker)
      }
    None =>
      match self.rows.get(info.tag.other) {
        Some(row) =>
          if row.add(delta) < 0.0 {
            self.infeasible_rows.push(info.tag.other)
          }
        None =>
          for sym, row in self.rows {
            let coeff = row.coefficient_for(info.tag.marker)
            if coeff != 0.0 &&
              row.add(delta * coeff) < 0.0 &&
              sym.kind != SymbolKind::External {
              self.infeasible_rows.push(sym)
            }
          }
      }
  }

  self.dual_optimize()
}

///|
/// Synchronizes all variable values from the current simplex tableau.
pub fn Solver::update_variables(self : Solver) -> Unit {
  for variable, sym in self.vars {
    let v = match self.rows.get(sym) {
      Some(row) => row.constant
      None => 0.0
    }
    self.values.set(variable, v)
  }
}

///|
/// Returns the last updated value of `variable` (defaults to `0.0` if unseen).
pub fn Solver::value(self : Solver, variable : @core.Variable) -> Double {
  match self.values.get(variable) {
    Some(v) => v
    None => 0.0
  }
}
