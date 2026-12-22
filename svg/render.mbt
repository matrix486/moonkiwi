///|
fn escape_xml(s : String) -> String {
  let buf = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let ch = s[i]
    if ch == '&'.to_int().to_uint16() {
      buf.write_string("&amp;")
    } else if ch == '<'.to_int().to_uint16() {
      buf.write_string("&lt;")
    } else if ch == '>'.to_int().to_uint16() {
      buf.write_string("&gt;")
    } else if ch == '"'.to_int().to_uint16() {
      buf.write_string("&quot;")
    } else {
      buf.write_char(Int32::unsafe_to_char(ch.to_int()))
    }
  }
  buf.to_string()
}

///|
fn palette_fill(idx : Int32) -> String {
  match idx % 6 {
    0 => "#dbeafe"
    1 => "#dcfce7"
    2 => "#fef3c7"
    3 => "#f3e8ff"
    4 => "#fce7f3"
    _ => "#e0f2fe"
  }
}

///|
fn palette_stroke(idx : Int32) -> String {
  match idx % 6 {
    0 => "#2563eb"
    1 => "#16a34a"
    2 => "#d97706"
    3 => "#9333ea"
    4 => "#db2777"
    _ => "#0284c7"
  }
}

///|
fn fmt1(v : Double) -> String {
  let rounded = (v * 10.0).round() / 10.0
  rounded.to_string()
}

///|
/// Renders a solved `LayoutResult` (with optional `DiagnosticReport` highlighting ambiguous views)
/// into a self-contained SVG wireframe document.
pub fn render_layout_svg(
  result : @autolayout.LayoutResult,
  diagnostics~ : @diagnose.DiagnosticReport? = None,
  title~ : String = "MoonKiwi AutoLayout Wireframe",
) -> String {
  let amb_notes : Map[String, Array[String]] = Map([])
  match diagnostics {
    Some(rep) =>
      for amb in rep.ambiguities {
        let note = "\{amb.attr.label()} in \{amb.format_interval()}"
        match amb_notes.get(amb.view) {
          Some(arr) => arr.push(note)
          None => amb_notes.set(amb.view, [note])
        }
      }
    None => ()
  }

  let pad = 24.0
  let header_h = 34.0
  let total_w = result.viewport_width + pad * 2.0
  let total_h = result.viewport_height + pad * 2.0 + header_h
  let buf = StringBuilder()

  buf.write_string(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\{fmt1(total_w)}\" height=\"\{fmt1(total_h)}\" viewBox=\"0 0 \{fmt1(total_w)} \{fmt1(total_h)}\">\n",
  )
  buf.write_string(
    "  <rect width=\"100%\" height=\"100%\" fill=\"#f8fafc\"/>\n",
  )

  let bp_tag = match result.active_breakpoint {
    Some(bp) => " [breakpoint: \{bp}]"
    None => ""
  }
  buf.write_string(
    "  <text x=\"\{fmt1(pad)}\" y=\"24\" font-family=\"monospace\" font-size=\"13\" font-weight=\"bold\" fill=\"#0f172a\">\{escape_xml(title)} (\{fmt1(result.viewport_width)}x\{fmt1(result.viewport_height)}\{escape_xml(bp_tag)})</text>\n",
  )

  // Superview container frame
  buf.write_string(
    "  <g transform=\"translate(\{fmt1(pad)}, \{fmt1(header_h + 8.0)})\">\n",
  )
  buf.write_string(
    "    <rect x=\"0\" y=\"0\" width=\"\{fmt1(result.viewport_width)}\" height=\"\{fmt1(result.viewport_height)}\" fill=\"#ffffff\" stroke=\"#334155\" stroke-width=\"1.5\"/>\n",
  )

  for idx = 0; idx < result.view_order.length(); idx = idx + 1 {
    let name = result.view_order[idx]
    match result.rects.get(name) {
      Some(r) => {
        let is_amb = amb_notes.contains(name)
        let fill = if is_amb { "#fff7ed" } else { palette_fill(idx) }
        let stroke = if is_amb { "#ea580c" } else { palette_stroke(idx) }
        let dash = if is_amb { " stroke-dasharray=\"6,4\"" } else { "" }
        match amb_notes.get(name) {
          Some(notes) => {
            let summary = notes.join("; ")
            buf.write_string(
              "    <rect x=\"\{fmt1(r.left)}\" y=\"\{fmt1(r.top)}\" width=\"\{fmt1(r.width)}\" height=\"\{fmt1(r.height)}\" fill=\"\{fill}\" stroke=\"\{stroke}\" stroke-width=\"1.5\"\{dash} rx=\"4\"><title>\{escape_xml(summary)}</title></rect>\n",
            )
          }
          None =>
            buf.write_string(
              "    <rect x=\"\{fmt1(r.left)}\" y=\"\{fmt1(r.top)}\" width=\"\{fmt1(r.width)}\" height=\"\{fmt1(r.height)}\" fill=\"\{fill}\" stroke=\"\{stroke}\" stroke-width=\"1.5\"\{dash} rx=\"4\"/>\n",
            )
        }
        let cx = r.left + r.width * 0.5
        let cy = r.top + r.height * 0.5
        let badge = if is_amb { " [AMBIGUOUS]" } else { "" }
        buf.write_string(
          "    <text x=\"\{fmt1(cx)}\" y=\"\{fmt1(cy - 4.0)}\" text-anchor=\"middle\" font-family=\"monospace\" font-size=\"12\" font-weight=\"bold\" fill=\"#0f172a\">\{escape_xml(name)}\{badge}</text>\n",
        )
        buf.write_string(
          "    <text x=\"\{fmt1(cx)}\" y=\"\{fmt1(cy + 12.0)}\" text-anchor=\"middle\" font-family=\"monospace\" font-size=\"10\" fill=\"#475569\">(\{fmt1(r.left)},\{fmt1(r.top)}) \{fmt1(r.width)}x\{fmt1(r.height)}</text>\n",
        )
      }
      None => ()
    }
  }

  buf.write_string("  </g>\n")
  buf.write_string("</svg>\n")
  buf.to_string()
}

