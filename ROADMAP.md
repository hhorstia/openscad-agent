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

The mesh check comes first because "PASSED" is the pipeline's main promise and currently its least reliable part.
Dimension overlay reuses its STL parsing.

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
- **Floating parts:** count connected components, and warn when there is more than one.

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

**Approach:**
- Add a `--views` option that runs OpenSCAD once per camera angle, using `--camera` with fixed rotations.
- Simplest version: write separate files (`model_001_front.png`, …) and have the agent read all of them.
- Nicer version: combine them into one 2×2 image. That needs an image tool.

**Open questions:**
- Separate PNGs or one combined image? One image costs the agent fewer reads, but adds a dependency.
- Should multi-view become the default, or stay an option because of the extra render time?

**Done when:** one command produces all views, and the `/openscad` workflow uses it for every iteration.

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

**Open questions:**
- Header comment or separate file?

**Done when:** every new version has a changelog entry, and the agent can summarize a model's history on request.

## 6. Parameters

**What:** Models expose their key dimensions as named parameters that can be changed without editing the code.

**Why:** Many fixes are just "make it 5 mm wider". With parameters, that is a re-render rather than a new code
version. It also allows printing variants, such as one phone stand per phone model.

**Approach:**
- The `/openscad` skill tells the agent to put key dimensions at the top of the file as OpenSCAD Customizer parameters.
- `render-scad.sh` and `export-stl.sh` get a `--set name=value` option that passes OpenSCAD's `-D` flag.
- Optionally, support OpenSCAD's parameter-set JSON files (`-p file.json -P set`) for named variants.

**Open questions:**
- Does a parameter change create a new version number, or only a new output name like `phone_stand_003_w80.stl`?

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

---

## How to work through an item

1. Settle the item's open questions first.
2. Write failing tests in `tests/run-tests.sh`, then implement.
3. Update the skill's `SKILL.md`, `CLAUDE.md` and the README so the docs match the behaviour.
4. Mark the item done here, or remove it.
