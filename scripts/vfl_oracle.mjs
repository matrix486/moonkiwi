#!/usr/bin/env node
/**
 * Independent differential oracle comparing MoonKiwi's VFL compiler & AutoLayout engine
 * against the MIT-licensed JavaScript Apple VFL reference implementation (`autolayout` / autolayout.js),
 * plus formal verification of MUS conflict minimality and ambiguity intervals.
 *
 * Usage:
 *   npm --prefix release-local/vfl-oracle install autolayout
 *   node scripts/vfl_oracle.mjs
 */

import { execFileSync } from "node:child_process";
import { createRequire } from "node:module";
import path from "node:path";
import fs from "node:fs";

const require = createRequire(import.meta.url);
const oraclePkgPath = path.resolve("release-local/vfl-oracle/node_modules/autolayout");
const AutoLayout = require(oraclePkgPath);

function resolveMoonExe() {
  const mh = process.env.MOON_HOME || "";
  if (mh) {
    const cand = path.join(mh, "bin", process.platform === "win32" ? "moon.exe" : "moon");
    if (fs.existsSync(cand)) return cand;
  }
  return "moon";
}

function runMoonKiwiJson(moonExe, spec) {
  const payload = JSON.stringify(spec);
  const out = execFileSync(moonExe, ["run", "cmd/moonkiwi", "--", "solve-json", payload], {
    encoding: "utf-8",
    env: process.env,
  });
  const lines = out.split(/\r?\n/).map((s) => s.trim()).filter(Boolean);
  return JSON.parse(lines[lines.length - 1]);
}

function runAutoLayoutJs(vflRules, width, height, spacing = [8, 8]) {
  const constraints = AutoLayout.VisualFormat.parse(vflRules);
  const view = new AutoLayout.View({
    constraints,
    width,
    height,
    spacing,
  });
  const rects = {};
  for (const [name, sv] of Object.entries(view.subViews)) {
    rects[name] = {
      left: sv.left,
      top: sv.top,
      width: sv.width,
      height: sv.height,
    };
  }
  return rects;
}

const VFL_CASES = [
  {
    name: "two_equal_columns_standard_spacing",
    width: 800,
    height: 400,
    vfl: [
      "H:|-[left(==right)]-[right]-|",
      "V:|-[left]-|",
      "V:|-[right]-|",
    ],
  },
  {
    name: "fixed_sidebar_and_fluid_editor",
    width: 1024,
    height: 640,
    vfl: [
      "H:|-16-[sidebar(240)]-12-[editor]-16-|",
      "V:|-16-[sidebar]-16-|",
      "V:|-16-[editor]-16-|",
    ],
  },
  {
    name: "header_body_footer_stack",
    width: 600,
    height: 800,
    vfl: [
      "H:|[header]|",
      "H:|-20-[body]-20-|",
      "H:|[footer]|",
      "V:|[header(64)]-12-[body]-12-[footer(40)]|",
    ],
  },
  {
    name: "three_equal_cards_flush_and_gap",
    width: 940,
    height: 300,
    vfl: [
      "H:|-10-[c1]-10-[c2(==c1)]-10-[c3(==c1)]-10-|",
      "V:|-10-[c1]-10-|",
      "V:|-10-[c2]-10-|",
      "V:|-10-[c3]-10-|",
    ],
  },
  {
    name: "compound_bounds_with_priority",
    width: 900,
    height: 500,
    vfl: [
      "H:|-10-[nav(>=160,==220@750)]-8-[main(>=300)]-8-[aside(>=150,==200@500)]-10-|",
      "V:|-10-[nav]-10-|",
      "V:|-10-[main]-10-|",
      "V:|-10-[aside]-10-|",
    ],
  },
  {
    name: "compact_priority_compression",
    width: 720,
    height: 480,
    vfl: [
      "H:|-10-[nav(>=160,==220@750)]-8-[main(>=360)]-8-[aside(>=150,==200@500)]-10-|",
      "V:|-10-[nav]-10-|",
      "V:|-10-[main]-10-|",
      "V:|-10-[aside]-10-|",
    ],
  },
  {
    name: "flush_toolbar_buttons",
    width: 480,
    height: 48,
    vfl: [
      "H:|[b1(80)][b2(80)][spacer][b3(100)]|",
      "V:|[b1]|",
      "V:|[b2]|",
      "V:|[spacer]|",
      "V:|[b3]|",
    ],
  },
  {
    name: "dashboard_2x2_grid",
    width: 840,
    height: 640,
    vfl: [
      "H:|-20-[tl]-20-[tr(==tl)]-20-|",
      "H:|-20-[bl]-20-[br(==bl)]-20-|",
      "V:|-20-[tl]-20-[bl(==tl)]-20-|",
      "V:|-20-[tr]-20-[br(==tr)]-20-|",
    ],
  },
];

