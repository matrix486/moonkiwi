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
/// Numerical tolerance matching upstream `nucleic/kiwi` (`1e-8`).
pub const EPS : Double = 1.0e-8

///|
/// Returns `true` when `value` is within `EPS` of zero.
pub fn near_zero(value : Double) -> Bool {
  if value < 0.0 {
    -value < EPS
  } else {
    value < EPS
  }
}

///|
fn clamp_double(value : Double, lo : Double, hi : Double) -> Double {
  if value < lo {
    lo
  } else if value > hi {
    hi
  } else {
    value
  }
}

///|
/// Required constraint strength (`1_001_001_000.0`).
pub const STRENGTH_REQUIRED : Double = 1_001_001_000.0

///|
/// Strong constraint strength (`1_000_000.0`).
pub const STRENGTH_STRONG : Double = 1_000_000.0

///|
/// Medium constraint strength (`1_000.0`).
pub const STRENGTH_MEDIUM : Double = 1_000.0

///|
/// Weak constraint strength (`1.0`).
pub const STRENGTH_WEAK : Double = 1.0

///|
/// Creates a weighted Cassowary strength from `(a, b, c)` components and weight `w`.
pub fn strength_create(
  a : Double,
  b : Double,
  c : Double,
  w~ : Double = 1.0,
) -> Double {
  let mut result = 0.0
  result = result + clamp_double(a * w, 0.0, 1000.0) * 1_000_000.0
  result = result + clamp_double(b * w, 0.0, 1000.0) * 1_000.0
  result = result + clamp_double(c * w, 0.0, 1000.0)
  result
}

///|
/// Clamps a raw strength value into `[0.0, STRENGTH_REQUIRED]`.
pub fn strength_clip(value : Double) -> Double {
  clamp_double(value, 0.0, STRENGTH_REQUIRED)
}

///|
let next_var_id : Ref[Int32] = Ref(1)

///|
let next_constraint_id : Ref[Int32] = Ref(1)

///|
/// A decision variable in a linear constraint system.
/// Distinct `Variable::new` calls produce distinct variable identities even with the same name.
#derive(Debug)
pub struct Variable {
  id : Int32
  name : String
}

///|
pub impl Eq for Variable with fn equal(self, other) {
  self.id == other.id
}

///|
pub impl Compare for Variable with fn compare(self, other) {
  self.id.compare(other.id)
}

///|
pub impl Hash for Variable with fn hash_combine(self, hasher) {
  hasher.combine_int(self.id)
}

///|
/// Creates a new decision variable with an optional human-readable name.
pub fn Variable::new(name~ : String = "") -> Variable {
  let id = next_var_id.val
  next_var_id.val = id + 1
  { id, name, }
}

///|
pub fn Variable::id(self : Variable) -> Int32 {
  self.id
}

///|
pub fn Variable::name(self : Variable) -> String {
  self.name
}

///|
/// Converts a variable into a `Term`.
pub fn Variable::to_term(self : Variable, coeff~ : Double = 1.0) -> Term {
  Term::new(self, coefficient=coeff)
}

///|
/// Converts a variable into an `Expression`.
pub fn Variable::to_expr(self : Variable) -> Expression {
  Expression::from_variable(self)
}

///|
/// A variable multiplied by a scalar coefficient.
#derive(Eq, Debug)
pub struct Term {
  variable : Variable
  coefficient : Double
}

///|
pub fn Term::new(variable : Variable, coefficient~ : Double = 1.0) -> Term {
  { variable, coefficient, }
}

///|
pub fn Term::variable(self : Term) -> Variable {
  self.variable
}

///|
pub fn Term::coefficient(self : Term) -> Double {
  self.coefficient
}

///|
pub fn Term::neg(self : Term) -> Term {
  { variable: self.variable, coefficient: -self.coefficient, }
}

///|
pub fn Term::scale(self : Term, factor : Double) -> Term {
  { variable: self.variable, coefficient: self.coefficient * factor, }
}

///|
pub fn Term::to_expr(self : Term) -> Expression {
  Expression::from_term(self)
}

///|
/// A linear expression of the form `sum(coeff_i * var_i) + constant`.
#derive(Debug)
pub struct Expression {
  terms : Array[Term]
  constant : Double
}

///|
pub fn Expression::new(
  terms : Array[Term],
  constant~ : Double = 0.0,
) -> Expression {
  { terms, constant, }
}

///|
pub fn Expression::from_constant(constant : Double) -> Expression {
  { terms: [], constant, }
}

///|
pub fn Expression::from_term(
  term : Term,
  constant~ : Double = 0.0,
) -> Expression {
  { terms: [term], constant, }
}

///|
pub fn Expression::from_variable(
  variable : Variable,
  constant~ : Double = 0.0,
) -> Expression {
  { terms: [Term::new(variable, coefficient=1.0)], constant, }
}

///|
pub fn Expression::terms(self : Expression) -> Array[Term] {
  self.terms
}

///|
pub fn Expression::constant(self : Expression) -> Double {
  self.constant
}

///|
pub fn Expression::is_constant(self : Expression) -> Bool {
  self.terms.is_empty()
}

///|
/// Negates all coefficients and the constant.
pub fn Expression::neg(self : Expression) -> Expression {
  let out : Array[Term] = Array(capacity=self.terms.length())
  for term in self.terms {
    out.push(term.neg())
  }
  { terms: out, constant: -self.constant, }
}

///|
/// Scales the expression by a scalar factor.
pub fn Expression::scale(self : Expression, factor : Double) -> Expression {
  let out : Array[Term] = Array(capacity=self.terms.length())
  for term in self.terms {
    out.push(term.scale(factor))
  }
  { terms: out, constant: self.constant * factor, }
}

