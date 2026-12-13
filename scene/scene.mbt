///|
/// Errors raised while parsing or solving a JSON constraint scene.
#derive(Eq, Debug)
pub(all) suberror SceneError {
  InvalidJson(String)
  InvalidSchema(String)
  UnknownVariable(String)
  SolverFailure(String)
}

///|
/// A parsed constraint term `(variable_name, coefficient)`.
#derive(Eq, Debug)
pub struct TermSpec {
  variable : String
  coefficient : Double
}

///|
/// A parsed linear constraint `sum(coeff * var) + constant <op> 0`.
#derive(Eq, Debug)
pub struct ConstraintSpec {
  id : String?
  terms : Array[TermSpec]
  constant : Double
  relation : @core.Relation
  strength : Double
}

///|
/// A parsed edit variable registration with optional initial suggested value.
#derive(Eq, Debug)
pub struct EditSpec {
  variable : String
  strength : Double
  value : Double?
}

///|
/// An incremental step supporting value suggestions and dynamic removals.
#derive(Eq, Debug)
pub struct StepSpec {
  suggestions : Array[(String, Double)]
  remove_constraints : Array[String]
  remove_edits : Array[String]
}

///|
/// Complete declarative constraint scene loaded from JSON.
#derive(Debug)
pub struct SceneSpec {
  variables : Array[String]
  constraints : Array[ConstraintSpec]
  edits : Array[EditSpec]
  steps : Array[StepSpec]
}

///|
/// Solved output of a `SceneSpec`, including initial values and per-step snapshots.
#derive(Debug)
pub struct SceneSolution {
  variable_order : Array[String]
  values : Map[String, Double]
  step_snapshots : Array[Map[String, Double]]
  constraint_count : Int32
  edit_count : Int32
}

///|
fn parse_strength(j : Json) -> Double raise SceneError {
  match j {
    Json::Number(n, ..) => @core.strength_clip(n)
    Json::String(s) =>
      match s {
        "required" | "REQUIRED" => @core.STRENGTH_REQUIRED
        "strong" | "STRONG" => @core.STRENGTH_STRONG
        "medium" | "MEDIUM" => @core.STRENGTH_MEDIUM
        "weak" | "WEAK" => @core.STRENGTH_WEAK
        _ => raise SceneError::InvalidSchema("Unknown strength name: \{s}")
      }
    _ =>
      raise SceneError::InvalidSchema(
        "Constraint strength must be a string or number.",
      )
  }
}

///|
fn parse_relation(j : Json) -> @core.Relation raise SceneError {
  match j {
    Json::String("==") | Json::String("=") | Json::String("eq") =>
      @core.Relation::Eq
    Json::String("<=") | Json::String("le") => @core.Relation::Le
    Json::String(">=") | Json::String("ge") => @core.Relation::Ge
    _ =>
      raise SceneError::InvalidSchema(
        "Relation op must be one of '==', '<=', '>='.",
      )
  }
}

///|
fn parse_number(j : Json, field : String) -> Double raise SceneError {
  match j {
    Json::Number(n, ..) => n
    _ => raise SceneError::InvalidSchema("Field '\{field}' must be a number.")
  }
}

///|
fn parse_string(j : Json, field : String) -> String raise SceneError {
  match j {
    Json::String(s) => s
    _ => raise SceneError::InvalidSchema("Field '\{field}' must be a string.")
  }
}

