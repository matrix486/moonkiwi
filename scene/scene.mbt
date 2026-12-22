///|
/// Errors raised while parsing or executing a declarative AutoLayout JSON document.
#derive(Eq, Debug)
pub(all) suberror SceneError {
  InvalidJson(String)
  InvalidSchema(String)
  LayoutFailure(String)
}

///|
pub fn SceneError::message(self : SceneError) -> String {
  match self {
    InvalidJson(m) => "InvalidJson: \{m}"
    InvalidSchema(m) => "InvalidSchema: \{m}"
    LayoutFailure(m) => "LayoutFailure: \{m}"
  }
}

///|
/// Combined result of solving and diagnosing a declarative AutoLayout JSON document.
#derive(Debug)
pub struct SceneOutput {
  viewport_width : Double
  viewport_height : Double
  active_breakpoint : String?
  layout : @autolayout.LayoutResult?
  diagnostics : @diagnose.DiagnosticReport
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
fn parse_align_option(j : Json) -> @vfl.AlignOption raise SceneError {
  match parse_string(j, "align[]") {
    "top" | "AlignAllTop" => @vfl.AlignOption::AlignAllTop
    "bottom" | "AlignAllBottom" => @vfl.AlignOption::AlignAllBottom
    "left" | "AlignAllLeft" => @vfl.AlignOption::AlignAllLeft
    "right" | "AlignAllRight" => @vfl.AlignOption::AlignAllRight
    "centerX" | "AlignAllCenterX" => @vfl.AlignOption::AlignAllCenterX
    "centerY" | "AlignAllCenterY" => @vfl.AlignOption::AlignAllCenterY
    other => raise SceneError::InvalidSchema("Unknown align option: \{other}")
  }
}

///|
fn parse_options(
  obj : Map[String, Json],
) -> @vfl.CompileOptions raise SceneError {
  let sibling = match obj.get("sibling_spacing") {
    Some(v) => parse_number(v, "sibling_spacing")
    None => 8.0
  }
  let superview = match obj.get("superview_spacing") {
    Some(v) => parse_number(v, "superview_spacing")
    None => 20.0
  }
  let align : Array[@vfl.AlignOption] = []
  match obj.get("align") {
    Some(Json::Array(arr)) =>
      for item in arr {
        align.push(parse_align_option(item))
      }
    Some(_) => raise SceneError::InvalidSchema("'align' must be an array.")
    None => ()
  }
  @vfl.CompileOptions::new(
    sibling_spacing=sibling,
    superview_spacing=superview,
    align~,
  )
}

///|
fn parse_metrics(
  obj : Map[String, Json],
) -> Map[String, Double] raise SceneError {
  let out : Map[String, Double] = Map([])
  match obj.get("metrics") {
    Some(Json::Object(m)) =>
      for k, v in m {
        out.set(k, parse_number(v, "metrics.\{k}"))
      }
    Some(_) => raise SceneError::InvalidSchema("'metrics' must be an object.")
    None => ()
  }
  out
}

///|
fn parse_string_array(
  obj : Map[String, Json],
  field : String,
) -> Array[String] raise SceneError {
  let out : Array[String] = []
  match obj.get(field) {
    Some(Json::Array(arr)) =>
      for item in arr {
        out.push(parse_string(item, "\{field}[]"))
      }
    Some(_) =>
      raise SceneError::InvalidSchema("'\{field}' must be an array of strings.")
    None => ()
  }
  out
}

///|
/// Parses a declarative AutoLayout JSON string into `(AutoLayoutDocument, viewport_width, viewport_height)`.
pub fn parse_document(
  json_text : String,
) -> (@autolayout.AutoLayoutDocument, Double, Double) raise SceneError {
  let root = @json.parse(json_text) catch {
    e => raise SceneError::InvalidJson(e.to_string())
  }
  let obj = match root {
    Json::Object(m) => m
    _ => raise SceneError::InvalidSchema("Root must be a JSON object.")
  }

  let (vw, vh) = match obj.get("viewport") {
    Some(Json::Object(vp)) => {
      let w = match vp.get("width") {
        Some(v) => parse_number(v, "viewport.width")
        None => raise SceneError::InvalidSchema("Missing 'viewport.width'.")
      }
      let h = match vp.get("height") {
        Some(v) => parse_number(v, "viewport.height")
        None => raise SceneError::InvalidSchema("Missing 'viewport.height'.")
      }
      (w, h)
    }
    _ =>
      raise SceneError::InvalidSchema(
        "Missing required object 'viewport' with width and height.",
      )
  }

  let options = parse_options(obj)
  let doc = @autolayout.AutoLayoutDocument::new(options~)

  for k, v in parse_metrics(obj) {
    doc.set_metric(k, v)
  }

  match obj.get("views") {
    Some(Json::Array(arr)) =>
      for item in arr {
        match item {
          Json::String(name) => doc.add_view(name)
          Json::Object(vobj) => {
            let name = match vobj.get("name") {
              Some(v) => parse_string(v, "views[].name")
              None =>
                raise SceneError::InvalidSchema("View object missing 'name'.")
            }
            let iw = match vobj.get("intrinsic_width") {
              Some(v) => Some(parse_number(v, "views[].intrinsic_width"))
              None => None
            }
            let ih = match vobj.get("intrinsic_height") {
              Some(v) => Some(parse_number(v, "views[].intrinsic_height"))
              None => None
            }
            let hh = match vobj.get("hugging_h") {
              Some(v) => parse_number(v, "views[].hugging_h")
              None => @vfl.PRIORITY_LOW
            }
            let hv = match vobj.get("hugging_v") {
              Some(v) => parse_number(v, "views[].hugging_v")
              None => @vfl.PRIORITY_LOW
            }
            let ch = match vobj.get("compression_h") {
              Some(v) => parse_number(v, "views[].compression_h")
              None => @vfl.PRIORITY_HIGH
            }
            let cv = match vobj.get("compression_v") {
              Some(v) => parse_number(v, "views[].compression_v")
              None => @vfl.PRIORITY_HIGH
            }
            doc.add_view(
              name,
              intrinsic_width=iw,
              intrinsic_height=ih,
              hugging_h=hh,
              hugging_v=hv,
              compression_h=ch,
              compression_v=cv,
            )
          }
          _ =>
            raise SceneError::InvalidSchema(
              "Each entry in 'views' must be a string or object.",
            )
        }
      }
    Some(_) => raise SceneError::InvalidSchema("'views' must be an array.")
    None => ()
  }

  doc.add_vfl_rules(parse_string_array(obj, "vfl"))

  match obj.get("aspect_ratios") {
    Some(Json::Array(arr)) =>
      for idx = 0; idx < arr.length(); idx = idx + 1 {
        match arr[idx] {
          Json::Object(aobj) => {
            let view = match aobj.get("view") {
              Some(v) => parse_string(v, "aspect_ratios[].view")
              None =>
                raise SceneError::InvalidSchema(
                  "aspect_ratios[] missing 'view'.",
                )
            }
            let ratio = match aobj.get("ratio") {
              Some(v) => parse_number(v, "aspect_ratios[].ratio")
              None =>
                raise SceneError::InvalidSchema(
                  "aspect_ratios[] missing 'ratio'.",
                )
            }
            let priority = match aobj.get("priority") {
              Some(v) => parse_number(v, "aspect_ratios[].priority")
              None => @vfl.PRIORITY_REQUIRED
            }
            doc.add_aspect_ratio(
              "aspect[\{idx}].\{view}",
              view,
              ratio,
              priority~,
            )
          }
          _ =>
            raise SceneError::InvalidSchema(
              "Each entry in 'aspect_ratios' must be an object.",
            )
        }
      }
    Some(_) =>
      raise SceneError::InvalidSchema("'aspect_ratios' must be an array.")
    None => ()
  }

  match obj.get("breakpoints") {
    Some(Json::Array(arr)) =>
      for item in arr {
        let bp_obj = match item {
          Json::Object(m) => m
          _ =>
            raise SceneError::InvalidSchema(
              "Each entry in 'breakpoints' must be an object.",
            )
        }
        let name = match bp_obj.get("name") {
          Some(v) => parse_string(v, "breakpoints[].name")
          None => raise SceneError::InvalidSchema("Breakpoint missing 'name'.")
        }
        let min_w = match bp_obj.get("min_width") {
          Some(v) => Some(parse_number(v, "breakpoints[].min_width"))
          None => None
        }
        let max_w = match bp_obj.get("max_width") {
          Some(v) => Some(parse_number(v, "breakpoints[].max_width"))
          None => None
        }
        let bp_vfl = parse_string_array(bp_obj, "vfl")
        let bp_metrics = parse_metrics(bp_obj)
        let bp_opts = parse_options(bp_obj)
        doc.add_breakpoint(
          @autolayout.BreakpointRule::new(
            name,
            bp_vfl,
            min_width=min_w,
            max_width=max_w,
            metrics=bp_metrics,
            options=bp_opts,
          ),
        )
      }
    Some(_) =>
      raise SceneError::InvalidSchema("'breakpoints' must be an array.")
    None => ()
  }

  (doc, vw, vh)
}

///|
/// Parses, compiles, solves, and diagnoses a declarative AutoLayout JSON document.
pub fn run_json(json_text : String) -> SceneOutput raise SceneError {
  let (doc, vw, vh) = parse_document(json_text)
  let prog = doc.compile(vw, vh) catch {
    e => raise SceneError::LayoutFailure(e.message())
  }
  let diag = @diagnose.diagnose_program(prog) catch {
    e => raise SceneError::LayoutFailure(e.message())
  }
  let layout = if diag.conflict.is_satisfiable {
    let solved = @autolayout.solve_program(prog) catch {
      e => raise SceneError::LayoutFailure(e.message())
    }
    Some(solved)
  } else {
    None
  }
  {
    viewport_width: vw,
    viewport_height: vh,
    active_breakpoint: prog.active_breakpoint,
    layout,
    diagnostics: diag,
  }
}

///|
/// Serializes `SceneOutput` to structured JSON (rects, breakpoint, MUS conflicts, repairs, ambiguities).
pub fn SceneOutput::to_json(self : SceneOutput) -> Json {
  let root : Map[String, Json] = Map([])
  let vp : Map[String, Json] = Map([])
  vp.set("width", Json::number(self.viewport_width))
  vp.set("height", Json::number(self.viewport_height))
  root.set("viewport", Json::object(vp))
  match self.active_breakpoint {
    Some(bp) => root.set("active_breakpoint", Json::string(bp))
    None => root.set("active_breakpoint", Json::null())
  }
  root.set(
    "satisfiable",
    Json::boolean(self.diagnostics.conflict.is_satisfiable),
  )

  let rects_obj : Map[String, Json] = Map([])
  match self.layout {
    Some(res) =>
      for name in res.view_order {
        match res.rects.get(name) {
          Some(r) => {
            let ro : Map[String, Json] = Map([])
            ro.set("left", Json::number(r.left))
            ro.set("top", Json::number(r.top))
            ro.set("width", Json::number(r.width))
            ro.set("height", Json::number(r.height))
            rects_obj.set(name, Json::object(ro))
          }
          None => ()
        }
      }
    None => ()
  }
  root.set("rects", Json::object(rects_obj))

  let mus_arr : Array[Json] = []
  for cn in self.diagnostics.conflict.mus {
    let co : Map[String, Json] = Map([])
    co.set("id", Json::string(cn.id))
    co.set("source", Json::string(cn.source))
    match cn.span {
      Some(sp) => {
        let so : Map[String, Json] = Map([])
        so.set("start", Json::number(sp.start.to_double()))
        so.set("end", Json::number(sp.end.to_double()))
        co.set("span", Json::object(so))
      }
      None => co.set("span", Json::null())
    }
    mus_arr.push(Json::object(co))
  }
  root.set("conflicts_mus", Json::array(mus_arr))

  let rep_arr : Array[Json] = []
  for rep in self.diagnostics.conflict.repairs {
    let ro : Map[String, Json] = Map([])
    ro.set("constraint_id", Json::string(rep.constraint_id))
    ro.set("source", Json::string(rep.source))
    ro.set("action", Json::string(rep.action))
    ro.set("relaxed_violation", Json::number(rep.relaxed_violation))
    rep_arr.push(Json::object(ro))
  }
  root.set("repairs", Json::array(rep_arr))

  let amb_arr : Array[Json] = []
  for amb in self.diagnostics.ambiguities {
    let ao : Map[String, Json] = Map([])
    ao.set("view", Json::string(amb.view))
    ao.set("attr", Json::string(amb.attr.label()))
    ao.set("baseline", Json::number(amb.baseline))
    match amb.min_feasible {
      Some(v) => ao.set("min_feasible", Json::number(v))
      None => ao.set("min_feasible", Json::null())
    }
    match amb.max_feasible {
      Some(v) => ao.set("max_feasible", Json::number(v))
      None => ao.set("max_feasible", Json::null())
    }
    ao.set("unbounded_low", Json::boolean(amb.unbounded_low))
    ao.set("unbounded_high", Json::boolean(amb.unbounded_high))
    ao.set("interval", Json::string(amb.format_interval()))
    amb_arr.push(Json::object(ao))
  }
  root.set("ambiguities", Json::array(amb_arr))

  Json::object(root)
}

///|
pub fn SceneOutput::to_json_string(self : SceneOutput) -> String {
  self.to_json().stringify()
}

///|
/// Renders `SceneOutput` as an SVG wireframe (when satisfiable) or SVG conflict card (when unsatisfiable).
pub fn SceneOutput::to_svg(self : SceneOutput) -> String {
  match self.layout {
    Some(res) => @svg.render_layout_svg(res, diagnostics=Some(self.diagnostics))
    None => @svg.render_conflict_svg(self.diagnostics.conflict)
  }
}