///|
/// Renders an unsatisfiable MUS `ConflictReport` as a self-contained SVG diagnostic card.
pub fn render_conflict_svg(
  conflict : @diagnose.ConflictReport,
  title~ : String = "MoonKiwi Conflict Report (MUS)",
) -> String {
  let rows = conflict.mus.length() + conflict.repairs.length()
  let height = 90.0 + rows.to_double() * 22.0
  let width = 760.0
  let buf = StringBuilder()
  buf.write_string(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\{fmt1(width)}\" height=\"\{fmt1(height)}\" viewBox=\"0 0 \{fmt1(width)} \{fmt1(height)}\">\n",
  )
  buf.write_string(
    "  <rect width=\"100%\" height=\"100%\" fill=\"#fef2f2\" stroke=\"#dc2626\" stroke-width=\"2\" rx=\"6\"/>\n",
  )
  buf.write_string(
    "  <text x=\"18\" y=\"28\" font-family=\"monospace\" font-size=\"14\" font-weight=\"bold\" fill=\"#991b1b\">\{escape_xml(title)} — \{conflict.mus.length()} minimal conflicting constraints</text>\n",
  )
  let mut y = 54.0
  for cn in conflict.mus {
    buf.write_string(
      "  <text x=\"22\" y=\"\{fmt1(y)}\" font-family=\"monospace\" font-size=\"11\" fill=\"#7f1d1d\">• [\{escape_xml(cn.id)}] \{escape_xml(cn.source)}</text>\n",
    )
    y = y + 20.0
  }
  if !conflict.repairs.is_empty() {
    y = y + 8.0
    buf.write_string(
      "  <text x=\"18\" y=\"\{fmt1(y)}\" font-family=\"monospace\" font-size=\"12\" font-weight=\"bold\" fill=\"#065f46\">Suggested Minimal Repairs:</text>\n",
    )
    y = y + 20.0
    for rep in conflict.repairs {
      buf.write_string(
        "  <text x=\"22\" y=\"\{fmt1(y)}\" font-family=\"monospace\" font-size=\"11\" fill=\"#064e3b\">→ \{escape_xml(rep.constraint_id)}: \{escape_xml(rep.action)} (violation=\{fmt1(rep.relaxed_violation)})</text>\n",
      )
      y = y + 20.0
    }
  }
  buf.write_string("</svg>\n")
  buf.to_string()
}