///|
/// Divides all coefficients and the constant by `divisor`.
/// Raises `InternalSolverError` when `divisor` is near zero.
pub fn Expression::div(
  self : Expression,
  divisor : Double,
) -> Expression raise SolverError {
  if near_zero(divisor) {
    raise SolverError::InternalSolverError(
      "Cannot divide linear expression by zero.",
    )
  }
  self.scale(1.0 / divisor)
}

///|
pub impl Add for Expression with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Expression with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Neg for Expression with fn neg(self) {
  self.neg()
}

///|
/// Adds two linear expressions.
pub fn Expression::add(self : Expression, other : Expression) -> Expression {
  let out : Array[Term] = Array(
    capacity=self.terms.length() + other.terms.length(),
  )
  for term in self.terms {
    out.push(term)
  }
  for term in other.terms {
    out.push(term)
  }
  { terms: out, constant: self.constant + other.constant, }
}

///|
/// Subtracts `other` from `self`.
pub fn Expression::sub(self : Expression, other : Expression) -> Expression {
  self.add(other.neg())
}

///|
/// Adds a scalar constant to the expression.
pub fn Expression::add_constant(self : Expression, c : Double) -> Expression {
  let out = self.terms.copy()
  { terms: out, constant: self.constant + c, }
}

///|
/// Adds a single term to the expression.
pub fn Expression::add_term(self : Expression, term : Term) -> Expression {
  let out = self.terms.copy()
  out.push(term)
  { terms: out, constant: self.constant, }
}

///|
/// Combines duplicate variable terms and drops terms whose combined coefficient is near zero.
pub fn Expression::reduce(self : Expression) -> Expression {
  let acc : Map[Variable, Double] = Map([])
  let order : Array[Variable] = []
  for term in self.terms {
    match acc.get(term.variable) {
      Some(prev) => acc.set(term.variable, prev + term.coefficient)
      None => {
        order.push(term.variable)
        acc.set(term.variable, term.coefficient)
      }
    }
  }
  let reduced : Array[Term] = []
  for v in order {
    match acc.get(v) {
      Some(coeff) =>
        if !near_zero(coeff) {
          reduced.push(Term::new(v, coefficient=coeff))
        }
      None => ()
    }
  }
  { terms: reduced, constant: self.constant, }
}

///|
/// Relational operator for a linear constraint (`expr op 0`).
#derive(Eq, Debug)
pub(all) enum Relation {
  Eq
  Le
  Ge
}

///|
/// A linear constraint of the form `expression <op> 0` with a Cassowary strength.
#derive(Debug)
pub struct Constraint {
  id : Int32
  expression : Expression
  relation : Relation
  strength : Double
}

///|
pub impl Eq for Constraint with fn equal(self, other) {
  self.id == other.id
}

///|
pub impl Compare for Constraint with fn compare(self, other) {
  self.id.compare(other.id)
}

///|
pub impl Hash for Constraint with fn hash_combine(self, hasher) {
  hasher.combine_int(self.id)
}

///|
/// Creates a constraint `expression <relation> 0` with clipped strength.
pub fn Constraint::new(
  expression : Expression,
  relation : Relation,
  strength~ : Double = STRENGTH_REQUIRED,
) -> Constraint {
  let id = next_constraint_id.val
  next_constraint_id.val = id + 1
  {
    id,
    expression: expression.reduce(),
    relation,
    strength: strength_clip(strength),
  }
}

///|
/// Creates a constraint `lhs <relation> rhs` normalized to `(lhs - rhs) <relation> 0`.
pub fn Constraint::from_sides(
  lhs : Expression,
  relation : Relation,
  rhs : Expression,
  strength~ : Double = STRENGTH_REQUIRED,
) -> Constraint {
  Constraint::new(lhs.sub(rhs), relation, strength~)
}

///|
/// Returns a new constraint with the same expression and relation but a different strength.
pub fn Constraint::with_strength(
  self : Constraint,
  strength : Double,
) -> Constraint {
  Constraint::new(self.expression, self.relation, strength~)
}

///|
pub fn Constraint::id(self : Constraint) -> Int32 {
  self.id
}

///|
pub fn Constraint::expression(self : Constraint) -> Expression {
  self.expression
}

///|
pub fn Constraint::relation(self : Constraint) -> Relation {
  self.relation
}

///|
pub fn Constraint::strength(self : Constraint) -> Double {
  self.strength
}

///|
/// Convenience builder: `expr == rhs`.
pub fn Expression::eq(
  self : Expression,
  rhs : Expression,
  strength~ : Double = STRENGTH_REQUIRED,
) -> Constraint {
  Constraint::from_sides(self, Relation::Eq, rhs, strength~)
}

///|
/// Convenience builder: `expr <= rhs`.
pub fn Expression::le(
  self : Expression,
  rhs : Expression,
  strength~ : Double = STRENGTH_REQUIRED,
) -> Constraint {
  Constraint::from_sides(self, Relation::Le, rhs, strength~)
}

///|
/// Convenience builder: `expr >= rhs`.
pub fn Expression::ge(
  self : Expression,
  rhs : Expression,
  strength~ : Double = STRENGTH_REQUIRED,
) -> Constraint {
  Constraint::from_sides(self, Relation::Ge, rhs, strength~)
}

///|
/// Errors raised by the Cassowary solver, mirroring upstream `nucleic/kiwi` exceptions.
#derive(Eq, Debug)
pub(all) suberror SolverError {
  UnsatisfiableConstraint(String)
  DuplicateConstraint(String)
  UnknownConstraint(String)
  DuplicateEditVariable(String)
  UnknownEditVariable(String)
  BadRequiredStrength(String)
  InternalSolverError(String)
}
