# Roadmap

Improvements planned for the OpenSCAD skills, to be implemented one at a time.

The two goals behind them:

- **(a) Reliable output:** the result of the pipeline should print without surprises.
- **(b) Better designs:** the agent should see the model well enough to catch mistakes on its own.

Each item lists what it is, why it matters, how it could be built, its open questions, and when it's done.
Items that would need a new tool installed say so, so the dependency can be agreed before work starts.

## Suggested order

| # | Item | Goal | New dependency? | Builds on |
|---|------|------|-----------------|-----------|
| 1 | [Real mesh check](#1-real-mesh-check) | a | No | |
| 2 | [Dimension overlay](#2-dimension-overlay) | a, b | No (text); maybe (on image) | 1 |
| 3 | [Multi-view renders](#3-multi-view-renders) | b | No (separate PNGs); maybe (one image) | |
| 4 | [Side-by-side comparison](#4-side-by-side-comparison) | b | Probably (image tool) | 3 |
| 5 | [Per-model changelog](#5-per-model-changelog) | b | No | |
| 6 | [Parameters](#6-parameters) | a, b | No | |
| 7 | [Slicer stats](#7-slicer-stats) | a | Yes (slicer CLI) | 1 |
| 8 | [Show OpenSCAD errors and warnings](#8-show-openscad-errors-and-warnings) | a, b | No | |
| 9 | [Cross-section measurement](#9-cross-section-measurement) | a, b | No (maybe Python) | 2 |
| 10 | [Section view in previews](#10-section-view-in-previews) | b | No | 3 |
| 11 | [Fit and tolerance guidance](#11-fit-and-tolerance-guidance) | a | No | |

Item 8 is small and closes a gap in the current scripts, so it is a good first step. Item 11 is docs only and can go
in at any time. After those, the mesh check comes first because "PASSED" is the pipeline's main promise and currently
its least reliable part. Dimension overlay reuses its STL parsing, and cross-section measurement extends it to inner
sizes.

Several items include ideas from forks of the upstream repo, reviewed in December 2026; each names its source fork.
None of those forks has a LICENSE file, so take the ideas only and write the code from scratch.

---

## 1. Real mesh check

**What:** `/export-stl` checks the exported mesh itself instead of only searching OpenSCAD's console output.

**Why:** A PASSED status now only means OpenSCAD printed no warnings. A mesh can still have holes, float above the
bed, or be too large for the printer.

**Approach:**
- Export an ASCII STL (temporarily, if binary was asked for) and parse it with `awk`, so no new tool is needed.
- **Watertight:** every edge must be shared by exactly two triangles. OpenSCAD writes shared vertices with identical
  coordinates, so edges can be matched by their text.
- **Bounding box:** report width, depth and height, and warn when the model is larger than a configured bed size.
- **On the bed:** warn when the lowest point isn't at Z = 0.
- **Floating parts:** count connected components, and warn when there is more than one. Keep this a warning, not a
  failure, because sealed internal voids and deliberate multi-part plates are legitimate.
- **More checks, also in `awk`** (ideas from wbeard/openscad-agent's `validate-stl.py`): fail on edges shared by more
  than two triangles, on inconsistent winding (each directed edge must appear exactly once), and on volume <= 0 (sum of
  signed tetrahedra); warn on zero-area triangles.
- **Its own script:** put the check in `check-stl.sh <file.stl>`, which `export-stl.sh` calls, so it can be re-run on
  an existing STL. Exit 0 for pass, 2 for fail, 1 for usage or tool errors. Print one `FAIL:` or `WARN:` line per
  problem, each with a fix hint, e.g. "edge shared by more than two faces: shapes touch along one edge; overlap them
  by 0.01 mm and union()".
- **Never pass by default:** if a check can't run, report that as an error, not PASSED. wbeard's validator falls back
  to PASS when its Python library is missing, the same mistake the export script used to make.

**Open questions:**
- Where does the printer's bed size come from: a config file in the repo, an env var, or a script option?
- Is `awk` fast enough on large meshes, or is it worth asking to add `admesh` or Python?

**Done when:** a non-watertight test model fails the check, a clean one passes, and the tests cover both with
fixture STL files (no OpenSCAD needed).

## 2. Dimension overlay

**What:** Every preview reports the model's real-world size (width × depth × height in mm).

**Why:** The agent can't judge size from a picture. Comparing the measured size with what the user asked for catches
scale mistakes, such as a 10 cm phone stand that came out at 10 mm.

**Approach:**
- Start with text: `render-scad.sh` also prints the bounding box, which the agent reads anyway. This reuses the parsing
  from item 1.
- Add an expected-size check (idea from wbeard/openscad-agent): `export-stl.sh --expect-size X,Y,Z [--tolerance mm]`
  (default 0.5 mm) fails the export when the measured size differs by more than the tolerance on any axis. This makes
  the size comparison a check that can't be forgotten. Reject input that isn't exactly three numbers, and never report
  PASSED when the size check couldn't run.
- The `/openscad` skill gets an "exact dimensions first" step: collect the critical sizes (from the request, a
  datasheet or a measurement) before modelling, and pass them as `--expect-size` on export.
- Later, if useful, draw the numbers onto the PNG. That needs an image tool (ImageMagick or Python Pillow).

**Open questions:**
- Is text output enough, or does the number need to be on the image?
- Getting the bounding box needs a mesh export, which is slower than a preview. Run it always or only on request?

**Done when:** the preview step prints the dimensions in mm, and the `/openscad` skill tells the agent to check them
against the request.

## 3. Multi-view renders

**What:** `/preview-scad` renders the model from several angles: front, side, top and an angled view.

**Why:** One auto-chosen angle hides the back and underside, which is where overhangs, gaps and misplaced parts tend
to be.

**Approach** (design from wbeard/openscad-agent):
- Add `--views std|<list>` to `render-scad.sh`, where `std` is iso, front, right and top, and `bottom`, `back` and
  `left` are also available. Two other forks (benklop, arielagor) kept adding underside and lid-interior views by hand,
  so `bottom` matters for parts printed face-down.
- Each view uses a rotation-only camera with the existing `--viewall --autocenter`, so OpenSCAD frames the model
  itself. Rotations matching OpenSCAD's own view presets: iso `55,0,25`, front `90,0,0`, right `90,0,90`,
  back `90,0,180`, left `90,0,270`, top `0,0,0`, bottom `180,0,0`.
- Write separate files (`<base>_<view>.png`) and end by listing every file for the agent to read. This needs no new
  tool; combining them into one image can come later if useful.
- After each multi-view render, the `/openscad` skill has the agent go through a short checklist before editing code
  (also from wbeard): completeness (every requested feature visible in some view), placement (XY offsets in the top
  view, height and flipped parts in front/side), obvious printability problems (floating parts, large unsupported
  overhangs, features fused by accident), and regressions against the previous version's views. Sizes and wall
  thickness stay with items 1 and 2, because a picture can't measure them.
- Fix the `--camera` help text at the same time: it labels the 7 values as `x,y,z,tx,ty,tz,d`, but OpenSCAD's
  7-value form is translate x,y,z, rotate x,y,z, distance.

**Open questions:**
- Should multi-view become the default, or stay an option because of the extra render time?

**Done when:** one command produces all views, and the `/openscad` workflow uses it, with the checklist, for every
iteration.

## 4. Side-by-side comparison

**What:** One image with the previous version next to the current one, from the same angles.

**Why:** The workflow already compares versions, but by reading two separate PNGs. One image with matching camera
angles makes differences much easier to spot.

**Approach:**
- Reuse item 3's fixed camera angles so both versions are rendered identically.
- Combine the images side by side with labels such as `v002 | v003`. Joining images needs an image tool.

**Open questions:**
- Which image tool to use, if any is agreed (ImageMagick, Pillow, or something else)?
- Compare with the previous version only, or with any version chosen?

**Done when:** a command renders an image comparing two versions, and the `/openscad` skill uses it in its
compare step.

## 5. Per-model changelog

**What:** A record of what changed in each version and why.

**Why:** After a few iterations it's hard to tell why version 004 differs from 003, or to go back to a good idea from
an earlier version.

**Approach:**
- Option A: a header comment in each `.scad` file describing what changed from the previous version. It stays with
  the file, and no new file type is needed.
- Option B: one `<model>_changelog.md` per model that the agent adds to each iteration. Easier to read in one place.
- Either way, the `/openscad` skill instructions tell the agent to write the entry, and `version-scad.sh` can print
  the latest entries.
- Each entry follows a fixed template: the intent, each changed parameter as `name: old -> new` with its reason or
  source (datasheet, fit test, print failure), and any print or fit-test result the user reports ("bridging sagged",
  "tab bottomed out"). Print results are the one thing renders and mesh checks can't show, so the skill asks for the
  previous version's print result before starting a new one, and `version-scad.sh` can add an empty template.
  Seen in onewheelskyward/openscad-agent (header comments in a few of its files) and benklop/esp8266-2-relay-box (in
  commit messages).

**Open questions:**
- Header comment or separate file?

**Done when:** every new version has a changelog entry, and the agent can summarize a model's history on request.

## 6. Parameters

**What:** Models expose their key dimensions as named parameters that can be changed without editing the code.

**Why:** Many fixes are just "make it 5 mm wider". With parameters, that is a re-render rather than a new code
version. It also allows printing variants, such as one phone stand per phone model.

**Approach:**
- The `/openscad` skill tells the agent to put key dimensions at the top of the file as OpenSCAD Customizer parameters.
- `render-scad.sh` and `export-stl.sh` accept `-D name=value`, passed straight to OpenSCAD (added to both scripts in
  December 2026). What's left is the skill convention and the variant naming below.
- Optionally, support OpenSCAD's parameter-set JSON files (`-p file.json -P set`) for named variants.
- **`-D` also picks a part** (idea from benklop/esp8266-2-relay-box, which added `-D` to its export script for this):
  without it, exporting a box and its lid separately means editing the file. Document that string values need inner
  double quotes, e.g. `-D 'PART="lid"'`.
- **Multi-part convention** (seen in onewheelskyward/openscad-agent and benklop/esp8266-2-relay-box): models with
  several printable parts use a top-level `PART` variable, one module per part, and an optional preview-only `"all"`
  value that lays the parts out side by side. `export-stl.sh --parts box,lid` exports each part to
  `<name>_<ver>_<part>.stl` and checks each one separately. The preview layout is never exported, so item 1's
  floating-parts warning stays meaningful and no part gets left out because of a default value.
- **Naming:** parts and parameter variants get a name suffix (`_lid`, `_w80`), not a new version number. A new version
  number means the design changed.
- **Clearance sweep** (from the dust adapter, December 2026): a fit-test part can print several labelled copies at
  different clearances (e.g. 0.1 / 0.3 / 0.5 mm) in one go, so one print finds the right fit instead of several
  reprints. Convention: a `fit_test` part plus a list parameter such as `fit_test_clearances = [0.1, 0.3, 0.5]`, with
  the clearance value engraved on each piece.

**Open questions:**
- How should the variant suffix be built from `-D` values when several are set?

**Done when:** a model can be rendered and exported with changed parameters from the command line, and the skill
documents the convention.

## 7. Slicer stats

**What:** After export, run a slicer from the command line to report print time, filament use and slicing problems.

**Why:** This is the final check of "print-ready": what the slicer will actually do with the model. It replaces the old
"slice-check" mention with a real step.

**Approach:**
- Use PrusaSlicer's or OrcaSlicer's command line to slice the STL with a given printer profile, then read the
  estimated time and filament from the comments in the generated G-code.
- Make it optional: skip it with a clear message when no slicer is installed.

**Open questions:**
- Which slicer, and where does the printer and filament profile come from?
- This needs a slicer installed, which is a new dependency to agree on.

**Done when:** `/export-stl` (or a new `/slice-check` skill) reports print time and filament for a given profile,
and handles a missing slicer cleanly.

## 8. Show OpenSCAD errors and warnings

**What:** `/preview-scad` and `/export-stl` show OpenSCAD's `ERROR:` and `WARNING:` lines even when OpenSCAD succeeds
and writes its output file. Any `ERROR:` line counts as a failure.

**Why:** `render-scad.sh` throws away OpenSCAD's output when the render succeeds, so warnings such as unknown variables
or modules never reach the agent, and a preview can be an empty image after an evaluation error. `export-stl.sh`
searches only for warnings, never for `ERROR:`. The earlier script fixes didn't cover this.

**Approach** (idea from wbeard/openscad-agent):
- Keep the exit-code check, and also look for diagnostic lines starting with `ERROR:`, `WARNING:` or `TRACE:`.
  Matching only at the start of a line keeps text the model prints with `echo()` from counting.
- Fail on `ERROR:`. Print warnings, and if the list is cut short, say how many lines were left out.
- Also show `ECHO:` lines, in their own section and never counted as warnings. Models use `echo()` to report derived
  sizes (the dust adapter echoes its bore diameters), and `render-scad.sh` currently discards them on success.

**Open questions:**
- Can real OpenSCAD exit 0 while printing `ERROR:` lines? Check with the installed version before deciding how strict
  to be.

**Done when:** stub tests cover both cases: a successful run with an `ERROR:` line fails, and one with a `WARNING:`
line succeeds and shows the warning, and `ECHO:` lines are shown without counting as warnings.

## 9. Cross-section measurement

**What:** A script that slices an STL at a given height and reports the diameters and wall thickness of each outline.

**Why:** Item 2's bounding box measures only the outside of the whole model. Parts that fit real objects fail on
inner sizes: a bore 0.2 mm undersize looks identical in every render. On the dust adapter (December 2026), slicing the
mesh was the check that confirmed the bores came out at 40.50 and 35.60 mm.

**Approach:**
- `measure-slice.sh <file.stl> --z <height> [--z ...]`: import the STL into a temporary .scad with
  `projection(cut=true)`, export SVG, and parse the outlines. No new tool needed.
- Per outline, report the centre, vertex diameter and flat-to-flat diameter (`2r·cos(180°/n)`), which is the size a
  mating part touches. Report the radial gap between nested outlines as wall thickness.
- Use the known closing vertex correctly: a throwaway version of this counted the repeated closing point twice, which
  shifted the computed centre and gave a wrong diameter. Test against fixture SVGs with known sizes.
- Optionally `--expect-dia D[,D...] --tolerance mm` to turn the report into a check, like item 2's `--expect-size`.

**Open questions:**
- Is Python acceptable for the parsing, or should it stay in `awk`?
- Slice heights are model-specific. Should models declare their measurement heights (e.g. via `echo`) so the skill can
  find them?

**Done when:** the script reports correct diameters and wall thickness for fixture slices of a ring and of a non-round
outline, and the `/openscad` skill uses it for models with fits.

## 10. Section view in previews

**What:** `render-scad.sh --section <x|y>` renders the model cut in half, so the inside is visible.

**Why:** For hollow parts, every outside view hides what matters: stop lips, inner chamfers, wall thickness at
transitions. The dust adapter needed a hand-written `cutaway` parameter to show its inside.

**Approach:**
- Generate a temporary wrapper .scad that `include`s the model inside `difference()` with a large cube, so models need
  no changes. Pass `-D` overrides through as usual.
- Combine with item 3: a section can be one more view in the multi-view set.

**Open questions:**
- `include` runs the model's top-level code, which is what we want here, but a model that already removes geometry
  for display might clash. Is a wrapper enough, or should models expose a `section` variable by convention?

**Done when:** one option produces a section render of any model without editing it.

## 11. Fit and tolerance guidance

**What:** Add printability tips to `CLAUDE.md` and the `/openscad` skill for parts that must fit real objects.

**Why:** The current `$fn` tip mentions only smoothness. On holes the polygon flats sit inside the nominal circle, so
at `$fn=32` a ~40 mm bore comes out ~0.2 mm undersize, most of a typical 0.3 mm clearance.

**Approach:** docs only. Tips to add:
- Scale bore radii by `1/cos(180/$fn)` (or use a high `$fn`) so holes come out at their nominal size.
- Keep measured sizes and diametral clearances as separate parameters; derive the bore from both.
- Give mating parts a fit-test mode that outputs thin slices of the real geometry, printed the same way up as the real
  part (mouth down, so a lead-in chamfer absorbs first-layer squish).
- Tune clearances from the fit test, never the measured values.

**Open questions:** none; this can be done any time.

**Done when:** `CLAUDE.md` and the `/openscad` skill carry these tips.

---

## Ideas from the forks not to adopt

- **Broad permission patterns** such as `Bash(*python*)`, `Bash(*blender*)` and `Bash(*openscad*)` in `allowed-tools`
  (wbeard, arielagor, aroberts). They pre-approve any command containing those words. Removing `allowed-tools`
  entirely (krhougs) has the same problem.
- **Replacing CLAUDE.md with AGENTS.md** (wbeard). Claude Code doesn't load AGENTS.md by default.
- **A per-session `docs/decisions` log that agents must read and write** (arielagor, aroberts). Change history
  belongs per model (item 5).

---

## How to work through an item

1. Settle the item's open questions first.
2. Write failing tests in `tests/run-tests.sh`, then implement.
3. Update the skill's `SKILL.md`, `CLAUDE.md` and the README so the docs match the behaviour.
4. Mark the item done here, or remove it.
