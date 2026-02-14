#!/bin/bash

START_TIME=$SECONDS

# This bash script "get_ref_for_mmpbsa.sh" is used to create the input files as the reference for running a MMPBSA job.
# This script has been successfully tested in the Sapelo2@GACRC.
# To run it, you may need to change the INPUT section in this script.

# INPUT
# -----

scripts_dir='/home/xg69107/program/mmpbsa_tutorial/scripts'
export GMXLIB="$scripts_dir/gmxff"
protein_ff="amber14sb_OL15"

# These should be installed
gmx="/home/xg69107/program/anaconda/anaconda3/envs/gmxMMPBSA/bin.AVX2_256/gmx"
acpype="/home/xg69107/program/anaconda/anaconda3/envs/gmxMMPBSA/bin/acpype" # run it in the gmxMMPBSA environment
obabel="/home/xg69107/program/anaconda/anaconda3/envs/gmxMMPBSA/bin/obabel"
python="/home/xg69107/program/anaconda/anaconda3/bin/python"


# INFO
# ----
print_help() {
    echo ""
    echo "Usage: bash get_ref_for_mmpbsa.sh --input_pdb FILE [--work_dir DIR] [--ref_dir DIR]"
    echo ""
    echo "Required:"
    echo "  --input_pdb     PDB file containing protein (chain A) and ligand (chain B), without hydrogens"
    echo ""
    echo "Optional arguments:"
    echo "  --work_dir      Working directory (default: current directory)"
    echo "  --ref_dir       Directory to save the reference structures (default: work_dir)"
    echo "                  Note: If the ref_dir is empty, the input pdb is considered as a reference;"
    echo "                  If the ref_dir has the ref structures, then the input pdb will add hydrogens based on the ref structures, and create a new input_pdbH.pdb."
    echo "  -h, --help      Show this help message and exit"
    echo ""
    exit 0
}

# Default Values
default_work_dir=$(pwd)
work_dir=$default_work_dir
ref_dir=$work_dir
has_ref_dir="false"

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --input_pdb) input_pdb="$2"; shift ;;
        --work_dir) work_dir="$2"; shift ;;
        --ref_dir) ref_dir="$2"; shift ;;
        -h|--help) print_help ;;
        *) echo "❌ Unknown parameter: $1"; print_help ;;
    esac
    shift
done

# Check $input_pdb
if [ -z "$input_pdb" ]; then
    echo "❌ Error: --input_pdb is required."
    print_help
fi

