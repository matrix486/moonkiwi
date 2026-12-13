#!/usr/bin/env python3
"""
Differential verification oracle comparing MoonKiwi against upstream `kiwisolver` (nucleic/kiwi).
Runs fixed realistic & dynamic-removal scenes + seeded random multi-step incremental scenes
and verifies feasibility, exact variable values, and optimal objective equivalence.
"""

import json
import os
import random
import subprocess
import kiwisolver as kiwi

STRENGTH_MAP = {
    "required": kiwi.strength.required,
    "strong": kiwi.strength.strong,
    "medium": kiwi.strength.medium,
    "weak": kiwi.strength.weak,
}


def resolve_strength(s):
    if isinstance(s, (int, float)):
        return float(s)
    return STRENGTH_MAP[s.lower()]


def normalize_step(step):
    if (
        "suggest" in step
        or "remove_constraints" in step
        or "remove_edits" in step
    ):
        return {
            "remove_constraints": list(step.get("remove_constraints", [])),
            "remove_edits": list(step.get("remove_edits", [])),
            "suggest": dict(step.get("suggest", {})),
        }
    return {
        "remove_constraints": [],
        "remove_edits": [],
        "suggest": dict(step),
    }


def solve_with_kiwisolver(scene):
    solver = kiwi.Solver()
    vars_map = {name: kiwi.Variable(name) for name in scene["variables"]}
    cn_by_id = {}

    for cn in scene.get("constraints", []):
        terms = [
            kiwi.Term(vars_map[var_name], float(coeff))
            for var_name, coeff in cn.get("terms", [])
        ]
        expr = kiwi.Expression(terms, float(cn.get("constant", 0.0)))
        op = cn["op"]
        if op in ("==", "=", "eq"):
            c = expr == 0.0
        elif op in ("<=", "le"):
            c = expr <= 0.0
        elif op in (">=", "ge"):
            c = expr >= 0.0
        else:
            raise ValueError(f"Unsupported op: {op}")
        strength = resolve_strength(cn.get("strength", "required"))
        built = c | strength
        solver.addConstraint(built)
        if "id" in cn and cn["id"] is not None:
            cn_by_id[cn["id"]] = built

    for ed in scene.get("edits", []):
        v = vars_map[ed["variable"]]
        st = resolve_strength(ed.get("strength", "strong"))
        solver.addEditVariable(v, st)
        if "value" in ed and ed["value"] is not None:
            solver.suggestValue(v, float(ed["value"]))

    solver.updateVariables()
    initial = {name: vars_map[name].value() for name in scene["variables"]}

    step_snaps = []
    for raw_step in scene.get("steps", []):
        step = normalize_step(raw_step)
        for cid in step["remove_constraints"]:
            solver.removeConstraint(cn_by_id[cid])
        for ename in step["remove_edits"]:
            solver.removeEditVariable(vars_map[ename])
        for name, val in step["suggest"].items():
            solver.suggestValue(vars_map[name], float(val))
        solver.updateVariables()
        step_snaps.append({name: vars_map[name].value() for name in scene["variables"]})

    return {"values": initial, "steps": step_snaps}


def solve_with_moonkiwi(scene, moon_exe, env):
    payload = json.dumps(scene, separators=(",", ":"))
    proc = subprocess.run(
        [moon_exe, "run", "cmd/moonkiwi", "--", "solve", payload],
        capture_output=True,
        text=True,
        env=env,
        check=True,
    )
    lines = [ln.strip() for ln in proc.stdout.splitlines() if ln.strip()]
    return json.loads(lines[-1])