///|
/// Parses a JSON string into a `SceneSpec`.
pub fn parse_scene(json_text : String) -> SceneSpec raise SceneError {
  let root = @json.parse(json_text) catch {
    e => raise SceneError::InvalidJson(e.to_string())
  }
  let obj = match root {
    Json::Object(m) => m
    _ => raise SceneError::InvalidSchema("Scene root must be a JSON object.")
  }

  let variables : Array[String] = []
  match obj.get("variables") {
    Some(Json::Array(arr)) =>
      for item in arr {
        variables.push(parse_string(item, "variables[]"))
      }
    Some(_) =>
      raise SceneError::InvalidSchema(
        "'variables' must be an array of strings.",
      )
    None =>
      raise SceneError::InvalidSchema("Missing required field 'variables'.")
  }

  let constraints : Array[ConstraintSpec] = []
  match obj.get("constraints") {
    Some(Json::Array(arr)) =>
      for item in arr {
        let cobj = match item {
          Json::Object(m) => m
          _ =>
            raise SceneError::InvalidSchema(
              "Each constraint entry must be an object.",
            )
        }
        let terms : Array[TermSpec] = []
        match cobj.get("terms") {
          Some(Json::Array(tarr)) =>
            for t in tarr {
              match t {
                Json::Array(pair) =>
                  if pair.length() != 2 {
                    raise SceneError::InvalidSchema(
                      "Term tuple must have length 2: [var, coeff].",
                    )
                  } else {
                    terms.push({
                      variable: parse_string(pair[0], "term[0]"),
                      coefficient: parse_number(pair[1], "term[1]"),
                    })
                  }
                _ =>
                  raise SceneError::InvalidSchema(
                    "Each term must be a 2-element array [var, coeff].",
                  )
              }
            }
          Some(_) =>
            raise SceneError::InvalidSchema("'terms' must be an array.")
          None => ()
        }
        let id = match cobj.get("id") {
          Some(v) => Some(parse_string(v, "constraint.id"))
          None => None
        }
        let constant = match cobj.get("constant") {
          Some(c) => parse_number(c, "constant")
          None => 0.0
        }
        let relation = match cobj.get("op") {
          Some(op) => parse_relation(op)
          None =>
            raise SceneError::InvalidSchema("Constraint missing required 'op'.")
        }
        let strength = match cobj.get("strength") {
          Some(st) => parse_strength(st)
          None => @core.STRENGTH_REQUIRED
        }
        constraints.push({ id, terms, constant, relation, strength, })
      }
    Some(_) =>
      raise SceneError::InvalidSchema("'constraints' must be an array.")
    None => ()
  }

  let edits : Array[EditSpec] = []
  match obj.get("edits") {
    Some(Json::Array(arr)) =>
      for item in arr {
        let eobj = match item {
          Json::Object(m) => m
          _ =>
            raise SceneError::InvalidSchema(
              "Each edit entry must be an object.",
            )
        }
        let variable = match eobj.get("variable") {
          Some(v) => parse_string(v, "edit.variable")
          None =>
            raise SceneError::InvalidSchema("Edit missing 'variable' field.")
        }
        let strength = match eobj.get("strength") {
          Some(st) => parse_strength(st)
          None => @core.STRENGTH_STRONG
        }
        let value = match eobj.get("value") {
          Some(v) => Some(parse_number(v, "edit.value"))
          None => None
        }
        edits.push({ variable, strength, value, })
      }
    Some(_) => raise SceneError::InvalidSchema("'edits' must be an array.")
    None => ()
  }

  let steps : Array[StepSpec] = []
  match obj.get("steps") {
    Some(Json::Array(arr)) =>
      for item in arr {
        let sobj = match item {
          Json::Object(m) => m
          _ =>
            raise SceneError::InvalidSchema(
              "Each step entry must be a JSON object.",
            )
        }
        let suggestions : Array[(String, Double)] = []
        let remove_constraints : Array[String] = []
        let remove_edits : Array[String] = []
        let is_structured = sobj.contains("suggest") ||
          sobj.contains("remove_constraints") ||
          sobj.contains("remove_edits")
        if is_structured {
          match sobj.get("remove_constraints") {
            Some(Json::Array(rarr)) =>
              for ritem in rarr {
                remove_constraints.push(
                  parse_string(ritem, "step.remove_constraints[]"),
                )
              }
            Some(_) =>
              raise SceneError::InvalidSchema(
                "'step.remove_constraints' must be an array of strings.",
              )
            None => ()
          }
          match sobj.get("remove_edits") {
            Some(Json::Array(earr)) =>
              for eitem in earr {
                remove_edits.push(parse_string(eitem, "step.remove_edits[]"))
              }
            Some(_) =>
              raise SceneError::InvalidSchema(
                "'step.remove_edits' must be an array of strings.",
              )
            None => ()
          }
          match sobj.get("suggest") {
            Some(Json::Object(smap)) =>
              for k, v in smap {
                suggestions.push((k, parse_number(v, "step.suggest.\{k}")))
              }
            Some(_) =>
              raise SceneError::InvalidSchema(
                "'step.suggest' must be an object mapping var -> number.",
              )
            None => ()
          }
        } else {
          for k, v in sobj {
            suggestions.push((k, parse_number(v, "step.\{k}")))
          }
        }
        steps.push({ suggestions, remove_constraints, remove_edits, })
      }
    Some(_) => raise SceneError::InvalidSchema("'steps' must be an array.")
    None => ()
  }

  { variables, constraints, edits, steps, }
}

///|
fn snapshot_values(
  solver : @solver.Solver,
  var_order : Array[String],
  var_map : Map[String, @core.Variable],
) -> Map[String, Double] {
  solver.update_variables()
  let out : Map[String, Double] = Map([])
  for name in var_order {
    match var_map.get(name) {
      Some(v) => out.set(name, solver.value(v))
      None => ()
    }
  }
  out
}

