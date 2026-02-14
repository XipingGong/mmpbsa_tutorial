#!/usr/bin/env python3
# merge_mol2.py
#
# Usage:
#   python merge_mol2.py ref.mol2 new.mol2 > output.mol2
#
# Output:
#   - coordinates (x,y,z) from new.mol2
#   - other atom fields + all other sections from ref.mol2
# Check:
#   - atom count must match
#   - atom_id and atom_name must match for each atom line

import sys

ATOM_TAG = "@<TRIPOS>ATOM"

def get_atom_block(lines):
    try:
        s = next(i for i, l in enumerate(lines) if l.strip() == ATOM_TAG)
    except StopIteration:
        raise SystemExit(f"ERROR: missing {ATOM_TAG}")

    e = len(lines)
    for j in range(s + 1, len(lines)):
        if lines[j].startswith("@<TRIPOS>"):
            e = j
            break

    atom_lines = [l for l in lines[s + 1:e] if l.strip()]
    return s, e, atom_lines

def fmt_atom(cols):
    """
    Standard-ish MOL2 ATOM formatting:
      atom_id  atom_name      x         y         z   atom_type  subst_id subst_name   charge  [extra...]
    """
    atom_id    = int(cols[0])
    atom_name  = cols[1]
    x          = float(cols[2])
    y          = float(cols[3])
    z          = float(cols[4])
    atom_type  = cols[5]
    subst_id   = cols[6] if len(cols) > 6 else "1"
    subst_name = cols[7] if len(cols) > 7 else "LIG"
    charge     = float(cols[8]) if len(cols) > 8 else 0.0
    extra      = cols[9:] if len(cols) > 9 else []

    line = (
        f"{atom_id:>7d} "
        f"{atom_name:<4s} "
        f"{x:>10.4f} {y:>10.4f} {z:>10.4f} "
        f"{atom_type:<6s} "
        f"{subst_id:>3s} "
        f"{subst_name:<8s} "
        f"{charge:>10.4f}"
    )
    if extra:
        line += " " + " ".join(extra)
    return line + "\n"

def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: python merge_mol2.py ref.mol2 new.mol2 > output.mol2")

    ref_path, new_path = sys.argv[1], sys.argv[2]
    ref_lines = open(ref_path, "r").readlines()
    new_lines = open(new_path, "r").readlines()

    ref_s, ref_e, ref_atoms = get_atom_block(ref_lines)
    new_s, new_e, new_atoms = get_atom_block(new_lines)

    if len(ref_atoms) != len(new_atoms):
        raise SystemExit(f"ERROR: atom count mismatch: ref={len(ref_atoms)} new={len(new_atoms)}")

    merged_atoms = []
    for i, (rline, nline) in enumerate(zip(ref_atoms, new_atoms), start=1):
        rcols = rline.split()
        ncols = nline.split()

        # check first two columns: atom_id and atom_name
        if rcols[0] != ncols[0] or rcols[1][0] != ncols[1][0]:
            raise SystemExit(
                f"ERROR: atom mismatch at atom {i}\n"
                f"  ref: {rline.rstrip()}\n"
                f"  new: {nline.rstrip()}\n"
                f"  ref_id/name=({rcols[0]}, {rcols[1]}) new_id/name=({ncols[0]}, {ncols[1]})"
            )

        # take coords from new, keep the rest from ref
        rcols[2], rcols[3], rcols[4] = ncols[2], ncols[3], ncols[4]
        merged_atoms.append(fmt_atom(rcols))

    # output: ref template, but replace ATOM block
    out = []
    out.extend(ref_lines[:ref_s + 1])  # include @<TRIPOS>ATOM line
    out.extend(merged_atoms)
    out.extend(ref_lines[ref_e:])      # rest of ref (BOND, etc.)
    sys.stdout.writelines(out)

if __name__ == "__main__":
    main()

