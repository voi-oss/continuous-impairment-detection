# Continuous Impairment Detection

<p align="center">
  <a href="https://arxiv.org/abs/2610.11783"><img src="https://img.shields.io/badge/arXiv-2610.11783-b31b1b?style=flat-square" alt="arXiv 2610.11783"/></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Code%20License-MIT-green?style=flat-square" alt="Code License"/></a>
  <a href="LICENSE-CC-BY-4.0.txt"><img src="https://img.shields.io/badge/Data%20License-CC%20BY%204.0-orange?style=flat-square" alt="Data License"/></a>
  <img src="https://img.shields.io/badge/Python-3.10-yellow?style=flat-square" alt="Python 3.10"/>
</p>

Code and data to reproduce the results from ["Continuous Alcohol-Impairment Detection in E-Scooter Riders with False-Alarm Control"](https://arxiv.org/abs/2610.11783) (arXiv preprint).

Rather than testing the rider before the trip, the detector monitors the scooter's lateral acceleration while the ride is underway and raises an alarm as soon as sufficient evidence of impairment is seen, with a provable bound on the false-alarm rate. It is evaluated on 116 rides by 25 participants, each riding sober and at two target blood alcohol concentrations (the 141 rides in the dataset, minus each rider's first sober ride, used only as reference), and can run in real time on an STM32 microcontroller.

## Table of Contents
- [Continuous Impairment Detection](#continuous-impairment-detection)
  - [Table of Contents](#table-of-contents)
  - [Setup](#setup)
  - [Experiments](#experiments)
  - [Methods](#methods)
  - [False-alarm guarantee](#false-alarm-guarantee)
  - [Results](#results)
  - [On-device latency (STM32)](#on-device-latency-stm32)
  - [Paper](#paper)
  - [How to cite](#how-to-cite)


## Setup
The data in `data/` is tracked with [Git LFS](https://git-lfs.com), so install it before cloning:

```bash
git lfs install
git clone git@github.com:voiapp/online-impairment-detection.git
cd online-impairment-detection
```

If you cloned without LFS, the `.parquet` files will be small text pointers instead of real data; run `git lfs install && git lfs pull` in the clone to fetch them.

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
pre-commit install
```

## Experiments
Run all experiments. Rendered notebooks are written to `output/`, and the glued values are collected into `output/results.csv`:

```bash
./run_experiments.sh
```

Precomputed results (rendered notebooks and `results.csv`) are available in `results/`.

## Methods
Each ride is scored from permutation entropy of the lateral acceleration (centered on the rider's
first sober ride and, for the online detectors, scaled by that ride's window standard deviation),
evaluated leave-one-participant-out. The detectors differ only in how the
per-ride score is turned into an alarm:

- **`window_cal` (headline)** — online per-window score with a calibrated threshold at
  target FAR $\alpha$.
- **`full_cal`** — single end-of-ride decision with a conformal-calibrated threshold at $\alpha$ (no
  detection time).
- **`jump_ville`** — betting martingale (Simple Jumper) on conformal p-values, Ville threshold $\log(1/\alpha)$.
- **`jump_cal`** — same martingale, recalibrated as in `window_cal`.

## False-alarm guarantee

The calibrated detectors (`window_cal`, `jump_cal`) get an anytime-valid FAR bound (approximate for `jump_cal`, whose calibration rides are scored jackknife-style, leaving their own rider out). Each ride is summarized by the peak of its score over the ride, and the threshold is the empirical $(1-\alpha)$ quantile of the peaks over sober calibration rides. Under exchangeability, a crossing at any step means the peak crosses, which lifts the single-test-point bound of inductive conformal prediction (ICP) to every step of the ride.

## Results
**False-alarm control** (Sober FAR `[95% CI]`, ideal = $\alpha$). Only the calibrated detectors
keep FAR within the bound; the Ville baseline exceeds it.

| method     | $\alpha=0.05$    | $\alpha=0.10$    | $\alpha=0.20$    |
| ---------- | ---------------- | ---------------- | ---------------- |
| window_cal | 0.05 [0.00–0.16] | 0.10 [0.00–0.25] | 0.20 [0.05–0.38] |
| full_cal   | 0.05 [0.00–0.15] | 0.10 [0.00–0.24] | 0.20 [0.05–0.40] |
| jump_cal   | 0.05 [0.00–0.16] | 0.10 [0.00–0.23] | 0.20 [0.05–0.38] |
| jump_ville | 0.75 [0.55–0.94] | 0.85 [0.67–1.00] | 0.95 [0.83–1.00] |

**Detection rate + time** among the FAR-controlling methods ($\alpha=0.05$; `[ ]` = 95% CI, `( )` = IQR).

| method     | High DR [95% CI] | High time, s (IQR) | Low DR [95% CI]  | Low time, s (IQR) |
| ---------- | ---------------- | ------------------ | ---------------- | ----------------- |
| window_cal | 0.61 [0.43–0.78] | 10 (10–24)         | 0.38 [0.22–0.56] | 20 (10–22)        |
| full_cal   | 0.67 [0.51–0.81] | —                  | 0.24 [0.12–0.36] | —                 |
| jump_cal   | 0.17 [0.04–0.33] | 56 (55–58)         | 0.04 [0.00–0.10] | 61 (57–65)        |

The online `window_cal` does not differ significantly from the end-of-ride `full_cal` (paired
difference `window_cal − full_cal`, High −0.07 [−0.28, 0.15], Low +0.14 [−0.04, 0.34]), while
raising alarms at a median of 10–20 s instead of at the end of the ride.

## On-device latency (STM32)
The `window_cal` detection cycle ported to bare metal — STM32CubeIDE project in `stm32/` (app logic in `stm32/Core/Src/main.c`). Per-cycle latency over 1000 timed cycles:

```
per-cycle latency: mean=38.92 ms  std=0.50 ms  min=38 ms  max=40 ms
```

Configuration:

| Item         | Value                                                                                  |
| ------------ | -------------------------------------------------------------------------------------- |
| Board / MCU  | NUCLEO-H533RE — STM32H533RET6 (Cortex-M33, single-precision FPU)                       |
| System clock | 32 MHz (HSI ÷2, no PLL — default reset clock), ICACHE enabled                          |
| Toolchain    | STM32CubeIDE 1.19.0, STM32Cube FW_H5 V1.5.1                                            |
| Workload     | `N_CYCLES=1000`, `PE_W=1000`, `PE_S=100`; timing via `HAL_GetTick()` (1 ms resolution) |

## Paper
The preprint is available on arXiv: [https://arxiv.org/abs/2610.11783](https://arxiv.org/abs/2610.11783).

## How to cite

If you use this code, data, or ideas in your work, please cite:

```bibtex
@misc{capuccini2026inridealcoholimpairmentdetectionescooterists,
      title={Continuous Alcohol-Impairment Detection in E-Scooter Riders with False-Alarm Control},
      author={Marco Capuccini and Rahul Rajendra Pai},
      year={2026},
      eprint={2610.11783},
      archivePrefix={arXiv},
      primaryClass={cs.LG},
      url={https://arxiv.org/abs/2610.11783},
}
```
