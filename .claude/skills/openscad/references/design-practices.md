# Design practices for functional FDM parts

Practices for the parts this project is used for: dust adapters, spacers, racks, mounting plates, tool parts and simple
toy connectors. Numbers are starting points gathered from vendor and maker guides (sources at the end). Values the user
has measured on their own printer always take precedence.

## 1. Before modelling

- **Get real dimensions.** Ask the user for measured sizes of anything the part must fit (port diameters, screw
  sizes, mounting hole spacing). Don't guess from photos or memory.
- **Tapers:** hose ends and dust ports are usually slightly tapered. Ask for the diameter at two points a known
  distance apart, and model the taper from those.
- **Ask what is not stated:** material, which side faces the print bed, and how the part is loaded.
- **Clearance:** ask whether the user has a measured clearance for their printer and filament. If not, suggest
  printing a hole-and-peg tolerance gauge once and reusing the result.

## 2. Structure the .scad file

- Put every key dimension at the top as a named variable, including a `clearance` variable, so a fit change is a
  one-number edit or a `-D` override.
- Offer a fit-test mode for parts with a critical interface: a `mode` variable that renders only a thin slice of
  that interface, exported with `-D 'mode="fit_test"'`. Testing the fit costs minutes instead of a full print.
- Define a small `eps` (e.g. `0.01`) and let cutting shapes in `difference()` extend `eps` past the surfaces they
  cut. This avoids paper-thin faces in previews. Keep `eps` out of real dimensions.
- Use `$fa = 1; $fs = 0.4;` for curve quality instead of a low global `$fn`. Small circles stay smooth and large ones
  don't get excessive facets.
- Write small helper modules for the practices below (teardrop holes, bottom chamfers, nut traps) and reuse them.
- Do a full render (`--render`) before export. Some problems only show in a full render, not in the quick preview.

## 3. Fits and tolerances

Clearance per side, as a starting point:

| Fit | Clearance per side |
|---|---|
| Press fit | about 0–0.1 mm |
| Snug, removable | about 0.1–0.2 mm |
| Sliding or loose | about 0.3–0.5 mm |

- Holes print slightly undersized; they need more allowance than outer dimensions.
- **Horizontal holes:** use a teardrop profile with a 45° point on top, so the top of the hole doesn't sag. Large
  holes can use a flattened top instead of a full point.
- **Elephant foot** (the first layers squash outward): add a 0.3–0.5 mm 45° chamfer to bottom edges and to the bottom
  of holes and sockets. Otherwise press fits at the base won't go together.

## 4. Strength and printability

- **Orientation:** parts are strongest within a layer and weakest between layers. Orient the part so bending and
  tension run along the layers. A hook, clip or shelf arm should usually print lying flat. State the intended print
  orientation in the file header.
- **Walls:** functional walls are at least two extrusion widths (about 0.8 mm with a 0.4 mm nozzle). Load-bearing
  walls should be about 1.2–2 mm (3 or more perimeters). A single 0.4 mm line prints, but isn't a functional wall.
- **Walls over infill:** strength comes mostly from walls. Recommend 3–5 walls for structural parts; extra infill
  adds less.
- **No sharp inside corners** at load points: add fillets at the root of arms, clips and brackets.
- **Ribs and gussets** stiffen plates and shelves better than making them thick and solid.
- **Overhangs:** keep them at 45° or less to avoid supports. On downward-facing edges, use chamfers rather than
  fillets, because chamfers stay within that angle.
- **Bridges:** keep them short (under about 10 mm).
- **Bed size:** split anything larger than the user's print bed into parts with interlocking joints, and say where
  the seams are.

## 5. Fasteners

- **Heat-set inserts** for screws that will be removed repeatedly. Size the hole to the insert maker's spec: too
  large and the insert pulls out, too small and plastic flows into the thread.
- **Nut traps** are simpler: a hex pocket very slightly larger than the nut, reachable from outside the part. A drop
  of CA glue holds the nut in place.
- **Screw clearance holes:** add the hole allowance from section 3, and leave room for screw heads or washers.
- **Mounting plates:** use slots instead of round holes where position needs adjusting.

## 6. Material

| Material | Heat limit (roughly) | Good for |
|---|---|---|
| PLA | softens around 50–60 °C; slowly deforms under constant load | indoor, low-load parts: racks, light spacers, toys |
| PETG | about 65–75 °C; tougher, less brittle | dust adapters, clips, snap fits, tool parts |
| ASA | about 90–110 °C; UV resistant | outdoor, sunlit or hot places; needs an enclosed printer |

