///|
fn assert_near(actual : Double, expected : Double) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff < 1.0e-6)
}

///|
test "scenario 1: responsive 3-column IDE layout across viewport resize" {
  let ui = @layout.LayoutSystem::new()
  let viewport = ui.add_box("viewport")
  let sidebar = ui.add_box("sidebar")
  let editor = ui.add_box("editor")
  let inspector = ui.add_box("inspector")

  // Pin origin, make viewport width/height editable
  ui.add_constraint(
    viewport.left().to_expr().eq(@core.Expression::from_constant(0.0)),
  )
  ui.add_constraint(
    viewport.top().to_expr().eq(@core.Expression::from_constant(0.0)),
  )
  ui.solver().add_edit_variable(viewport.width(), @core.STRENGTH_STRONG)
  ui.solver().add_edit_variable(viewport.height(), @core.STRENGTH_STRONG)

  ui.hstack(viewport, [sidebar, editor, inspector], gap=8.0, padding=10.0)
  ui.set_min_width(sidebar, 180.0)
  ui.set_width(sidebar, 240.0, strength=@core.STRENGTH_MEDIUM)
  ui.set_min_width(editor, 400.0)
  ui.set_min_width(inspector, 200.0)
  ui.set_width(inspector, 260.0, strength=@core.STRENGTH_WEAK)

  // Desktop 1200x800
  ui.solver().suggest_value(viewport.width(), 1200.0)
  ui.solver().suggest_value(viewport.height(), 800.0)
  ui.solve()
  let r_side = ui.rect(sidebar)
  let r_edit = ui.rect(editor)
  let r_insp = ui.rect(inspector)
  assert_near(r_side.width, 240.0)
  assert_near(r_insp.width, 260.0)
  // 1200 - 2*10 (padding) - 2*8 (gaps) - 240 - 260 = 664
  assert_near(r_edit.width, 664.0)
  assert_near(r_edit.height, 780.0)

  // Compact 850x600: inspector shrinks first (WEAK) before sidebar (MEDIUM)
  ui.solver().suggest_value(viewport.width(), 850.0)
  ui.solver().suggest_value(viewport.height(), 600.0)
  ui.solve()
  let r_side2 = ui.rect(sidebar)
  let r_edit2 = ui.rect(editor)
  let r_insp2 = ui.rect(inspector)
  // Available = 850 - 20 - 16 = 814; editor >= 400, sidebar prefers 240 (MEDIUM) -> inspector gets 174? No, inspector >= 200 (REQUIRED), so sidebar shrinks to 214!
  assert_near(r_edit2.width, 400.0)
  assert_near(r_insp2.width, 200.0)
  assert_near(r_side2.width, 214.0)
}

///|
test "scenario 2: TUI split pane interactive divider drag" {
  let ui = @layout.LayoutSystem::new()
  let screen = ui.add_box("screen")
  let left_pane = ui.add_box("left_pane")
  let right_pane = ui.add_box("right_pane")

  ui.pin_bounds(screen, 0.0, 0.0, 120.0, 40.0)
  ui.hstack(screen, [left_pane, right_pane], gap=1.0, padding=0.0)
  ui.set_min_width(left_pane, 20.0)
  ui.set_min_width(right_pane, 30.0)

  // Interactive divider edit on left_pane.width
  ui.solver().add_edit_variable(left_pane.width(), @core.STRENGTH_STRONG)
  ui.solver().suggest_value(left_pane.width(), 50.0)
  ui.solve()
  assert_near(ui.rect(left_pane).width, 50.0)
  assert_near(ui.rect(right_pane).width, 69.0)

  // Drag divider too far right (110) -> clamped by right_pane min width 30
  ui.solver().suggest_value(left_pane.width(), 110.0)
  ui.solve()
  assert_near(ui.rect(left_pane).width, 89.0)
  assert_near(ui.rect(right_pane).width, 30.0)
}

///|
test "scenario 3: dashboard header + equal-width cards with aspect ratio" {
  let ui = @layout.LayoutSystem::new()
  let page = ui.add_box("page")
  let header = ui.add_box("header")
  let body = ui.add_box("body")
  let card1 = ui.add_box("card1")
  let card2 = ui.add_box("card2")

  ui.pin_bounds(page, 0.0, 0.0, 800.0, 500.0)
  ui.vstack(page, [header, body], gap=16.0, padding=20.0)
  ui.set_height(header, 60.0)

  ui.hstack(body, [card1, card2], gap=20.0, padding=0.0)
  ui.equal_width(card1, card2)
  ui.solve()

  let r_hdr = ui.rect(header)
  let r_c1 = ui.rect(card1)
  let r_c2 = ui.rect(card2)
  assert_near(r_hdr.width, 760.0)
  assert_near(r_hdr.height, 60.0)
  // (760 - 20) / 2 = 370
  assert_near(r_c1.width, 370.0)
  assert_near(r_c2.width, 370.0)
  // 500 - 40 (padding) - 16 (gap) - 60 (header) = 384
  assert_near(r_c1.height, 384.0)
  assert_near(r_c2.left, r_c1.right() + 20.0)
}