# Convert $input_pdb to full path
[[ "$input_pdb" != /* ]] && input_pdb="$PWD/$input_pdb"

# Validate $input_pdb
if [ ! -f "$input_pdb" ]; then
    echo "❌ Error: $input_pdb must be a valid file."
    print_help
fi
input_pdb_base="${input_pdb##*/}" # e.g., af3.pdb
input_pdb_basename="${input_pdb_base%.*}" # e.g., af3

# Convert work_dir to full path
[[ "$work_dir" != /* ]] && work_dir="$default_work_dir/$work_dir"

# Validate $work_dir
if [ ! -d "$work_dir" ]; then
    echo "❌ Error: work_dir does not exist: $work_dir"
    exit 1
fi

# Convert ref_dir to full path
[[ "$ref_dir" != /* ]] && ref_dir="$default_work_dir/$ref_dir"

# Validate $ref_dir
if [ ! -d "$ref_dir" ]; then
    echo "❌ Error: ref_dir does not exist: $ref_dir"
    exit 1
fi

# OPTIONAL (you may modify this section, but do not have to, except you know what you are doing)
# --------

#
# Starting
echo "# Creating the reference structures >>"
echo ""

# Go to the $work_dir directory
echo "# Go to the $work_dir directory"
echo "$ cd $work_dir"
        cd $work_dir
echo ""

if [ -d "$work_dir" ] && [ "$(ls -A "$work_dir")" ]; then
    echo "⚠️  Warning: Working directory already exists and is not empty:"
    echo "   → $work_dir"
    echo "   Existing data may be overwritten."
else
    echo "✅ All data will be saved into this working directory:"
    echo "   - $work_dir"
fi
echo ""

ref_proteinH_pdb="$ref_dir/ref_proteinH.pdb"
ref_proteinH_mol2="$ref_dir/ref_proteinH.mol2"
ref_ligandH_pdb="$ref_dir/ref_ligandH.pdb"
ref_ligandH_mol2="$ref_dir/ref_ligandH.mol2"

# Check if both files exist in the ref directory
if [[ -f "$ref_ligandH_pdb" && -f "$ref_ligandH_mol2" && -f "$ref_proteinH_pdb" && -f "$ref_proteinH_mol2" ]]; then
    has_ref_dir=true
else
    has_ref_dir=false
fi

# Case 1: create a hydrogen-added structure
if [ "$has_ref_dir" == "true" ]; then
    echo "# Case 1: Create a hydrogen-added structure"
    # Protein
    echo "$ awk 'substr($0, 22, 1) == "A"' $input_pdb > x_prot.pdb"
            awk 'substr($0, 22, 1) == "A"' $input_pdb > x_prot.pdb # Native protein
    echo ""

    echo "$ $gmx pdb2gmx -f x_prot.pdb -o x_protH_gmx.pdb -p x_protH_gmx.top -ff $protein_ff -water tip3p"
            $gmx pdb2gmx -f x_prot.pdb -o x_protH_gmx.pdb -p x_protH_gmx.top -ff $protein_ff -water tip3p
    echo ""

    echo "$ $python $scripts_dir/addh.py x_protH_gmx.pdb --ref_pdb $ref_proteinH_pdb --ref_mol2 $ref_proteinH_mol2 -o x_protH.pdb"
            $python $scripts_dir/addh.py x_protH_gmx.pdb --ref_pdb $ref_proteinH_pdb --ref_mol2 $ref_proteinH_mol2 -o x_protH.pdb
    echo ""

    # Ligand
    echo "$ awk 'substr($0, 22, 1) == "B"' $input_pdb > x_lig.pdb"
            awk 'substr($0, 22, 1) == "B"' $input_pdb > x_lig.pdb # Native ligand
    echo ""

    echo "$ $python $scripts_dir/addh.py x_lig.pdb --ref_pdb $ref_ligandH_pdb --ref_mol2 $ref_ligandH_mol2 -o x_ligH.pdb"
            $python $scripts_dir/addh.py x_lig.pdb --ref_pdb $ref_ligandH_pdb --ref_mol2 $ref_ligandH_mol2 -o x_ligH.pdb
    echo ""

    # Protein-Ligand
    echo "$python $scripts_dir/merge_2pdbs.py x_protH.pdb x_ligH.pdb -o x_modelH.pdb"
          $python $scripts_dir/merge_2pdbs.py x_protH.pdb x_ligH.pdb -o x_modelH.pdb
    echo ""

    echo "$gmx editconf -f x_modelH.pdb -o ${input_pdb_basename}H.pdb -bt cubic -d 5.0 -noc"
          $gmx editconf -f x_modelH.pdb -o ${input_pdb_basename}H.pdb -bt cubic -d 5.0 -noc
    echo ""

fi

# Case 2: creating the ref reference structures (the input reference pdb will be freely optimized)
if [ "$has_ref_dir" == "false" ]; then
    echo "# Case 2: Creating the ref reference structures"
    echo "cp $input_pdb ref_model.pdb"
          cp $input_pdb ref_model.pdb
    echo ""

    # Copy the additional required input files
    echo "# Copy the additional required mdp input files"
    echo "cp $scripts_dir/em_*.mdp $work_dir/"
          cp $scripts_dir/em_*.mdp $work_dir/
    echo ""
    echo "cp $scripts_dir/mmpbsa.in $work_dir/mmpbsa.in"
          cp $scripts_dir/mmpbsa.in $work_dir/mmpbsa.in
    echo ""

    # Extract the protein and ligand
    echo "$ awk 'substr($0, 22, 1) == "A"' ref_model.pdb > ref_protein.pdb"
            awk 'substr($0, 22, 1) == "A"' ref_model.pdb > ref_protein.pdb # Native protein
    echo ""
    echo "$ awk 'substr($0, 22, 1) == "B"' ref_model.pdb > ref_ligand.pdb"
            awk 'substr($0, 22, 1) == "B"' ref_model.pdb > ref_ligand.pdb # Native ligand
    echo ""

    # Add hydrogen atoms and save the ref protein and ligand structures as a reference
    # - Native Protein
    echo "$ $gmx pdb2gmx -f ref_protein.pdb -o ref_proteinH_ori.pdb -p ref_proteinH.top -ff $protein_ff -water tip3p"
            $gmx pdb2gmx -f ref_protein.pdb -o ref_proteinH_ori.pdb -p ref_proteinH.top -ff $protein_ff -water tip3p
    echo ""

    echo "$ echo 1 | $gmx genrestr -f ref_proteinH_ori.pdb -o posre.itp -fc 10000 10000 10000"
            echo 1 | $gmx genrestr -f ref_proteinH_ori.pdb -o posre.itp -fc 10000 10000 10000
    echo ""

    echo "$gmx editconf -f ref_proteinH_ori.pdb -o x_ref_proteinH.pdb -bt cubic -d 5.0"
          $gmx editconf -f ref_proteinH_ori.pdb -o x_ref_proteinH.pdb -bt cubic -d 5.0
    echo ""

    # steep-optimization
    echo "$gmx grompp -f em_steep_free.mdp -c x_ref_proteinH.pdb -r x_ref_proteinH.pdb -p ref_proteinH.top -o em_steep_free.tpr -maxwarn 1"
          $gmx grompp -f em_steep_free.mdp -c x_ref_proteinH.pdb -r x_ref_proteinH.pdb -p ref_proteinH.top -o em_steep_free.tpr -maxwarn 1
    echo ""

    echo "$gmx mdrun -nt 4 -v -deffnm em_steep_free"
          $gmx mdrun -nt 4 -v -deffnm em_steep_free
    echo ""

    # cg-optimization
    echo "$gmx grompp -f em_cg_free.mdp -c em_steep_free.gro -r x_ref_proteinH.pdb -p ref_proteinH.top -o em_cg_free.tpr -maxwarn 1"
          $gmx grompp -f em_cg_free.mdp -c em_steep_free.gro -r x_ref_proteinH.pdb -p ref_proteinH.top -o em_cg_free.tpr -maxwarn 1
    echo ""

    echo "$gmx mdrun -nt 4 -v -deffnm em_cg_free"
          $gmx mdrun -nt 4 -v -deffnm em_cg_free
    echo ""

    # lbfgs-optimization
    echo "$gmx grompp -f em_lbfgs_free.mdp -c em_cg_free.gro -r x_ref_proteinH.pdb -p ref_proteinH.top -o em_lbfgs_free.tpr -maxwarn 1"
          $gmx grompp -f em_lbfgs_free.mdp -c em_cg_free.gro -r x_ref_proteinH.pdb -p ref_proteinH.top -o em_lbfgs_free.tpr -maxwarn 1
    echo ""

    echo "$gmx mdrun -nt 4 -v -deffnm em_lbfgs_free"
          $gmx mdrun -nt 4 -v -deffnm em_lbfgs_free
    echo ""


    echo "echo -e "0\n0" | $gmx trjconv -f em_lbfgs_free.gro -s em_lbfgs_free.tpr -o em_lbfgs_free_mol.pdb -pbc mol -center -ur compact -dump 0"
          echo -e "0\n0" | $gmx trjconv -f em_lbfgs_free.gro -s em_lbfgs_free.tpr -o em_lbfgs_free_mol.pdb -pbc mol -center -ur compact -dump 0
    echo ""

    # alignment
    echo "$ $python $scripts_dir/align_pdb.py em_lbfgs_free_mol.pdb --ref ref_proteinH_ori.pdb --output x_ref_proteinH.pdb"
            $python $scripts_dir/align_pdb.py em_lbfgs_free_mol.pdb --ref ref_proteinH_ori.pdb --output x_ref_proteinH.pdb
    echo ""

    echo "$python $scripts_dir/update_pdb_coord.py x_ref_proteinH.pdb --ref ref_proteinH_ori.pdb -o ref_proteinH_emin.pdb"
          $python $scripts_dir/update_pdb_coord.py x_ref_proteinH.pdb --ref ref_proteinH_ori.pdb -o ref_proteinH_emin.pdb
    echo ""

    echo "cp ref_proteinH_emin.pdb ref_proteinH.pdb"
          cp ref_proteinH_emin.pdb ref_proteinH.pdb
    echo ""

    echo "$ $obabel -ipdb ref_proteinH.pdb -omol2 -O ref_proteinH.mol2"
            $obabel -ipdb ref_proteinH.pdb -omol2 -O ref_proteinH.mol2
    echo ""

    # - Native Ligand
    echo "$ $obabel ref_ligand.pdb -O x_ref_ligandH.pdb -p 7.4"
            $obabel ref_ligand.pdb -O x_ref_ligandH.pdb -p 7.4
    echo ""
    echo "$ $python $scripts_dir/merge_pdb.py ref_ligand.pdb x_ref_ligandH.pdb > ref_ligandH.pdb"
            $python $scripts_dir/merge_pdb.py ref_ligand.pdb x_ref_ligandH.pdb > ref_ligandH.pdb
    echo ""
    echo "$ $obabel -ipdb ref_ligandH.pdb -omol2 -O ref_ligandH.mol2"
            $obabel -ipdb ref_ligandH.pdb -omol2 -O ref_ligandH.mol2
    echo ""

    echo "# A quick ligand structural optimization using MMFF94"
    echo "$obabel -imol2 ref_ligandH.mol2 -omol2 -O x_ligandH.mol2 --minimize --ff MMFF94"
          $obabel -imol2 ref_ligandH.mol2 -omol2 -O x_ligandH.mol2 --minimize --ff MMFF94 # necessary for ACPYPE running
    echo "$python $scripts_dir/merge_mol2.py ref_ligandH.mol2 x_ligandH.mol2 > ligandH.mol2"
          $python $scripts_dir/merge_mol2.py ref_ligandH.mol2 x_ligandH.mol2 > ligandH.mol2 # update mol2 coordinates
    echo ""

    echo "# Running ACPYPE to generate ligand topology..."
    export OMP_NUM_THREADS=4
    ligandH_charge=$(awk '/@<TRIPOS>ATOM/{f=1;next} /@<TRIPOS>/{f=0} f && NF>=9 {s+=$9} END {printf "%d", s + 0.5*(s>0) - 0.5*(s<0)}' ligandH.mol2)
    echo "✅ Ligand net charge: $ligandH_charge"
    echo "$acpype -i ligandH.mol2 -c bcc -n $ligandH_charge"
          $acpype -i ligandH.mol2 -c bcc -n $ligandH_charge # AM1-BCC charge
    echo ""
   #echo "$acpype -i ligandH.mol2 -c gas -n $ligandH_charge"
   #      $acpype -i ligandH.mol2 -c gas -n $ligandH_charge # Gasteiger charge
   #echo ""
    cp ligandH.acpype/posre_ligandH.itp posre_ligandH.itp
    cp ligandH.acpype/ligandH_GMX.top ligandH_GMX.top
    cp ligandH.acpype/ligandH_GMX.itp ligandH_GMX.itp

    # - Native Protein-Ligand complex
    echo "$ $python $scripts_dir/merge_2pdbs.py ref_proteinH.pdb ref_ligandH.pdb -o x_ref_modelH.pdb"
            $python $scripts_dir/merge_2pdbs.py ref_proteinH.pdb ref_ligandH.pdb -o x_ref_modelH.pdb
    echo ""
    echo "$ $gmx editconf -f x_ref_modelH.pdb -o ref_modelH.pdb -bt cubic -d 5.0 -noc"
            $gmx editconf -f x_ref_modelH.pdb -o ref_modelH.pdb -bt cubic -d 5.0 -noc
    echo ""
    echo "$ $python $scripts_dir/merge_2tops.py ref_proteinH.top ligandH_GMX.top > ref_modelH.top"
            $python $scripts_dir/merge_2tops.py ref_proteinH.top ligandH_GMX.top > ref_modelH.top
    echo ""

fi

# Remove the temporary files
echo "$ rm -f \#* x_*"
#       rm -f \#* x_*
echo ""

# Go back to the current directory
echo "# Go back to the current directory"
echo "$ cd $default_work_dir"
        cd $default_work_dir
echo ""

END_TIME=$SECONDS
ELAPSED_TIME=$((END_TIME - START_TIME))
echo "$(date '+%Y-%m-%d %H:%M:%S') Time taken for get_ref_for_af3vinammpbsa.sh: $ELAPSED_TIME seconds"
echo ""

