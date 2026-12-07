# OpenSCAD Agent

This project provides Claude Code skills for creating, iterating, and validating OpenSCAD 3D models for 3D printing.

## Complete Workflow

The skills form a pipeline from idea to print-ready model:

```
1. /openscad     →  Create versioned .scad files
2. /preview-scad →  Render to PNG, visually verify
3. /export-stl   →  Convert to STL with geometry validation
```

## Available Skills

### `/openscad` - Create Versioned 3D Models

Creates versioned OpenSCAD files with automatic version numbering and preview rendering.

**Workflow:**
1. Use `version-scad.sh <name>` to find the next version number
2. Write the .scad file with that version (e.g., `piano_001.scad`)
3. Render to PNG with matching version (e.g., `piano_001.png`)
4. Compare with previous versions to evaluate changes
5. Iterate until the design meets requirements

### `/preview-scad` - Render OpenSCAD to PNG

Renders .scad files to PNG images for visual verification. Use this to see what the model looks like and catch issues early.

### `/export-stl` - Export to STL with Validation

Converts finalized OpenSCAD designs to STL format and flags the geometry warnings OpenSCAD reports:
- Non-manifold geometry (holes in mesh)
- Self-intersecting shapes
- Degenerate faces
- Any other OpenSCAD warning

It does not inspect the mesh itself, so PASSED means OpenSCAD reported no warnings.

**When to use:** After iterating on the design and confirming it looks right in previews.

## Where Models Go

Each design project lives in its own folder, `models/<project>/` (e.g. `models/phone_stand/`). Create the folder if
needed, `cd` into it, and run all skill scripts from there, so the `.scad`, `.png` and `.stl` files are read and
written in that folder. Never put model files in the repository root. The `models/` folder is gitignored, so model
files are never committed to this repository.

## File Naming Convention

```
<model-name>_<version>.scad  →  <model-name>_<version>.png  →  <model-name>_<version>.stl
```

- Use underscores in model names
- Use 3-digit zero-padded version numbers (001, 002, etc.)
- Each version gets matching .scad and .png files; only the final version is exported to .stl (the examples below show the full chain for one version)

Examples:
- `phone_stand_001.scad` → `phone_stand_001.png` → `phone_stand_001.stl`
- `gear_002.scad` → `gear_002.png` → `gear_002.stl`

## Iterative Design Process

When creating 3D models:

1. **Start simple** - Create a basic version first
2. **Render and inspect** - Always preview after changes
3. **Compare versions** - Read both current and previous PNGs to see what changed
4. **Document changes** - Tell the user what improved between versions
5. **Export when ready** - Only export to STL once the design looks correct
6. **Check validation** - Review geometry warnings and fix if needed

## Printability Guidelines

Starting points for functional parts. Values the user has measured on their own printer take precedence. The full
guide, with notes per part type, materials and sources, is the openscad skill's `references/design-practices.md`;
read it before starting a new model.

- **Real dimensions first**: ask for measured sizes of anything the part must fit; measure tapers at two points
- **Walls**: at least two extrusion widths (about 0.8mm); load-bearing walls about 1.2-2mm (3+ perimeters). A single
  0.4mm line prints but is not a functional wall
- **Orientation**: put bending and tension along the layers, not across them; state the intended print orientation
- **Clearance per side**: press fit 0-0.1mm, snug removable 0.1-0.2mm, sliding 0.3-0.5mm; holes need extra allowance
- **Horizontal holes**: teardrop profile with a 45° top
- **Bottom edges and hole bottoms**: 0.3-0.5mm 45° chamfer against elephant foot
- **Overhangs**: keep at or under 45°; chamfers, not fillets, on downward-facing edges
- **Bridging**: Short bridges (<10mm) print better
- **Load points**: fillet inside corners; stiffen with ribs and gussets rather than thickness
- **Connected parts**: All geometry must be connected or touching the bed
- **Manifold geometry**: All shapes must be closed solids (no holes in mesh)

## OpenSCAD Tips

- Put key dimensions and a `clearance` variable at the top of the file as named variables
- Use `$fa = 1; $fs = 0.4;` for curve smoothness rather than a low global `$fn`
- Let cutting shapes in `difference()` extend a small named `eps` past the surfaces they cut
- Use `module` to create reusable components, e.g. teardrop holes, bottom chamfers and nut traps
- Use `difference()` to subtract shapes, `union()` to combine
- Use `translate()`, `rotate()`, `scale()` for positioning
- Use `hull()` for organic shapes and smooth transitions
- Use `minkowski()` for rounded edges (but it's slow)
- Always use `union()` when combining overlapping shapes to avoid self-intersection
