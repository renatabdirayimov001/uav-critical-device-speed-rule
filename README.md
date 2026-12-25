# Critical-device speed rule for UAV-assisted IoT data collection

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25622394.svg)](https://doi.org/10.5281/zenodo.25622394)

MATLAB simulation code, trained networks and results for the manuscript "A Critical-Device Speed Rule With Guaranteed Route Completion for UAV-Assisted IoT Data Collection".

A UAV flies a fixed 2 km route and collects packets from 100 ground devices. In each 50 m segment the rule sets the highest speed that the most demanding reachable device ahead still allows. An energy guard keeps enough battery to finish the route when the wind speed stays within a known bound.

## Files

| Path | Content |
|---|---|
| `speed_rule_v2.m` | complete simulation: model, rule, guard, baselines, training, experiments |
| `results/v2_all_results.mat` | results of all 60 cases, one row per realization, and the 9 trained networks |
| `analysis/service_and_energy.py` | service gain at equal energy, energy gap at equal service, bootstrap intervals |
| `analysis/compare_curves.py` | comparison of the rule with the other adaptive methods over a range of energies |
| `analysis/tight_bound.m` | test of the battery bound with worst-case wind (Octave) |

Version 1.0.0 contains the earlier model without the energy for accelerating. The manuscript uses version 2.

## Run

MATLAB R2019b or later, no toolboxes.

```matlab
speed_rule_v2('all',1)   % quick check
speed_rule_v2            % full run, repeat the command until ALL DONE appears
```

Progress is saved every 25 realizations. The program stops by itself after about 11 minutes because of the session limit of MATLAB Online, and continues when it is started again. Parts can be run alone:

| Part | Experiment | Realizations | Seeds |
|---|---|---|---|
| `train` | nine double deep Q-networks | 6000 episodes each | runs 1 to 9 |
| `main` | nine scenarios | 300 | 31001 to 31300 |
| `sens` | sensitivity | 100 | 32001 to 32100 |
| `stress` | small batteries, permanent headwind | 200 | 33001 to 33200 |
| `flights` | link maps from measured flights and shifted maps | 200 | 36001 to 36200 |
| `spread` | strength of regional differences | 200 | 37001 to 37200 |

## Analysis

```
pip install -r requirements.txt
cd analysis
python service_and_energy.py ../results/v2_all_results.mat
python compare_curves.py ../results/v2_all_results.mat
```

## Measured data

The part `flights` needs `measured_flights.csv`, which is **not included**: it is derived from AERPAW Dataset-18 (public, https://doi.org/10.5061/dryad.wh70rxx06) and AERPAW Dataset-24 (Dryad identifier 10.5061/dryad.6wwpzgnbd, assigned but not yet released on 25 December 2026; the data can be requested from its authors). Without the file this part is skipped and 57 of the 69 files (networks and cases) are computed. The results of this part are in `results/`. The measured values themselves are removed from the results file.

The file has 1293 rows (5 m steps along the route) and 18 columns: for each of six cases, the residual in dB of learning flight 1, learning flight 2 and the test flight after the distance trend is removed.

## Citation

R. Abdirayimov, "Critical-device speed rule with guaranteed route completion for UAV-assisted IoT data collection: simulation code and results," version 2.0.0, Zenodo, 2026. https://doi.org/10.5281/zenodo.25622394

## License

MIT, see `LICENSE`. The license does not cover the AERPAW measurements.