def fixed_scenes():
    return [
        (
            "midpoint_bounds_drag",
            {
                "variables": ["left", "mid", "right"],
                "constraints": [
                    {"terms": [["left", 1]], "constant": 0, "op": ">="},
                    {"terms": [["right", 1]], "constant": -100, "op": "<="},
                    {"terms": [["right", 1], ["left", -1]], "constant": -20, "op": ">="},
                    {"terms": [["mid", 2], ["left", -1], ["right", -1]], "constant": 0, "op": "=="},
                ],
                "edits": [
                    {"variable": "left", "strength": "strong", "value": 10},
                    {"variable": "right", "strength": "strong", "value": 90},
                ],
                "steps": [
                    {"right": 150},
                    {"left": 92},
                    {"left": 5, "right": 45},
                ],
            },
            True,
        ),
        (
            "strength_hierarchy",
            {
                "variables": ["x", "y"],
                "constraints": [
                    {"terms": [["x", 1], ["y", 1]], "constant": -100, "op": "=="},
                    {"terms": [["x", 1]], "constant": -20, "op": "==", "strength": "weak"},
                    {"terms": [["x", 1]], "constant": -40, "op": "==", "strength": "medium"},
                    {"terms": [["y", 1]], "constant": -30, "op": "==", "strength": "strong"},
                ],
            },
            True,
        ),
        (
            "responsive_3col_ide",
            {
                "variables": ["vw", "sw", "ew", "iw"],
                "constraints": [
                    {"terms": [["sw", 1], ["ew", 1], ["iw", 1], ["vw", -1]], "constant": 36, "op": "=="},
                    {"terms": [["sw", 1]], "constant": -180, "op": ">="},
                    {"terms": [["sw", 1]], "constant": -240, "op": "==", "strength": "medium"},
                    {"terms": [["ew", 1]], "constant": -400, "op": ">="},
                    {"terms": [["iw", 1]], "constant": -200, "op": ">="},
                    {"terms": [["iw", 1]], "constant": -260, "op": "==", "strength": "weak"},
                ],
                "edits": [{"variable": "vw", "strength": "strong", "value": 1200}],
                "steps": [{"vw": 850}, {"vw": 920}, {"vw": 1440}],
            },
            True,
        ),
        (
            "negative_coeffs_chain",
            {
                "variables": ["a", "b", "c", "d"],
                "constraints": [
                    {"terms": [["a", 2], ["b", -1]], "constant": -10, "op": "=="},
                    {"terms": [["b", 1], ["c", 3]], "constant": -50, "op": "=="},
                    {"terms": [["c", 1], ["d", -2]], "constant": 5, "op": "=="},
                    {"terms": [["d", 1]], "constant": -7.5, "op": "==", "strength": "strong"},
                ],
            },
            True,
        ),
        (
            "dynamic_remove_required_and_edits",
            {
                "variables": ["x", "y"],
                "constraints": [
                    {"id": "sum", "terms": [["x", 1], ["y", 1]], "constant": -100, "op": "=="},
                    {"id": "req_x1", "terms": [["x", 1]], "constant": -30, "op": "=="},
                    {"id": "req_x2", "terms": [["x", 1]], "constant": -30, "op": "=="},
                    {"id": "lb_x", "terms": [["x", 1]], "constant": -25, "op": ">="},
                    {"id": "soft_x", "terms": [["x", 1]], "constant": -10, "op": "==", "strength": 500.0},
                ],
                "edits": [{"variable": "x", "strength": "strong", "value": 80}],
                "steps": [
                    {"remove_constraints": ["req_x1"]},
                    {"remove_constraints": ["req_x2"], "suggest": {"x": 20}},
                    {"remove_constraints": ["lb_x"], "suggest": {"x": 20}},
                    {"remove_edits": ["x"]},
                ],
            },
            True,
        ),
        (
            "unsatisfiable_conflict",
            {
                "variables": ["x"],
                "constraints": [
                    {"terms": [["x", 1]], "constant": -10, "op": ">="},
                    {"terms": [["x", 1]], "constant": -5, "op": "<="},
                ],
            },
            False,
        ),
    ]


def generate_random_scene(rng, idx):
    n_vars = rng.randint(3, 6)
    var_names = [f"v{i}" for i in range(n_vars)]
    constraints = []
    removable_ids = []

    for i, v in enumerate(var_names):
        constraints.append({"terms": [[v, 1.0]], "constant": 0.0, "op": ">=", "strength": "required"})
        constraints.append({"terms": [[v, 1.0]], "constant": -1000.0, "op": "<=", "strength": "required"})
        target = rng.randint(50, 950)
        weight = 1.0 + 0.13 * (i + 1)
        constraints.append({"terms": [[v, 1.0]], "constant": float(-target), "op": "==", "strength": weight})

    total = rng.randint(150 * n_vars, 600 * n_vars)
    constraints.append({
        "terms": [[v, 1.0] for v in var_names],
        "constant": float(-total),
        "op": "==",
        "strength": "required",
    })

    for j in range(rng.randint(2, 4)):
        a, b = rng.sample(var_names, 2)
        op = rng.choice(["<=", ">=", "=="])
        strength = rng.choice(["medium", "strong"])
        offset = float(rng.randint(-100, 100))
        cid = f"p{j}"
        removable_ids.append(cid)
        constraints.append({
            "id": cid,
            "terms": [[a, 1.0], [b, -1.0]],
            "constant": offset,
            "op": op,
            "strength": strength,
        })

    edit_var = rng.choice(var_names)
    edits = [{"variable": edit_var, "strength": "strong", "value": float(rng.randint(0, 1000))}]
    steps = [
        {"suggest": {edit_var: float(rng.randint(0, 1000))}},
        {"remove_constraints": [removable_ids[0]], "suggest": {edit_var: float(rng.randint(0, 1000))}},
        {"remove_edits": [edit_var]},
    ]

    return (
        f"random_seed_{idx}",
        {"variables": var_names, "constraints": constraints, "edits": edits, "steps": steps},
        True,
    )


