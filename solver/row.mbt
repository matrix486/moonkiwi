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
/// Kind of internal tableau symbol in Cassowary.
#derive(Eq, Debug)
pub(all) enum SymbolKind {
  Invalid
  External
  Slack
  Error
  Dummy
}

///|
/// A tableau symbol with unique ID and classification.
#derive(Debug)
pub struct Symbol {
  id : Int32
  kind : SymbolKind
}

///|
pub impl Eq for Symbol with fn equal(self, other) {
  self.id == other.id
}

///|
pub impl Compare for Symbol with fn compare(self, other) {
  self.id.compare(other.id)
}

///|
pub impl Hash for Symbol with fn hash_combine(self, hasher) {
  hasher.combine_int(self.id)
}

///|
fn Symbol::invalid() -> Symbol {
  { id: 0, kind: SymbolKind::Invalid, }
}

///|
fn Symbol::new(id : Int32, kind : SymbolKind) -> Symbol {
  { id, kind, }
}

///|
/// A sparse linear row in the simplex tableau: `constant + sum(coeff_i * sym_i) = 0`.
#derive(Debug)
struct Row {
  cells : Map[Symbol, Double]
  mut constant : Double
}

///|
fn Row::new(constant : Double) -> Row {
  { cells: Map([]), constant, }
}

///|
fn Row::clone(self : Row) -> Row {
  let cells : Map[Symbol, Double] = Map([])
  for sym, coeff in self.cells {
    cells.set(sym, coeff)
  }
  { cells, constant: self.constant, }
}

///|
/// Adds `value` to the row's constant and returns the new constant.
fn Row::add(self : Row, value : Double) -> Double {
  self.constant = self.constant + value
  self.constant
}

///|
/// Inserts `coefficient * symbol` into the row, removing the entry if it cancels to near zero.
fn Row::insert_symbol(
  self : Row,
  symbol : Symbol,
  coefficient : Double,
) -> Unit {
  let next = match self.cells.get(symbol) {
    Some(prev) => prev + coefficient
    None => coefficient
  }
  if @core.near_zero(next) {
    self.cells.remove(symbol)
  } else {
    self.cells.set(symbol, next)
  }
}

///|
/// Inserts `coefficient * other` into `self`.
fn Row::insert_row(self : Row, other : Row, coefficient : Double) -> Unit {
  self.constant = self.constant + other.constant * coefficient
  for sym, coeff in other.cells {
    self.insert_symbol(sym, coeff * coefficient)
  }
}

///|
/// Removes `symbol` from the row's cells.
fn Row::remove(self : Row, symbol : Symbol) -> Unit {
  self.cells.remove(symbol)
}

///|
/// Negates the constant and all cell coefficients.
fn Row::reverse_sign(self : Row) -> Unit {
  self.constant = -self.constant
  let keys : Array[Symbol] = []
  for sym, _ in self.cells {
    keys.push(sym)
  }
  for sym in keys {
    match self.cells.get(sym) {
      Some(c) => self.cells.set(sym, -c)
      None => ()
    }
  }
}

///|
/// Solves the row for `symbol`, assuming `symbol` is present with a non-zero coefficient.
/// Transforms `c + a*s + sum = 0` into `s = (-c/a) + sum((-coeff/a)*sym)`.
fn Row::solve_for_symbol(self : Row, symbol : Symbol) -> Unit {
  match self.cells.get(symbol) {
    Some(coeff) => {
      self.cells.remove(symbol)
      let inv = -1.0 / coeff
      self.constant = self.constant * inv
      let keys : Array[Symbol] = []
      for sym, _ in self.cells {
        keys.push(sym)
      }
      for sym in keys {
        match self.cells.get(sym) {
          Some(c) => self.cells.set(sym, c * inv)
          None => ()
        }
      }
    }
    None => ()
  }
}

///|
/// Pivots the row from basic variable `lhs` to basic variable `rhs`.
fn Row::solve_for_symbols(self : Row, lhs : Symbol, rhs : Symbol) -> Unit {
  self.insert_symbol(lhs, -1.0)
  self.solve_for_symbol(rhs)
}

///|
/// Returns the coefficient of `symbol` in the row, or `0.0` if absent.
fn Row::coefficient_for(self : Row, symbol : Symbol) -> Double {
  match self.cells.get(symbol) {
    Some(c) => c
    None => 0.0
  }
}

///|
/// Substitutes `symbol = row` into `self` when `symbol` appears in `self`.
fn Row::substitute(self : Row, symbol : Symbol, row : Row) -> Unit {
  match self.cells.get(symbol) {
    Some(coeff) => {
      self.cells.remove(symbol)
      self.insert_row(row, coeff)
    }
    None => ()
  }
}