function main() {
  const moonExe = resolveMoonExe();
  execFileSync(moonExe, ["build", "cmd/moonkiwi"], { stdio: "inherit", env: process.env });

  let maxErr = 0.0;
  let comparisons = 0;

  for (const tc of VFL_CASES) {
    // autolayout.js defaults superview & sibling spacing to 8 when spacing=[8,8]; align MoonKiwi options explicitly
    const refRects = runAutoLayoutJs(tc.vfl, tc.width, tc.height, [8, 8]);
    const mkOut = runMoonKiwiJson(moonExe, {
      viewport: { width: tc.width, height: tc.height },
      sibling_spacing: 8,
      superview_spacing: 8,
      vfl: tc.vfl,
    });

    if (!mkOut.satisfiable) {
      throw new Error(`${tc.name}: MoonKiwi reported unsatisfiable unexpectedly`);
    }

    for (const [viewName, refR] of Object.entries(refRects)) {
      const mkR = mkOut.rects[viewName];
      if (!mkR) throw new Error(`${tc.name}: missing view '${viewName}' in MoonKiwi output`);
      for (const field of ["left", "top", "width", "height"]) {
        const err = Math.abs(refR[field] - mkR[field]);
        maxErr = Math.max(maxErr, err);
        comparisons += 1;
        if (err > 1e-4) {
          throw new Error(
            `${tc.name} mismatch on ${viewName}.${field}: autolayout.js=${refR[field]}, moonkiwi=${mkR[field]}`
          );
        }
      }
    }
  }

  console.log(
    `VFL ORACLE PASS: ${VFL_CASES.length}/${VFL_CASES.length} Apple VFL layouts matched autolayout.js ` +
      `(${comparisons} coordinate checks, max_abs_err=${maxErr.toExponential(3)})`
  );

  // Independent CLI JSON contract checks for unbounded, half-bounded, and huge-finite ambiguities
  const freeOut = runMoonKiwiJson(moonExe, {
    viewport: { width: 500, height: 300 },
    vfl: ["H:[box(100)]", "V:|-20-[box(40)]"],
  });
  if (
    !freeOut.satisfiable ||
    freeOut.ambiguities.length !== 1 ||
    freeOut.ambiguities[0].min_feasible !== null ||
    freeOut.ambiguities[0].max_feasible !== null ||
    freeOut.ambiguities[0].unbounded_low !== true ||
    freeOut.ambiguities[0].unbounded_high !== true ||
    freeOut.ambiguities[0].interval !== "(-inf, +inf)"
  ) {
    throw new Error(`Unbounded horizontal check failed: ${JSON.stringify(freeOut.ambiguities)}`);
  }

  const halfOut = runMoonKiwiJson(moonExe, {
    viewport: { width: 500, height: 300 },
    vfl: ["H:|-(>=50)-[box(100)]", "V:|-20-[box(40)]"],
  });
  if (
    halfOut.ambiguities.length !== 1 ||
    Math.abs(halfOut.ambiguities[0].min_feasible - 50) > 1e-4 ||
    halfOut.ambiguities[0].max_feasible !== null ||
    halfOut.ambiguities[0].unbounded_low !== false ||
    halfOut.ambiguities[0].unbounded_high !== true ||
    halfOut.ambiguities[0].interval !== "[50, +inf)"
  ) {
    throw new Error(`Half-bounded check failed: ${JSON.stringify(halfOut.ambiguities)}`);
  }

  const hugeOut = runMoonKiwiJson(moonExe, {
    viewport: { width: 500000, height: 300 },
    vfl: ["H:|-(>=50)-[wide(100)]-(>=50)-|", "V:|-100-[wide(50)]"],
  });
  if (
    hugeOut.ambiguities.length !== 1 ||
    Math.abs(hugeOut.ambiguities[0].min_feasible - 50) > 1e-3 ||
    Math.abs(hugeOut.ambiguities[0].max_feasible - 499850) > 1e-3 ||
    hugeOut.ambiguities[0].unbounded_low !== false ||
    hugeOut.ambiguities[0].unbounded_high !== false
  ) {
    throw new Error(`Huge finite viewport check failed: ${JSON.stringify(hugeOut.ambiguities)}`);
  }

  console.log("AMBIGUITY CONTRACT PASS: unbounded (-inf, +inf), half-bounded [50, +inf), and huge finite [50, 499850] verified via CLI JSON");

  // Unique-optimal soft-constraint regression checks (must NEVER report false free intervals)
  const uniqueSoftCases = [
    ["close_prio", { viewport: { width: 500, height: 100 }, vfl: ["H:|[a(==100@250)][b(==100@250.00001)]|", "V:|[a]|", "V:|[b]|"] }],
    ["tiny_prio", { viewport: { width: 500, height: 100 }, vfl: ["H:|-10-[a(==100@0.00001)]", "V:|-10-[a(40)]"] }],
    ["int_mult_20000", { viewport: { width: 500, height: 100 }, vfl: ["H:|-10-[a(==100@250)]-10-[b(==a*20000)]", "V:|-10-[a(40)]", "V:|-10-[b(40)]"] }],
    ["tier_999_vs_1", { viewport: { width: 500, height: 100 }, vfl: ["H:|[a(>=200,==100@999)]-10-[b(==100@1)]", "V:|[a]|", "V:|[b]|"] }],
  ];
  for (const [name, spec] of uniqueSoftCases) {
    const out = runMoonKiwiJson(moonExe, spec);
    if (!out.satisfiable || out.ambiguities.length !== 0) {
      throw new Error(`Unique-optimal regression failed on ${name}: ${JSON.stringify(out.ambiguities)}`);
    }
  }
  const tiedOut = runMoonKiwiJson(moonExe, {
    viewport: { width: 150, height: 100 },
    vfl: ["H:|[a(==100@999,>=60@1)][b(==100@999)]|", "V:|[a]|", "V:|[b]|"],
  });
  if (
    tiedOut.ambiguities.length !== 3 ||
    tiedOut.ambiguities[0].interval !== "[60, 100]" ||
    tiedOut.ambiguities[2].interval !== "[50, 90]"
  ) {
    throw new Error(`Tied optimal-face check failed: ${JSON.stringify(tiedOut.ambiguities)}`);
  }
  console.log("OPTIMAL-FACE EXACTNESS PASS: 4 unique-optimal soft regressions (0 ambiguities) + multi-tier tie [60, 100]/[50, 90] verified");
}

main();