def evaluate_objective(scene, vals, active_cn_ids, active_edits):
    cost = 0.0
    for idx, cn in enumerate(scene.get("constraints", [])):
        cid = cn.get("id")
        if cid is not None and cid not in active_cn_ids:
            continue
        s = resolve_strength(cn.get("strength", "required"))
        val = sum(float(c) * vals[v] for v, c in cn.get("terms", [])) + float(cn.get("constant", 0.0))
        op = cn["op"]
        if s >= kiwi.strength.required:
            if op in ("==", "=", "eq") and abs(val) > 1e-6:
                raise AssertionError(f"Required == violated by {val}: {cn}")
            if op in ("<=", "le") and val > 1e-6:
                raise AssertionError(f"Required <= violated by {val}: {cn}")
            if op in (">=", "ge") and val < -1e-6:
                raise AssertionError(f"Required >= violated by {val}: {cn}")
        else:
            if op in ("==", "=", "eq"):
                cost += s * abs(val)
            elif op in ("<=", "le"):
                cost += s * max(0.0, val)
            elif op in (">=", "ge"):
                cost += s * max(0.0, -val)
    for ed in scene.get("edits", []):
        v = ed["variable"]
        if v not in active_edits:
            continue
        cost += resolve_strength(ed.get("strength", "strong")) * abs(vals[v] - float(active_edits[v]))
    return cost


def main():
    env = os.environ.copy()
    moon_home = env.get("MOON_HOME", "")
    moon_exe = "moon"
    if moon_home:
        candidate = os.path.join(
            moon_home, "bin", "moon.exe" if os.name == "nt" else "moon"
        )
        if os.path.exists(candidate):
            moon_exe = candidate

    subprocess.run([moon_exe, "build", "cmd/moonkiwi"], env=env, check=True)

    rng = random.Random(20261213)
    fixed = fixed_scenes()
    random_cases = [generate_random_scene(rng, i) for i in range(44)]
    scenes = [(n, sc, sat, True) for (n, sc, sat) in fixed] + [
        (n, sc, sat, False) for (n, sc, sat) in random_cases
    ]

    max_var_err = 0.0
    max_obj_err = 0.0
    passed = 0
    total_evals = 0

    for name, scene, expect_sat, exact_vars in scenes:
        if not expect_sat:
            py_failed = False
            try:
                solve_with_kiwisolver(scene)
            except kiwi.UnsatisfiableConstraint:
                py_failed = True
            mk_out = solve_with_moonkiwi(scene, moon_exe, env)
            mk_failed = "error" in mk_out and "UnsatisfiableConstraint" in mk_out["error"]
            assert py_failed and mk_failed, f"{name}: expected both solvers to report UnsatisfiableConstraint"
            passed += 1
            continue

        py_res = solve_with_kiwisolver(scene)
        mk_res = solve_with_moonkiwi(scene, moon_exe, env)
        assert "error" not in mk_res, f"{name}: MoonKiwi failed unexpectedly: {mk_res}"

        active_cn_ids = {cn["id"] for cn in scene.get("constraints", []) if cn.get("id") is not None}
        active_edits = {ed["variable"]: ed.get("value", 0.0) for ed in scene.get("edits", [])}

        py_cost = evaluate_objective(scene, py_res["values"], active_cn_ids, active_edits)
        mk_cost = evaluate_objective(scene, mk_res["values"], active_cn_ids, active_edits)
        obj_err = abs(py_cost - mk_cost)
        max_obj_err = max(max_obj_err, obj_err)
        assert obj_err < 1e-5, f"{name} initial objective mismatch: py={py_cost}, mk={mk_cost}"

        for var in scene["variables"]:
            total_evals += 1
            if exact_vars:
                err = abs(py_res["values"][var] - mk_res["values"][var])
                max_var_err = max(max_var_err, err)
                assert err < 1e-7, (
                    f"{name} initial mismatch on {var}: py={py_res['values'][var]}, mk={mk_res['values'][var]}"
                )

        assert len(py_res["steps"]) == len(mk_res["steps"]), f"{name}: step count mismatch"
        for idx, (raw_step, ps, ms) in enumerate(zip(scene.get("steps", []), py_res["steps"], mk_res["steps"])):
            step = normalize_step(raw_step)
            for cid in step["remove_constraints"]:
                active_cn_ids.discard(cid)
            for ename in step["remove_edits"]:
                active_edits.pop(ename, None)
            active_edits.update(step["suggest"])

            py_sc = evaluate_objective(scene, ps, active_cn_ids, active_edits)
            mk_sc = evaluate_objective(scene, ms, active_cn_ids, active_edits)
            s_obj_err = abs(py_sc - mk_sc)
            max_obj_err = max(max_obj_err, s_obj_err)
            assert s_obj_err < 1e-5, f"{name} step[{idx}] objective mismatch: py={py_sc}, mk={mk_sc}"
            for var in scene["variables"]:
                total_evals += 1
                if exact_vars:
                    err = abs(ps[var] - ms[var])
                    max_var_err = max(max_var_err, err)
                    assert err < 1e-7, (
                        f"{name} step[{idx}] mismatch on {var}: py={ps[var]}, mk={ms[var]}"
                    )
        passed += 1

    print(
        f"ORACLE PASS: {passed}/{len(scenes)} scenes matched kiwisolver {kiwi.__version__} "
        f"({total_evals} variable evaluations, max_fixed_var_err={max_var_err:.3e}, max_obj_err={max_obj_err:.3e})"
    )


if __name__ == "__main__":
    main()
