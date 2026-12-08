#!/usr/bin/env bash
# Run all experiments. Rendered notebooks are written to output/.
set -euo pipefail

# Operating characteristic sweep across all threshold-based methods.
for a in 0.05 0.1 0.2; do
  python run_notebooks.py notebooks/window_cal.ipynb --alpha "$a" --save_per_ride # online per-window score, calibrated threshold
  python run_notebooks.py notebooks/full_cal.ipynb --alpha "$a" --save_per_ride # full-ride score, single end-of-ride decision
  python run_notebooks.py notebooks/jump_ville.ipynb --alpha "$a" # jumper with Ville threshold
  python run_notebooks.py notebooks/jump_cal.ipynb --alpha "$a" # jumper with per-ride recalibrated threshold
done

# Robustness: scripted launch (first 10 s) dropped, paired with window_cal at alpha 0.05
python run_notebooks.py notebooks/window_cal.ipynb --alpha 0.05 --skip_s 10 --save_per_ride

# Paired detection differences at alpha 0.05 (clustered bootstrap over participants)
python run_notebooks.py notebooks/paired_diff.ipynb --base window_cal_alpha_0.05 --other full_cal_alpha_0.05
python run_notebooks.py notebooks/paired_diff.ipynb --base window_cal_alpha_0.05 --other window_cal_alpha_0.05_skip_s_10

# Collect results to single CSV
python collect_results.py --output_dir output