///|
fn format_solver_error(e : @core.SolverError) -> String {
  match e {
    @core.SolverError::UnsatisfiableConstraint(msg) =>
      "UnsatisfiableConstraint: \{msg}"
    @core.SolverError::DuplicateConstraint(msg) => "DuplicateConstraint: \{msg}"
    @core.SolverError::UnknownConstraint(msg) => "UnknownConstraint: \{msg}"
    @core.SolverError::DuplicateEditVariable(msg) =>
      "DuplicateEditVariable: \{msg}"
    @core.SolverError::UnknownEditVariable(msg) => "UnknownEditVariable: \{msg}"
    @core.SolverError::BadRequiredStrength(msg) => "BadRequiredStrength: \{msg}"
    @core.SolverError::InternalSolverError(msg) => "InternalSolverError: \{msg}"
  }
}

///|
/// Solves a parsed `SceneSpec` using the Cassowary solver.
pub fn solve_scene(spec : SceneSpec) -> SceneSolution raise SceneError {
  let solver = @solver.Solver::new()
  let var_map : Map[String, @core.Variable] = Map([])
  for name in spec.variables {
    if !var_map.contains(name) {
      var_map.set(name, @core.Variable::new(name~))
    }
  }

  let cn_by_id : Map[String, @core.Constraint] = Map([])
  for cn_spec in spec.constraints {
    let terms : Array[@core.Term] = Array(capacity=cn_spec.terms.length())
    for t in cn_spec.terms {
      match var_map.get(t.variable) {
        Some(v) => terms.push(@core.Term::new(v, coefficient=t.coefficient))
        None => raise SceneError::UnknownVariable(t.variable)
      }
    }
    let expr = @core.Expression::new(terms, constant=cn_spec.constant)
    let cn = @core.Constraint::new(
      expr,
      cn_spec.relation,
      strength=cn_spec.strength,
    )
    solver.add_constraint(cn) catch {
      e => raise SceneError::SolverFailure(format_solver_error(e))
    }
    match cn_spec.id {
      Some(cid) => cn_by_id.set(cid, cn)
      None => ()
    }
  }

  for edit in spec.edits {
    let v = match var_map.get(edit.variable) {
      Some(v) => v
      None => raise SceneError::UnknownVariable(edit.variable)
    }
    solver.add_edit_variable(v, edit.strength) catch {
      e => raise SceneError::SolverFailure(format_solver_error(e))
    }
    match edit.value {
      Some(val) =>
        solver.suggest_value(v, val) catch {
          e => raise SceneError::SolverFailure(format_solver_error(e))
        }
      None => ()
    }
  }

  let initial = snapshot_values(solver, spec.variables, var_map)
  let step_snapshots : Array[Map[String, Double]] = []

  for step in spec.steps {
    for cid in step.remove_constraints {
      match cn_by_id.get(cid) {
        Some(cn) =>
          solver.remove_constraint(cn) catch {
            e => raise SceneError::SolverFailure(format_solver_error(e))
          }
        None => raise SceneError::InvalidSchema("Unknown constraint id: \{cid}")
      }
    }
    for ename in step.remove_edits {
      let v = match var_map.get(ename) {
        Some(v) => v
        None => raise SceneError::UnknownVariable(ename)
      }
      solver.remove_edit_variable(v) catch {
        e => raise SceneError::SolverFailure(format_solver_error(e))
      }
    }
    for pair in step.suggestions {
      let (name, val) = pair
      let v = match var_map.get(name) {
        Some(v) => v
        None => raise SceneError::UnknownVariable(name)
      }
      solver.suggest_value(v, val) catch {
        e => raise SceneError::SolverFailure(format_solver_error(e))
      }
    }
    step_snapshots.push(snapshot_values(solver, spec.variables, var_map))
  }

  {
    variable_order: spec.variables,
    values: initial,
    step_snapshots,
    constraint_count: solver.constraint_count(),
    edit_count: solver.edit_variable_count(),
  }
}

///|
/// Parses and solves a JSON constraint scene in one call.
pub fn solve_json(json_text : String) -> SceneSolution raise SceneError {
  let spec = parse_scene(json_text)
  solve_scene(spec)
}

///|
fn map_to_json(order : Array[String], values : Map[String, Double]) -> Json {
  let obj : Map[String, Json] = Map([])
  for name in order {
    match values.get(name) {
      Some(v) => obj.set(name, Json::number(v))
      None => ()
    }
  }
  Json::object(obj)
}

///|
/// Serializes a `SceneSolution` to a JSON string.
pub fn SceneSolution::to_json(self : SceneSolution) -> Json {
  let root : Map[String, Json] = Map([])
  root.set("values", map_to_json(self.variable_order, self.values))
  let steps_arr : Array[Json] = Array(capacity=self.step_snapshots.length())
  for snap in self.step_snapshots {
    steps_arr.push(map_to_json(self.variable_order, snap))
  }
  root.set("steps", Json::array(steps_arr))
  root.set("constraint_count", Json::number(self.constraint_count.to_double()))
  root.set("edit_count", Json::number(self.edit_count.to_double()))
  Json::object(root)
}

///|
pub fn SceneSolution::to_json_string(self : SceneSolution) -> String {
  self.to_json().stringify()
}
