# Third-Party Dependencies and Standards Attribution

## Runtime Dependency

- **Package**: `sgy1023-crt/cassowary` (`@0.2.1`)
- **Repository**: https://github.com/sgy1023-crt/MoonCassowary
- **License**: BSD-3-Clause
- **Role**: Provides the underlying Cassowary incremental dual-simplex constraint solver (`Solver`, `Variable`, `Expression`, `Constraint`, `Relation`). MoonKiwi does **not** reimplement Cassowary; instead it builds a Visual Format Language (VFL) compiler, AutoLayout view hierarchy & responsive breakpoint engine, MUS conflict/ambiguity diagnostic layer, and SVG wireframe exporter cleanly on top of `sgy1023-crt/cassowary`.

## Standards and Independent Reference Tools

- **Apple AutoLayout Visual Format Language (VFL)**: Syntax and priority semantics reference Apple's Auto Layout Visual Format Language specification (1..1000 priority scale, `H:`/`V:` orientation, superview `|` anchors, standard/custom connections, compound view predicates, and alignment options) and the open-source MIT-licensed JavaScript VFL engine [`IjzerenHein/autolayout.js`](https://github.com/IjzerenHein/autolayout.js) (used as an independent external oracle in `scripts/vfl_oracle.mjs`, not bundled in this package).
- **Conflict Isolation (MUS/IIS)**: Minimal Unsatisfiable Subset extraction follows standard QuickXplain / deletion-based irreducible inconsistent subsystem algorithms (Junker, AAAI 2004).