Recommend a material when the user hasn't chosen one, and say why.

## 7. Notes per part type

- **Dust adapters:** PETG (the wire in spiral hose can crack PLA over time). Use a tapered slip fit matching the
  measured taper, and decide first whether the adapter goes inside or over each port. 3–4 walls keep it airtight. Print
  wide end down, no supports.
- **Spacers:** compression across layers is fine, so print them flat. Use high infill when the spacer carries a
  clamping load. Size the bore with the hole allowance.
- **Racks and shelves:** ribs and gussets; print arms flat so their bending runs along the layers; split to fit the
  bed.
- **Mounting plates:** slots for adjustment, room for screw heads, ribs instead of extra thickness.
- **Tool parts:** PETG or ASA near heat or vibration; inserts or nut traps for anything taken apart; fillets at every
  load point.
- **Toy connectors and snap fits:**
  - PETG and nylon tolerate snapping better than brittle PLA.
  - Taper the flexing arm towards its tip and fillet its root.
  - Keep the deflection small relative to the material's stretch limit, and print the arm so it flexes along the
    layers.
  - For small children: no small pieces that could come off (choking risk), and don't treat FDM prints as safe to
    chew, because layer lines trap saliva and dirt.

## Sources

- [UZH FDM design guideline (PDF)](https://www.amf.uzh.ch/dam/jcr:fd1ee024-1a98-488b-89ec-ffd85befa786/Design-Guideline-FDM.pdf)
- [GrabCAD: FDM design guidelines](https://grabcad.com/tutorials/fused-deposition-modeling-fdm-design-guidelines)
- [CCI wiki: clearance and tolerance](https://wiki.cci.arts.ac.uk/books/digital-fabrication-lab/page/design-the-clearance-and-tolerance)
- [DigiKey: tolerances, holes and slicer tricks](https://www.digikey.at/en/maker/blogs/2026/10-smart-3d-printing-tips-tolerances-holes-and-slicer-tricks)
- [DigiKey: how to make 3D prints stronger](https://www.digikey.com/en/maker/blogs/2025/how-to-make-3d-prints-stronger)
- [Markforged: settings impacting part strength](https://markforged.com/learn/3d-printing-settings-impacting-part-strength)
- [Creality: make 3D prints stronger](https://www.creality.com/blog/make-3d-prints-stronger)
- [All3DP: holes and screws](https://all3dp.com/2/3d-printing-holes-screw-guide/)
- [All3DP: tolerance testing](https://all3dp.com/2/3d-printing-tolerances-test-fdm/)
- [Rob Miles: the power of the chamfer](https://robmiles.com/journal/2020/11/1/the-power-of-the-chamfer)
- [QIDI: elephant foot](https://qidi3d.com/blogs/news/fix-3d-print-elephant-foot)
- [QIDI: heat-set inserts](https://qidi3d.com/blogs/guides/heat-set-inserts-3d-prints)
- [Embedded Computing: 3D printed fasteners](https://www.embeddedcomputing.com/guest-blogs/3d-printed-fasteners-part-1-inserts)
- [Instructables: hose adapters](https://www.instructables.com/3d-Model-and-Print-Hose-Adapters)
- [Fine Woodworking: 3D printed dust collection](https://www.finewoodworking.com/2024/05/21/3d-printed-dust-collection-accessories)
- [Hubs: snap-fit joints](https://hubs.com/knowledge-base/how-design-snap-fit-joints-3d-printing)
- [Hackaday: snapping parts without breakage](https://hackaday.com/2022/11/11/oh-snap-3d-printing-snapping-parts-without-breakage)
- [Sovol: PLA vs PETG vs ASA](https://www.sovol3d.com/blogs/news/pla-vs-petg-vs-asa-for-outdoor-3d-printing-which-is-best)
- [Wevolver: PETG temperature limits](https://www.wevolver.com/article/petg-temperature-resistance-heat-limits-and-practical-insights-for-engineers)
- [Polymaker: child and toy safety](https://wiki.polymaker.com/polymaker-products/more-about-our-products/safety-in-3d-printing/child-and-toy-safety)
- [OpenSCAD FAQ](https://app.openscad.org/documentation/manual/FAQ.html)
