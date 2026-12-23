# MoonKiwi (v0.2.2)

**`MoonKiwi`** is an **Apple AutoLayout Visual Format Language (VFL) compiler**, **responsive view layout engine**, **MUS conflict & ambiguity diagnostic toolkit**, and **SVG wireframe exporter** written in pure MoonBit on top of the MoonBit ecosystem's existing Cassowary solver package [`sgy1023-crt/cassowary`](https://mooncakes.io/docs/sgy1023-crt/cassowary).

> **Architecture & Ecosystem Boundary (v0.2.0)**: `MoonKiwi` does **not** reimplement Cassowary. All low-level incremental dual-simplex solving is delegated directly to `sgy1023-crt/cassowary@0.2.1`. `MoonKiwi` focuses strictly on the upper-layer capabilities missing from the MoonBit ecosystem: VFL parsing & compilation, Apple AutoLayout intrinsic sizing (`Content Hugging` / `Compression Resistance`) & responsive breakpoints, Minimal Unsatisfiable Subset (MUS/IIS) conflict isolation, under-constrained ambiguity interval detection, and self-contained SVG wireframe/diagnostic visualization.

- **Zero-FFI Cross-Backend Core**: Compiles and passes tests identically across `wasm-gc`, `wasm`, `js`, and `native`.
- **Visual Format Language (VFL) Compiler (`vfl/`)**:
  - Hand-written lexer & recursive-descent parser with byte-span diagnostics (`H:`, `V:`, `HV:`, superview `|`, standard/numeric/metric/predicate spacing, compound view predicates, view-relative multipliers `==super*0.5`, Apple `1..1000` priorities, and alignment options).
  - Lowers VFL rules into provenance-annotated `LayoutConstraint` IR.
- **AutoLayout View Engine & Responsive Breakpoints (`autolayout/`)**:
  - `ViewConfig` with `intrinsic_width`/`intrinsic_height`, `hugging_h`/`hugging_v`, and `compression_h`/`compression_v` priorities.
  - `BreakpointRule` sets automatically switch layouts when container width crosses breakpoints.
- **Conflict (MUS/IIS) & Ambiguity Diagnostics (`diagnose/`)**:
  - **Minimal Unsatisfiable Subset (MUS)** extractor isolates exact irreducible conflicting VFL rules and ranks minimal-violation repair suggestions.
  - **Ambiguity Detector** certifies unbounded directions via the optimal-face homogeneous recession cone (`rec(F*)`) and locks bounded optimal faces with strictly `REQUIRED` hard constraints (`Z(y) <= Z*`, decoupled by scalar variable components and conditioned weight bands) over `sgy1023-crt/cassowary`—eliminating heuristic soft-probe drift so unique optimal layouts never report false free intervals while returning exact `[min, max]`, `[min, +inf)`, `(-inf, max]`, or `(-inf, +inf)` intervals (`None` / JSON `null` for unbounded endpoints plus `unbounded_low`/`unbounded_high`/`interval`).
- **SVG Wireframe & Diagnostic Renderer (`svg/`) + Declarative JSON & CLI (`scene/`, `cmd/moonkiwi/`)**:
  - Exports solved layouts with orange dashed `[AMBIGUOUS]` highlights, or red MUS conflict diagnostic cards, directly to self-contained SVG.

---

## Package Architecture

| Package | Targets | Responsibility |
|---|---|---|
| `matrix486/moonkiwi` | All targets | Unified public facade re-exporting VFL, AutoLayout, diagnostics, SVG, and JSON scene APIs |
| `matrix486/moonkiwi/vfl` | All targets | VFL lexer, recursive-descent parser, span diagnostics, priority mapping, and IR compiler |
| `matrix486/moonkiwi/autolayout` | All targets | `AutoLayoutDocument`, intrinsic hugging/compression, breakpoints, and `sgy1023-crt/cassowary` lowering |
| `matrix486/moonkiwi/diagnose` | All targets | Deletion-based MUS conflict core extractor, ranked repair suggestions, and ambiguity interval detector |
| `matrix486/moonkiwi/svg` | All targets | Self-contained SVG wireframe renderer with ambiguity highlights and conflict diagnostic cards |
| `matrix486/moonkiwi/scene` | All targets | Declarative AutoLayout JSON spec parser, combined solver/diagnoser, JSON & SVG serializer |
| `matrix486/moonkiwi/cmd/moonkiwi` | All targets | Cross-backend CLI (`demo`, `vfl`, `solve-json`, `svg-json`) |

---

## Installation

```bash
moon add matrix486/moonkiwi
```

---

## Quick Start

### 1. Visual Format Language (VFL) + Intrinsic Content Hugging

