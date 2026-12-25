# Critical-device speed rule for UAV-assisted IoT data collection

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25622395.svg)](https://doi.org/10.5281/zenodo.25622395)

MATLAB simulation code, trained networks and results for the manuscript "A Critical-Device Speed Rule With Guaranteed Route Completion for UAV-Assisted IoT Data Collection".

A UAV flies a fixed 2 km route and collects packets from 100 ground devices. In each 50 m segment the rule sets the highest speed that the most demanding reachable device ahead still allows. An energy guard keeps enough battery to finish the route when the wind speed stays within a known bound.

## Files

| Path | Content |
|---|---|
| `aeadc_rule.m` | complete simulation: model, rule, guard, baselines, experiments |
| `final_train/` | three trained double deep Q-networks (baseline) |
| `results/q1_all_results.mat` | results of all 52 cases, one row per realization |
| `analysis/energy_gap.py` | energy gap to constant speed at equal service, bootstrap intervals |
| `analysis/paired_differences.py` | paired differences between methods |

## Run

MATLAB R2019b or later, no toolboxes.

```matlab
aeadc_rule('all',1)   % quick check
aeadc_rule            % full run, repeat the command until ALL DONE appears
```

Progress is saved every 25 realizations. The program stops by itself after about 11 minutes because of the session limit of MATLAB Online, and continues when it is started again. Parts can be run alone:

| Part | Experiment | Realizations | Seeds |
|---|---|---|---|
| `main` | eight scenarios | 300 | 21001 to 21300 |
| `spread` | strength of regional differences | 200 | 27001 to 27200 |
| `flights` | link maps from measured flights | 200 | 26001 to 26200 |
| `stress` | small batteries | 200 | 23001 to 23200 |
| `sens` | sensitivity | 100 | 22001 to 22100 |

## Analysis

```
pip install -r requirements.txt
cd analysis
python energy_gap.py ../results/q1_all_results.mat
python paired_differences.py ../results/q1_all_results.mat
```

## Measured data

The part `flights` needs `measured_flights.csv`, which is **not included**: it is derived from AERPAW Dataset-18 (public, https://doi.org/10.5061/dryad.wh70rxx06) and AERPAW Dataset-24 (Dryad identifier 10.5061/dryad.6wwpzgnbd, assigned but not yet released on 25 December 2026; the data can be requested from its authors). Without the file this part is skipped and 43 of the 52 cases are computed. The results of this part are in `results/`. The measured values themselves are removed from the results file.

The file has 1293 rows (5 m steps along the route) and 18 columns: for each of six cases, the residual in dB of learning flight 1, learning flight 2 and the test flight after the distance trend is removed.

## Citation

R. Abdirayimov, "Critical-device speed rule with guaranteed route completion for UAV-assisted IoT data collection: simulation code and results," version 1.0.0, Zenodo, 2026. https://doi.org/10.5281/zenodo.25622395

## License

MIT, see `LICENSE`. The license does not cover the AERPAW measurements.
