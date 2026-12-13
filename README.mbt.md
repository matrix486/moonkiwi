# MoonKiwi

**`MoonKiwi`** is a pure MoonBit implementation of the **Cassowary incremental linear constraint solver** (referencing [`nucleic/kiwi`](https://github.com/nucleic/kiwi) v1.4.9), paired with a **2D constraint layout builder**, **declarative JSON scene engine**, and **CLI runner**.

- **Zero-FFI Cross-Backend Core**: Compiles and passes tests identically across `wasm-gc`, `wasm`, `js`, and `native` using only `moonbitlang/core`.
- **Full Cassowary Dual-Simplex Semantics**:
  - Variables, linear expressions (`Add`/`Sub`/`Neg` operators, `scale`, checked `div`), equality/inequality constraints (`==`, `<=`, `>=`), and Cassowary priority strengths (`REQUIRED`, `STRONG`, `MEDIUM`, `WEAK`, plus custom weighted strengths).
  - Dynamic constraint addition/removal (including transactional `add_constraints`), incremental `EditVariable` / `suggest_value` updates via dual-simplex re-optimization, and `dump_summary` diagnostics.
  - Atomic tableau & variable-map rollback on `UnsatisfiableConstraint` so failed required constraints never corrupt existing feasible solutions.
- **2D Constraint Layout & JSON Scene Interop**:
  - `LayoutBox` / `LayoutSystem` with `hstack`, `vstack`, `contain`, alignment, equal width/height, min/max bounds, and aspect-ratio helpers.
  - Declarative JSON scene parser/serializer (`solve_json`) supporting multi-step incremental suggestions as well as dynamic `remove_constraints` and `remove_edits`.
- **Independently Verified**: Differential oracle (`scripts/diff_oracle.py`) verified **50 / 50** fixed, dynamic-removal, and seeded random multi-step scenes (**860** variable evaluations) against upstream Python `kiwisolver 1.4.9`.

---

## Package Architecture

| Package | Targets | Responsibility |
|---|---|---|
| `matrix486/moonkiwi` | All targets | Unified public facade re-exporting core, solver, layout, and scene APIs |
| `matrix486/moonkiwi/core` | All targets | `Variable`, `Term`, `Expression`, `Relation`, `Constraint`, `Strength`, `SolverError` |
| `matrix486/moonkiwi/solver` | All targets | Tableau symbols, sparse row algebra, Cassowary dual-simplex `Solver`, edit variables, rollback |
| `matrix486/moonkiwi/layout` | All targets | 2D `LayoutBox`, `Rect`, `LayoutSystem` (`hstack`, `vstack`, `contain`, alignment, aspect ratio) |
| `matrix486/moonkiwi/scene` | All targets | Declarative JSON scene parser, multi-step solver, and JSON serializer |
| `matrix486/moonkiwi/cmd/moonkiwi` | All targets | CLI tool (`demo`, `solve`, `check`, `bench`) |

---

## Installation

```bash
moon add matrix486/moonkiwi
```

---

## Quick Start

### 1. Incremental Linear Constraint Solving

```mbt check
///|
test "readme: incremental constraint solving with edit variables" {
  let s = @moonkiwi.new_solver()
  let left = @moonkiwi.variable(name="left")
  let mid = @moonkiwi.variable(name="mid")
  let right = @moonkiwi.variable(name="right")

  s.add_constraint(left.to_expr().ge(@moonkiwi.constant(0.0)))
  s.add_constraint(right.to_expr().le(@moonkiwi.constant(100.0)))
  s.add_constraint(
    right.to_expr().sub(left.to_expr()).ge(@moonkiwi.constant(20.0)),
  )
  s.add_constraint(
    mid.to_expr().scale(2.0).eq(left.to_expr().add(right.to_expr())),
  )

  s.add_edit_variable(left, @moonkiwi.STRENGTH_STRONG)
  s.add_edit_variable(right, @moonkiwi.STRENGTH_STRONG)
  s.suggest_value(left, 10.0)
  s.suggest_value(right, 90.0)
  s.update_variables()
  assert_true(@moonkiwi.near_zero(s.value(mid) - 50.0))

  // Dragging right past 100 clamps to upper bound
  s.suggest_value(right, 150.0)
  s.update_variables()
  assert_true(@moonkiwi.near_zero(s.value(right) - 100.0))
  assert_true(@moonkiwi.near_zero(s.value(mid) - 55.0))
}
```

### 2. 2D Responsive Constraint Layout

```mbt check
///|
test "readme: 2d horizontal stack layout" {
  let ui = @moonkiwi.new_layout()
  let screen = ui.add_box("screen")
  let nav = ui.add_box("nav")
  let main_pane = ui.add_box("main")

  ui.pin_bounds(screen, 0.0, 0.0, 1000.0, 600.0)
  ui.hstack(screen, [nav, main_pane], gap=12.0, padding=16.0)
  ui.set_width(nav, 240.0)
  ui.solve()

  let r_main = ui.rect(main_pane)
  assert_true(@moonkiwi.near_zero(r_main.left - 268.0))
  assert_true(@moonkiwi.near_zero(r_main.width - 716.0))
  assert_true(@moonkiwi.near_zero(r_main.height - 568.0))
}
```

### 3. CLI Usage

```bash
# Run the built-in responsive 3-column IDE layout demo
moon run cmd/moonkiwi -- demo

# Solve a declarative JSON scene
moon run cmd/moonkiwi -- solve '{"variables":["x","y"],"constraints":[{"terms":[["x",1],["y",1]],"constant":-100,"op":"=="},{"terms":[["x",1]],"constant":-30,"op":"==","strength":"strong"}]}'

# Check satisfiability
moon run cmd/moonkiwi -- check '{"variables":["x"],"constraints":[{"terms":[["x",1]],"constant":-10,"op":">="}]}'

# Run incremental dual-simplex benchmark
moon run cmd/moonkiwi -- bench 1000
```

---

## Scope & Limitations

- Supports linear equalities and inequalities over real (`Double`) variables; **nonlinear constraints** and **integer programming (MILP)** are intentionally out of scope.
- `layout` computes 2D bounding rectangles (`Rect`) and intentionally does not couple to any graphics/DOM/terminal rendering backend.
- `cmd/moonkiwi` is cross-backend (`wasm-gc`/`wasm`/`js`/`native`) with zero FFI; `solve` reports errors as structured JSON (`{"error": "..."}`) and `check` reports `OK (...)` / `FAIL: ...` on stdout.

---

## Upstream Attribution & License

- **SPDX License Expression**: `Apache-2.0 AND BSD-3-Clause`
- **Own Original Code**: Licensed under **Apache-2.0** (see [LICENSE](LICENSE) and [NOTICE](NOTICE)), covering `layout/`, `scene/`, `cmd/moonkiwi/`, root facade, tests, and documentation.
- **Ported / Derived Solver Core**: `solver/row.mbt`, `solver/solver.mbt`, and the Kiwi-derived core types/strengths in `core/types.mbt` are MoonBit cross-language ports/adaptations of [`nucleic/kiwi`](https://github.com/nucleic/kiwi) v1.4.9 (`Copyright (c) 2013-2025, Nucleic Development Team`, **BSD-3-Clause**).
- **Retained Upstream Terms**: The full verbatim Nucleic copyright notice, BSD-3-Clause redistribution conditions, and disclaimer are preserved in [LICENSES/LICENSE-KIWI-BSD-3-Clause.txt](LICENSES/LICENSE-KIWI-BSD-3-Clause.txt), [NOTICE](NOTICE), and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
