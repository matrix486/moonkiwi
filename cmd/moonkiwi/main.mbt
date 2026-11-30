///|
fn print_usage() -> Unit {
  println("MoonKiwi CLI — Cassowary Incremental Linear Constraint Solver")
  println("Usage:")
  println(
    "  moonkiwi demo                 Run responsive 3-column IDE layout demo",
  )
  println(
    "  moonkiwi solve <json>         Solve a JSON constraint scene and emit JSON",
  )
  println(
    "  moonkiwi check <json>         Validate and verify satisfiability of a JSON scene",
  )
  println(
    "  moonkiwi bench [iterations]   Run incremental dual-simplex edit benchmark",
  )
}

///|
fn format_rect(r : @lib.Rect) -> String {
  "  \{r.name}: left=\{r.left}, top=\{r.top}, width=\{r.width}, height=\{r.height}"
}

///|
fn format_solver_error(e : @lib.SolverError) -> String {
  match e {
    @lib.SolverError::UnsatisfiableConstraint(m) =>
      "UnsatisfiableConstraint: \{m}"
    @lib.SolverError::DuplicateConstraint(m) => "DuplicateConstraint: \{m}"
    @lib.SolverError::UnknownConstraint(m) => "UnknownConstraint: \{m}"
    @lib.SolverError::DuplicateEditVariable(m) => "DuplicateEditVariable: \{m}"
    @lib.SolverError::UnknownEditVariable(m) => "UnknownEditVariable: \{m}"
    @lib.SolverError::BadRequiredStrength(m) => "BadRequiredStrength: \{m}"
    @lib.SolverError::InternalSolverError(m) => "InternalSolverError: \{m}"
  }
}

///|
fn run_demo() -> Unit {
  let ui = @lib.new_layout()
  try {
    let viewport = ui.add_box("viewport")
    let sidebar = ui.add_box("sidebar")
    let editor = ui.add_box("editor")
    let inspector = ui.add_box("inspector")

    ui.add_constraint(viewport.left().to_expr().eq(@lib.constant(0.0)))
    ui.add_constraint(viewport.top().to_expr().eq(@lib.constant(0.0)))
    ui.solver().add_edit_variable(viewport.width(), @lib.STRENGTH_STRONG)
    ui.solver().add_edit_variable(viewport.height(), @lib.STRENGTH_STRONG)

    ui.hstack(viewport, [sidebar, editor, inspector], gap=8.0, padding=10.0)
    ui.set_min_width(sidebar, 180.0)
    ui.set_width(sidebar, 240.0, strength=@lib.STRENGTH_MEDIUM)
    ui.set_min_width(editor, 400.0)
    ui.set_min_width(inspector, 200.0)
    ui.set_width(inspector, 260.0, strength=@lib.STRENGTH_WEAK)

    println("=== Desktop Viewport (1200 x 800) ===")
    ui.solver().suggest_value(viewport.width(), 1200.0)
    ui.solver().suggest_value(viewport.height(), 800.0)
    ui.solve()
    for r in ui.all_rects() {
      println(format_rect(r))
    }

    println("=== Compact Viewport (850 x 600) ===")
    ui.solver().suggest_value(viewport.width(), 850.0)
    ui.solver().suggest_value(viewport.height(), 600.0)
    ui.solve()
    for r in ui.all_rects() {
      println(format_rect(r))
    }
  } catch {
    e => println("Demo error: \{format_solver_error(e)}")
  }
}

///|
fn format_scene_error(e : @lib.SceneError) -> String {
  match e {
    @lib.SceneError::InvalidJson(m) => "InvalidJson: \{m}"
    @lib.SceneError::InvalidSchema(m) => "InvalidSchema: \{m}"
    @lib.SceneError::UnknownVariable(v) => "UnknownVariable: \{v}"
    @lib.SceneError::SolverFailure(m) => "SolverFailure: \{m}"
  }
}

///|
fn run_solve(json_text : String) -> Unit {
  try {
    let sol = @lib.solve_json(json_text)
    println(sol.to_json_string())
  } catch {
    e => println("{\"error\":\"\{format_scene_error(e)}\"}")
  }
}

///|
fn run_check(json_text : String) -> Unit {
  try {
    let sol = @lib.solve_json(json_text)
    println(
      "OK (variables=\{sol.variable_order.length()}, constraints=\{sol.constraint_count}, edits=\{sol.edit_count}, steps=\{sol.step_snapshots.length()})",
    )
  } catch {
    e => println("FAIL: \{format_scene_error(e)}")
  }
}

///|
fn parse_positive_int(s : String, fallback : Int32) -> Int32 {
  let mut acc = 0
  let mut has_digit = false
  for i = 0; i < s.length(); i = i + 1 {
    let ch = s[i]
    if ch >= '0' && ch <= '9' {
      has_digit = true
      acc = acc * 10 + (ch.to_int() - '0'.to_int())
    } else {
      return fallback
    }
  }
  if has_digit && acc > 0 {
    acc
  } else {
    fallback
  }
}

///|
fn run_bench(iterations : Int32) -> Unit {
  let ui = @lib.new_layout()
  try {
    let root = ui.add_box("root")
    let left_pane = ui.add_box("left")
    let mid_pane = ui.add_box("mid")
    let right_pane = ui.add_box("right")

    ui.pin_bounds(root, 0.0, 0.0, 1000.0, 600.0)
    ui.hstack(root, [left_pane, mid_pane, right_pane], gap=4.0, padding=8.0)
    ui.set_min_width(left_pane, 100.0)
    ui.set_min_width(mid_pane, 200.0)
    ui.set_min_width(right_pane, 100.0)
    ui.solver().add_edit_variable(left_pane.width(), @lib.STRENGTH_STRONG)
    ui.solver().add_edit_variable(right_pane.width(), @lib.STRENGTH_MEDIUM)

    let mut checksum = 0.0
    for i = 0; i < iterations; i = i + 1 {
      let lw = 100.0 + (i % 600).to_double()
      let rw = 100.0 + (i * 7 % 400).to_double()
      ui.solver().suggest_value(left_pane.width(), lw)
      ui.solver().suggest_value(right_pane.width(), rw)
      ui.solve()
      checksum = checksum + ui.rect(mid_pane).width
    }
    println(
      "Bench completed: iterations=\{iterations}, constraints=\{ui.solver().constraint_count()}, checksum=\{checksum}",
    )
  } catch {
    e => println("Bench error: \{format_solver_error(e)}")
  }
}

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    print_usage()
    return
  }
  match args[1] {
    "demo" => run_demo()
    "solve" =>
      if args.length() < 3 {
        println("Error: missing JSON scene argument.")
        print_usage()
      } else {
        run_solve(args[2])
      }
    "check" =>
      if args.length() < 3 {
        println("Error: missing JSON scene argument.")
        print_usage()
      } else {
        run_check(args[2])
      }
    "bench" => {
      let iters = if args.length() >= 3 {
        parse_positive_int(args[2], 1000)
      } else {
        1000
      }
      run_bench(iters)
    }
    _ => print_usage()
  }
}
