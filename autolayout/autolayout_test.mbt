///|
fn assert_near(actual : Double, expected : Double) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  assert_true(diff < 1.0e-5)
}

///|
test "intrinsic content hugging and compression resistance priorities" {
  // Classic Apple AutoLayout label + textfield scenario:
  // label has high hugging (750) and high compression resistance (800), intrinsic width 120
  // input has low hugging (250) and medium compression resistance (500), intrinsic width 200
  let doc = @autolayout.AutoLayoutDocument::new()
  doc.add_view(
    "label",
    intrinsic_width=Some(120.0),
    intrinsic_height=Some(32.0),
    hugging_h=750.0,
    compression_h=800.0,
  )
  doc.add_view(
    "input",
    intrinsic_width=Some(200.0),
    intrinsic_height=Some(32.0),
    hugging_h=250.0,
    compression_h=500.0,
  )
  doc.add_vfl("H:|-10-[label]-8-[input]-10-|")
  doc.add_vfl("V:|-10-[label]-10-|")
  doc.add_vfl("V:|-10-[input]-10-|")

  // Wide container (500px): available = 472px -> label hugs at 120, input stretches to 352!
  let wide = doc.solve(500.0, 52.0)
  assert_near(wide.rect("label").unwrap().width, 120.0)
  assert_near(wide.rect("input").unwrap().width, 352.0)
  assert_near(wide.max_required_violation, 0.0)

  // Narrow container (250px): available = 222px -> label resists compression (800) staying 120, input compresses to 102!
  let narrow = doc.solve(250.0, 52.0)
  assert_near(narrow.rect("label").unwrap().width, 120.0)
  assert_near(narrow.rect("input").unwrap().width, 102.0)
}

///|
test "responsive breakpoints switch 3-column desktop VFL to stacked mobile VFL" {
  let doc = @autolayout.AutoLayoutDocument::new()
  doc.add_breakpoint(
    @autolayout.BreakpointRule::new(
      "mobile",
      [
        "H:|-12-[nav]-12-|", "H:|-12-[content]-12-|", "V:|-12-[nav(56)]-12-[content]-12-|",
      ],
      max_width=Some(640.0),
    ),
  )
  doc.add_breakpoint(
    @autolayout.BreakpointRule::new(
      "desktop",
      [
        "H:|-16-[nav(220)]-16-[content]-16-|", "V:|-16-[nav]-16-|", "V:|-16-[content]-16-|",
      ],
      min_width=Some(641.0),
    ),
  )

  let mob = doc.solve(400.0, 700.0)
  assert_eq(mob.active_breakpoint, Some("mobile"))
  assert_near(mob.rect("nav").unwrap().width, 376.0)
  assert_near(mob.rect("nav").unwrap().height, 56.0)
  assert_near(mob.rect("content").unwrap().top, 80.0)
  assert_near(mob.rect("content").unwrap().height, 608.0)

  let desk = doc.solve(1000.0, 700.0)
  assert_eq(desk.active_breakpoint, Some("desktop"))
  assert_near(desk.rect("nav").unwrap().width, 220.0)
  assert_near(desk.rect("content").unwrap().left, 252.0)
  assert_near(desk.rect("content").unwrap().width, 732.0)
}

///|
test "aspect ratio and cross-view alignment relations" {
  let doc = @autolayout.AutoLayoutDocument::new()
  doc.add_vfl("H:|-20-[hero(==320)]")
  doc.add_vfl("V:|-20-[hero]")
  doc.add_aspect_ratio("hero.ratio", "hero", 16.0 / 9.0)
  let res = doc.solve(800.0, 600.0)
  let r = res.rect("hero").unwrap()
  assert_near(r.width, 320.0)
  assert_near(r.height, 180.0)
}
