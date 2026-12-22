///|
fn print_usage() -> Unit {
  println(
    "MoonKiwi CLI — AutoLayout VFL Compiler, Responsive Layout & MUS/Ambiguity Diagnostics",
  )
  println("Usage:")
  println(
    "  moonkiwi demo                               Run responsive VFL, hugging, MUS & ambiguity demo",
  )
  println(
    "  moonkiwi vfl <width> <height> <rule...>     Compile, solve, and diagnose VFL rules",
  )
  println(
    "  moonkiwi solve-json <json>                  Solve and diagnose a JSON AutoLayout spec",
  )
  println(
    "  moonkiwi svg-json <json>                    Render a JSON AutoLayout spec to SVG wireframe",
  )
}

///|
fn parse_double_simple(s : String, fallback : Double) -> Double {
  let mut int_part = 0.0
  let mut frac_part = 0.0
  let mut frac_div = 1.0
  let mut seen_dot = false
  let mut has_digit = false
  for i = 0; i < s.length(); i = i + 1 {
    let ch = s[i]
    if ch == '.'.to_int().to_uint16() {
      if seen_dot {
        return fallback
      }
      seen_dot = true
    } else if ch >= '0'.to_int().to_uint16() && ch <= '9'.to_int().to_uint16() {
      has_digit = true
      let d = (ch.to_int() - '0'.to_int()).to_double()
      if seen_dot {
        frac_div = frac_div * 10.0
        frac_part = frac_part + d / frac_div
      } else {
        int_part = int_part * 10.0 + d
      }
    } else {
      return fallback
    }
  }
  if has_digit {
    int_part + frac_part
  } else {
    fallback
  }
}

///|
fn run_demo() -> Unit {
  let doc = @lib.new_document()
  doc.add_breakpoint(
    @lib.BreakpointRule::new(
      "mobile",
      [
        "H:|-12-[nav]-12-|", "H:|-12-[editor]-12-|", "V:|-12-[nav(56)]-12-[editor]-12-|",
      ],
      max_width=Some(640.0),
    ),
  )
  doc.add_breakpoint(
    @lib.BreakpointRule::new(
      "desktop",
      [
        "H:|-16-[nav(>=180,==240@750)]-12-[editor(>=400)]-16-|", "V:|-16-[nav]-16-|",
        "V:|-16-[editor]-16-|",
      ],
      min_width=Some(641.0),
    ),
  )

  try {
    println("=== 1. Responsive Breakpoint Layout (Desktop 1000x600) ===")
    let desk = doc.solve(1000.0, 600.0)
    for name in desk.view_order {
      match desk.rect(name) {
        Some(r) =>
          println("  \{r.name}: (\{r.left}, \{r.top}) \{r.width}x\{r.height}")
        None => ()
      }
    }

    println("=== 2. Responsive Breakpoint Layout (Mobile 420x700) ===")
    let mob = doc.solve(420.0, 700.0)
    for name in mob.view_order {
      match mob.rect(name) {
        Some(r) =>
          println("  \{r.name}: (\{r.left}, \{r.top}) \{r.width}x\{r.height}")
        None => ()
      }
    }

    println("=== 3. MUS Conflict Isolation Demo (Viewport 300x120) ===")
    let bad = @lib.new_document()
    bad.add_vfl("H:|-10-[left(>=200)]-10-[right(>=200)]-10-|")
    bad.add_vfl("V:|-10-[left(40)]")
    let rep = @lib.diagnose_document(bad, 300.0, 120.0)
    println(
      "  MUS size: \{rep.conflict.mus.length()} minimal conflicting rules",
    )
    for cn in rep.conflict.mus {
      println("    - [\{cn.id}] \{cn.source}")
    }
    if !rep.conflict.repairs.is_empty() {
      let top = rep.conflict.repairs[0]
      println(
        "  Top repair: \{top.constraint_id} (relaxed violation=\{top.relaxed_violation})",
      )
    }

    println("=== 4. Ambiguity Detection Demo (Viewport 500x300) ===")
    let amb_doc = @lib.new_document()
    amb_doc.add_vfl("H:|-(>=40)-[card(120)]-(>=40)-|")
    amb_doc.add_vfl("V:|-60-[card(80)]")
    let amb_rep = @lib.diagnose_document(amb_doc, 500.0, 300.0)
    for a in amb_rep.ambiguities {
      println(
        "  Ambiguous \{a.view}.\{a.attr.label()}: feasible range \{a.format_interval()}",
      )
    }
  } catch {
    e => println("Demo error: \{e.message()}")
  }
}

///|
fn run_vfl_cli(args : Array[String]) -> Unit {
  if args.length() < 5 {
    println("Error: expected <width> <height> <rule1> [rule2 ...]")
    print_usage()
    return
  }
  let w = parse_double_simple(args[2], 800.0)
  let h = parse_double_simple(args[3], 600.0)
  let doc = @lib.new_document()
  for i = 4; i < args.length(); i = i + 1 {
    doc.add_vfl(args[i])
  }
  try {
    let prog = doc.compile(w, h)
    let diag = @lib.diagnose_program(prog)
    if !diag.conflict.is_satisfiable {
      println("UNSATISFIABLE (MUS size=\{diag.conflict.mus.length()}):")
      for cn in diag.conflict.mus {
        println("  - [\{cn.id}] \{cn.source}")
      }
      return
    }
    let res = @lib.solve_program(prog)
    for name in res.view_order {
      match res.rect(name) {
        Some(r) =>
          println(
            "  \{r.name}: left=\{r.left}, top=\{r.top}, width=\{r.width}, height=\{r.height}",
          )
        None => ()
      }
    }
    for amb in diag.ambiguities {
      println(
        "  WARNING ambiguous \{amb.view}.\{amb.attr.label()} in \{amb.format_interval()}",
      )
    }
  } catch {
    e => println("FAIL: \{e.message()}")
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
    "vfl" => run_vfl_cli(args)
    "solve-json" =>
      if args.length() < 3 {
        println("{\"error\":\"missing JSON argument\"}")
      } else {
        try {
          let out = @lib.run_json(args[2])
          println(out.to_json_string())
        } catch {
          e => {
            let err_obj : Map[String, Json] = Map([
              ("error", Json::string(e.message())),
            ])
            println(Json::object(err_obj).stringify())
          }
        }
      }
    "svg-json" =>
      if args.length() < 3 {
        println("Error: missing JSON argument")
      } else {
        try {
          let out = @lib.run_json(args[2])
          println(out.to_svg())
        } catch {
          e => println("Error: \{e.message()}")
        }
      }
    _ => print_usage()
  }
}
