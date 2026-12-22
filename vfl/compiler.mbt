///|
fn axis_attrs(is_horizontal : Bool) -> (Attr, Attr, Attr) {
  if is_horizontal {
    (Attr::Left, Attr::Right, Attr::Width)
  } else {
    (Attr::Top, Attr::Bottom, Attr::Height)
  }
}

///|
fn emit_connection(
  out : Array[LayoutConstraint],
  rule_idx : Int32,
  raw : String,
  fallback_span : Span,
  lhs : VarRef,
  rhs : VarRef,
  conn : Connection,
  is_superview_edge : Bool,
  metrics : Map[String, Double],
  options : CompileOptions,
) -> Unit raise VflError {
  // Constraint form: rhs - lhs <op> spacing  =>  rhs - lhs - spacing <op> 0
  let make_id = fn(sub : Int32) -> String { "vfl[\{rule_idx}].c\{sub}" }
  match conn {
    Connection::Flush =>
      out.push({
        id: make_id(out.length()),
        source: "\{raw} (\{rhs.label()} == \{lhs.label()})",
        span: Some(fallback_span),
        terms: [{ ref_: rhs, coeff: 1.0, }, { ref_: lhs, coeff: -1.0, }],
        constant: 0.0,
        op: RelOp::Eq,
        priority: PRIORITY_REQUIRED,
      })
    Connection::Standard => {
      let sp = if is_superview_edge {
        options.superview_spacing
      } else {
        options.sibling_spacing
      }
      out.push({
        id: make_id(out.length()),
        source: "\{raw} (\{rhs.label()} - \{lhs.label()} == \{sp})",
        span: Some(fallback_span),
        terms: [{ ref_: rhs, coeff: 1.0, }, { ref_: lhs, coeff: -1.0, }],
        constant: -sp,
        op: RelOp::Eq,
        priority: PRIORITY_REQUIRED,
      })
    }
    Connection::Predicates(preds) =>
      for pred in preds {
        let sp = match pred.target {
          ValueRef::Number(v) => v
          ValueRef::Metric(mname) =>
            match metrics.get(mname) {
              Some(v) => v
              None =>
                raise VflError::UnknownMetric(
                  pred.span,
                  "unknown metric '\{mname}' in spacing predicate",
                )
            }
          ValueRef::ViewRef(vname, _) =>
            raise VflError::UnexpectedToken(
              pred.span,
              "view reference '\{vname}' is not allowed in spacing predicate",
            )
        }
        out.push({
          id: make_id(out.length()),
          source: "\{raw} (\{rhs.label()} - \{lhs.label()} \{rel_str(pred.op)} \{sp}@\{pred.priority})",
          span: Some(pred.span),
          terms: [{ ref_: rhs, coeff: 1.0, }, { ref_: lhs, coeff: -1.0, }],
          constant: -sp,
          op: pred.op,
          priority: pred.priority,
        })
      }
  }
}

///|
fn rel_str(op : RelOp) -> String {
  match op {
    RelOp::Eq => "=="
    RelOp::Le => "<="
    RelOp::Ge => ">="
  }
}

