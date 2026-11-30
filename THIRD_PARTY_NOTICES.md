# Third-Party Notices and Upstream Attribution

## Upstream Reference

- **Project**: Kiwi (`nucleic/kiwi`)
- **Repository**: https://github.com/nucleic/kiwi
- **Reference Version**: `1.4.9` (verified via Python `kiwisolver 1.4.9`)
- **Upstream License**: BSD-3-Clause
- **Original Algorithm**: Cassowary linear arithmetic constraint solving algorithm (Greg J. Badros, Alan Borning, Peter J. Stuckey, *The Cassowary Linear Arithmetic Constraint Solving Algorithm*, ACM TOCHI, 2001).

## Scope of Attribution

`MoonKiwi` is a pure MoonBit reimplementation of the Cassowary incremental dual-simplex solver inspired by the API semantics, strength hierarchy, error conditions, and test behavior of `nucleic/kiwi`. All MoonBit source files in this repository are written from scratch without copying C++ source files or linking native C++ code via FFI.

The differential verification script in `scripts/diff_oracle.py` invokes the independently installed `kiwisolver` Python package as an external reference oracle to verify numerical equivalence.