```mbt check
///|
test "readme: VFL layout with intrinsic content hugging" {
  let doc = @moonkiwi.new_document()
  doc.add_view(
    "label",
    intrinsic_width=Some(120.0),
    hugging_h=750.0,
    compression_h=800.0,
  )
  doc.add_view(
    "input",
    intrinsic_width=Some(200.0),
    hugging_h=250.0,
    compression_h=500.0,
  )
  doc.add_vfl("H:|-10-[label]-8-[input]-10-|")
  doc.add_vfl("V:|-10-[label]-10-|")
  doc.add_vfl("V:|-10-[input]-10-|")

  let res = doc.solve(500.0, 52.0)
  assert_true((res.rect("label").unwrap().width - 120.0).abs() < 1.0e-5)
  assert_true((res.rect("input").unwrap().width - 352.0).abs() < 1.0e-5)
}
```

### 2. MUS Conflict Isolation & Ambiguity Diagnostics

```mbt check
///|
test "readme: MUS conflict isolation and ambiguity detection" {
  let conflict_doc = @moonkiwi.new_document()
  conflict_doc.add_vfl("H:|-10-[left(>=200)]-10-[right(>=200)]-10-|")
  conflict_doc.add_vfl("V:|-10-[left(40)]")

  let report = @moonkiwi.diagnose_document(conflict_doc, 300.0, 120.0)
  assert_false(report.conflict.is_satisfiable)
  // Isolates only the 5 conflicting horizontal constraints, excluding unrelated V: rule
  assert_eq(report.conflict.mus.length(), 5)
  assert_true(report.conflict.repairs.length() >= 1)

  let amb_doc = @moonkiwi.new_document()
  amb_doc.add_vfl("H:|-(>=40)-[card(120)]-(>=40)-|")
  amb_doc.add_vfl("V:|-60-[card(80)]")
  let amb_report = @moonkiwi.diagnose_document(amb_doc, 500.0, 300.0)
  assert_eq(amb_report.ambiguities.length(), 1)
  assert_true(
    (amb_report.ambiguities[0].min_feasible.unwrap() - 40.0).abs() < 1.0e-3,
  )
  assert_true(
    (amb_report.ambiguities[0].max_feasible.unwrap() - 340.0).abs() < 1.0e-3,
  )

  // Completely free horizontal position -> exact unbounded interval (-inf, +inf)
  let free_doc = @moonkiwi.new_document()
  free_doc.add_vfl("H:[free(100)]")
  free_doc.add_vfl("V:|-20-[free(40)]")
  let free_report = @moonkiwi.diagnose_document(free_doc, 500.0, 300.0)
  assert_eq(free_report.ambiguities.length(), 1)
  assert_eq(free_report.ambiguities[0].min_feasible, None)
  assert_eq(free_report.ambiguities[0].max_feasible, None)
  assert_true(free_report.ambiguities[0].unbounded_low)
  assert_true(free_report.ambiguities[0].unbounded_high)
  assert_eq(free_report.ambiguities[0].format_interval(), "(-inf, +inf)")
}
```

### 3. CLI Usage

```bash
# Run built-in responsive breakpoints, MUS conflict, and ambiguity demo
moon run cmd/moonkiwi -- demo

# Compile, solve, and diagnose VFL rules directly from CLI
moon run cmd/moonkiwi -- vfl 800 600 "H:|-16-[nav(220)]-12-[main]-16-|" "V:|-16-[nav]-16-|" "V:|-16-[main]-16-|"

# Solve & diagnose a declarative JSON AutoLayout document
moon run cmd/moonkiwi -- solve-json '{"viewport":{"width":500,"height":300},"vfl":["H:|-(>=40)-[card(120)]-(>=40)-|","V:|-60-[card(80)]"]}'

# Export SVG wireframe or conflict card
moon run cmd/moonkiwi -- svg-json '{"viewport":{"width":500,"height":300},"vfl":["H:|-(>=40)-[card(120)]-(>=40)-|","V:|-60-[card(80)]"]}'
```

---

## Scope & Limitations

- Delegates linear constraint solving to `sgy1023-crt/cassowary@0.2.1`; nonlinear constraints and integer programming (MILP) are out of scope.
- VFL supports single-container flat/sibling layouts plus responsive breakpoints; nested subview recursive coordinate transforms and native OS UI widget bindings are not bundled.
- `svg` produces static wireframe/diagnostic SVG documents and does not embed an interactive DOM/Canvas runtime.

---

## Dependencies & License

- **License**: Apache-2.0 (see [LICENSE](LICENSE) and [NOTICE](NOTICE)).
- **Ecosystem Dependency**: Uses [`sgy1023-crt/cassowary`](https://github.com/sgy1023-crt/MoonCassowary) (`@0.2.1`, BSD-3-Clause) as its underlying Cassowary solver. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