///|
fn compile_axis(
  rule : VflRule,
  rule_idx : Int32,
  is_horizontal : Bool,
  metrics : Map[String, Double],
  options : CompileOptions,
  views_seen : Map[String, Bool],
  views_out : Array[String],
  out : Array[LayoutConstraint],
) -> Unit raise VflError {
  let (lead_attr, trail_attr, size_attr) = axis_attrs(is_horizontal)

  for pair in rule.items {
    let (vc, _) = pair
    if !views_seen.contains(vc.name) {
      views_seen.set(vc.name, true)
      views_out.push(vc.name)
    }
  }

  // Leading superview anchor: `|` -> first view
  if rule.leading_superview && !rule.items.is_empty() {
    let first_vc = rule.items[0].0
    let conn = match rule.leading_conn {
      Some(c) => c
      None => Connection::Flush
    }
    emit_connection(
      out,
      rule_idx,
      rule.raw,
      first_vc.span,
      VarRef::Super(lead_attr),
      VarRef::View(first_vc.name, lead_attr),
      conn,
      true,
      metrics,
      options,
    )
  }

  // View predicates & sibling connections
  let n = rule.items.length()
  for i = 0; i < n; i = i + 1 {
    let (vc, maybe_conn) = rule.items[i]
    for pred in vc.predicates {
      let target_ref = VarRef::View(vc.name, size_attr)
      match pred.target {
        ValueRef::Number(v) =>
          out.push({
            id: "vfl[\{rule_idx}].c\{out.length()}",
            source: "\{rule.raw} (\{target_ref.label()} \{rel_str(pred.op)} \{v}@\{pred.priority})",
            span: Some(pred.span),
            terms: [{ ref_: target_ref, coeff: 1.0, }],
            constant: -v,
            op: pred.op,
            priority: pred.priority,
          })
        ValueRef::Metric(mname) =>
          match metrics.get(mname) {
            Some(v) =>
              out.push({
                id: "vfl[\{rule_idx}].c\{out.length()}",
                source: "\{rule.raw} (\{target_ref.label()} \{rel_str(pred.op)} \{mname}(\{v})@\{pred.priority})",
                span: Some(pred.span),
                terms: [{ ref_: target_ref, coeff: 1.0, }],
                constant: -v,
                op: pred.op,
                priority: pred.priority,
              })
            None =>
              raise VflError::UnknownMetric(
                pred.span,
                "unknown metric '\{mname}'",
              )
          }
        ValueRef::ViewRef(ref_name, mult) =>
          if mult == 1.0 && metrics.contains(ref_name) {
            let v = metrics.get(ref_name).unwrap()
            out.push({
              id: "vfl[\{rule_idx}].c\{out.length()}",
              source: "\{rule.raw} (\{target_ref.label()} \{rel_str(pred.op)} \{ref_name}(\{v})@\{pred.priority})",
              span: Some(pred.span),
              terms: [{ ref_: target_ref, coeff: 1.0, }],
              constant: -v,
              op: pred.op,
              priority: pred.priority,
            })
          } else if ref_name == "super" || ref_name == "superview" {
            let sup_ref = VarRef::Super(size_attr)
            out.push({
              id: "vfl[\{rule_idx}].c\{out.length()}",
              source: "\{rule.raw} (\{target_ref.label()} \{rel_str(pred.op)} \{sup_ref.label()}*\{mult}@\{pred.priority})",
              span: Some(pred.span),
              terms: [
                { ref_: target_ref, coeff: 1.0, },
                { ref_: sup_ref, coeff: -mult, },
              ],
              constant: 0.0,
              op: pred.op,
              priority: pred.priority,
            })
          } else {
            if !views_seen.contains(ref_name) {
              views_seen.set(ref_name, true)
              views_out.push(ref_name)
            }
            let other_ref = VarRef::View(ref_name, size_attr)
            out.push({
              id: "vfl[\{rule_idx}].c\{out.length()}",
              source: "\{rule.raw} (\{target_ref.label()} \{rel_str(pred.op)} \{other_ref.label()}*\{mult}@\{pred.priority})",
              span: Some(pred.span),
              terms: [
                { ref_: target_ref, coeff: 1.0, },
                { ref_: other_ref, coeff: -mult, },
              ],
              constant: 0.0,
              op: pred.op,
              priority: pred.priority,
            })
          }
      }
    }

    // Connection to next view or trailing superview
    if i + 1 < n {
      let next_vc = rule.items[i + 1].0
      let conn = match maybe_conn {
        Some(c) => c
        None => Connection::Flush
      }
      let span : Span = { start: vc.span.end, end: next_vc.span.start, }
      emit_connection(
        out,
        rule_idx,
        rule.raw,
        span,
        VarRef::View(vc.name, trail_attr),
        VarRef::View(next_vc.name, lead_attr),
        conn,
        false,
        metrics,
        options,
      )
    } else if rule.trailing_superview {
      let conn = match maybe_conn {
        Some(c) => c
        None => Connection::Flush
      }
      let span : Span = { start: vc.span.end, end: rule.raw.length(), }
      emit_connection(
        out,
        rule_idx,
        rule.raw,
        span,
        VarRef::View(vc.name, trail_attr),
        VarRef::Super(trail_attr),
        conn,
        true,
        metrics,
        options,
      )
    }
  }

  // Cross-axis alignment options across all views in this rule
  if n >= 2 {
    let anchor_view = rule.items[0].0.name
    for opt in options.align {
      let attr = match opt {
        AlignOption::AlignAllTop => Attr::Top
        AlignOption::AlignAllBottom => Attr::Bottom
        AlignOption::AlignAllLeft => Attr::Left
        AlignOption::AlignAllRight => Attr::Right
        AlignOption::AlignAllCenterX => Attr::CenterX
        AlignOption::AlignAllCenterY => Attr::CenterY
      }
      for i = 1; i < n; i = i + 1 {
        let vc = rule.items[i].0
        let a = VarRef::View(anchor_view, attr)
        let b = VarRef::View(vc.name, attr)
        out.push({
          id: "vfl[\{rule_idx}].align\{out.length()}",
          source: "\{rule.raw} (\{b.label()} == \{a.label()})",
          span: Some(vc.span),
          terms: [{ ref_: b, coeff: 1.0, }, { ref_: a, coeff: -1.0, }],
          constant: 0.0,
          op: RelOp::Eq,
          priority: PRIORITY_REQUIRED,
        })
      }
    }
  }
}

///|
/// Compiles a list of VFL format strings with optional `metrics` and `CompileOptions`
/// into symbolic `LayoutConstraint` IR with full provenance labels.
pub fn compile_vfl(
  rules : Array[String],
  metrics~ : Map[String, Double] = Map([]),
  options~ : CompileOptions = CompileOptions::default(),
) -> CompiledVfl raise VflError {
  let views_seen : Map[String, Bool] = Map([])
  let views_out : Array[String] = []
  let out : Array[LayoutConstraint] = []

  for idx = 0; idx < rules.length(); idx = idx + 1 {
    let parsed = parse_vfl(rules[idx])
    match parsed.orientation {
      Orientation::Horizontal =>
        compile_axis(
          parsed, idx, true, metrics, options, views_seen, views_out, out,
        )
      Orientation::Vertical =>
        compile_axis(
          parsed, idx, false, metrics, options, views_seen, views_out, out,
        )
      Orientation::Both => {
        compile_axis(
          parsed, idx, true, metrics, options, views_seen, views_out, out,
        )
        compile_axis(
          parsed, idx, false, metrics, options, views_seen, views_out, out,
        )
      }
    }
  }

  { views: views_out, constraints: out, }
}
