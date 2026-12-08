# MERRA-2 Atmospheric Analysis: 2026 Southwest Monsoon Onset and a Drone Go/No-Go Advisor

**Status:** complete. 118/118 automated tests passing, 12 of 12 requirements verified, 16/16 SIL scenarios passing. Full results in the [test report](docs/TEST_REPORT.md).

---

## Project Overview

**What it is.** An automated MATLAB pipeline that downloads, validates and analyzes NASA MERRA-2 atmospheric reanalysis data for the U.S. Southwest (30-40°N, 115-105°W), and applies the results in a simple drone flight go/no-go advisor.

**The problem it addresses.** In July 2026, Phoenix went from extreme heat to its first monsoon storms within a week: the first measurable rain fell at 1:13 AM on July 13, and severe thunderstorms with dust-storm and flash-flood warnings hit on the evening of July 14. The project asks whether NASA's global reanalysis shows the monsoon moisture arriving before the storms, how the atmosphere changed in time, across the region and with height, and what those conditions meant for small drone operations.

**Why it was developed.** To build a portfolio project that demonstrates data analysis, automation, workflow documentation and systems engineering on real, large, multidimensional scientific data: about 1.4 million values per variable per week, across 72 vertical levels.

---

## Objectives

**Science objectives**
- Determine whether moisture over Phoenix increased before the first monsoon rain (July 8-14, 2026).
- Characterize how the atmosphere changed over time, across the region, and with height during monsoon onset.
- Identify unusual (anomalous) conditions and relate them to the storm days.

**Engineering objectives**
- Build a reproducible pipeline that rebuilds every result from raw data with one command.
- Define numbered requirements (DR-01 to DR-12) and verify each one with automated, traceable tests.
- Develop a go/no-go advisor with explained decisions and fail-safe behavior, tested with software-in-the-loop (SIL) scenarios.
- Validate model output against an independent observation, and document anomalies and limitations honestly.
- Export results as figures, an Excel workbook, CSVs and a generated test report.

**Personal objectives**

I wanted to work with a large, multidimensional scientific dataset (millions of values across time, space and 72 altitude levels) and turn it into findings that are useful, not just plotted. My goals were to strengthen my MATLAB skills, build a more rigorous approach to data analysis, and gain experience developing and verifying an automated engineering system: writing requirements, testing against them, and documenting what failed as well as what worked.

I also wanted to explore how scientific data can support operational decisions, an interest that connects to my minor in Human Systems Engineering. That led to the drone go/no-go advisor and to its most important lesson: a system can meet every requirement and still miss the hazard that matters.

**Technical Skills**
1. Data Analysis
2. Systems Engineering
3. Requirements Tracking
4. Test Plan Development
5. Verification and Validation Testing
6. Automation (MATLAB)
7. Data Visualization and Reporting
8. Workflow Documentation
9. Version Control (Git/GitHub)

| ID | Requirement |
|---|---|
| DR-01 | Import MERRA-2 NetCDF files and display their metadata |
| DR-02 | Filter data by time, latitude/longitude and vertical level |
| DR-03 | Detect and handle missing or invalid values |
| DR-04 | Compute descriptive statistics and derived variables |
| DR-05 | Analyze temporal, spatial and vertical patterns |
| DR-06 | Flag anomalies using z-score and IQR methods |
| DR-07 | Generate figures automatically |
| DR-08 | Export results to Excel and CSV |
| DR-09 | Provide a menu interface with input validation |
| DR-10 | Produce a go/caution/no-go decision from wind, temperature and density altitude |
| DR-11 | Return NO-GO when advisor inputs are missing or invalid |
| DR-12 | Report the reason(s) behind each decision |

---

## Methodology / Engineering Approach

### Pipeline

```
download_merra2 -> load_merra2 -> validate_merra2 -> analysis ----------> make_figures (8 figures)
 (OPeNDAP, per-    (8 days -> one   (valid ranges,    statistics,           export_report (Excel, 14 sheets + CSVs)
  variable, retry)  dataset, local   missing data)     time / space /        write_test_report (docs/TEST_REPORT.md)
                    days, height                       height, anomalies,
                    above ground)                      go/no-go advisor
```

`run_all` executes all seven stages in order. A **quality gate** blocks the figures and reports if any test fails, so published outputs always come from code that passed its tests.

### Data acquisition and preparation
- **Dataset:** MERRA-2 M2I3NVASM v5.12.4 (3-hourly, 0.625° x 0.5°, 72 model levels). Variables: temperature, winds (U, V), specific and relative humidity, vertical velocity (OMEGA), layer height and pressure, surface pressure and surface geopotential.
- **Download:** scripted OPeNDAP requests with retries and file validation. Full multi-variable requests failed with HTTP 500/502; a one-change-per-test diagnostic isolated the cause, and the fix was one request per variable, merged locally ([data log](docs/data_log.md), Issue 1).
- **Import:** eight UTC days merged into one dataset, converted to complete Phoenix local days (UTC-7), with height above ground derived from layer height and surface elevation.
- **Validation of inputs:** documented valid physical ranges per variable; 11.5 million values checked, 0 flagged.

### Analyses and calculations
| Analysis | Method |
|---|---|
| Derived variables | Wind speed and direction (meteorological convention), unit conversions |
| Descriptive statistics | Mean, median, spread, percentiles; **circular mean** for wind direction (the mean of 350° and 10° is 0°, not 180°) |
| Precipitable water | Column integral of specific humidity over pressure, (1/g)∫q dp |
| Time analysis | Phoenix time series and daily heating cycle |
| Spatial analysis | Before/after maps (Jul 8-9 vs Jul 13-14) with mid-level winds |
| Vertical analysis | Phoenix profiles against height above ground |
| Anomaly detection | z-score (\|z\| > 3) and IQR (1.5 x IQR), after removing the daily cycle |
| Density altitude | International Standard Atmosphere, with humidity via virtual temperature |
| Go/no-go advisor | GO / CAUTION / NO-GO per factor (wind, temperature, density altitude); overall = worst factor; reasons reported; missing data fails safe to NO-GO |

### Verification and validation
| Method | Purpose |
|---|---|
| Unit tests (`matlab.unittest`), tagged with requirement IDs | Each function behaves as specified; coverage matrix built automatically |
| Known-answer tests | e.g., a 3-4-5 wind gives 5 m/s; standard-atmosphere conditions give density altitude = true altitude |
| Planted-fault and boundary tests | Injected NaNs, fill values and outliers are caught; values exactly at limits fall on the specified side |
| Independent reference | z-score detection agrees with MATLAB's built-in `isoutlier` |
| SIL scenario tests | 16 scripted advisor cases in [`tests/scenarios/advisor_scenarios.csv`](tests/scenarios/advisor_scenarios.csv), including fail-safe cases |
| External validation (T-11) | Model precipitable water vs the Phoenix weather balloon |
| Test campaign | Suite grew from 18 to 118 tests, logged on every run |

---

## Tools & Technologies

| Tool | Use |
|---|---|
| **MATLAB R2024b** | All analysis, the advisor, figures, menu and pipeline |
| MATLAB Unit Testing Framework | 118 automated tests with requirement tags |
| Statistics and Machine Learning Toolbox | Percentiles, correlation, outlier cross-check |
| Mapping Toolbox | State borders on maps |
| **NASA Earthdata / GES DISC OPeNDAP** | Data access (token-based authentication) |
| **NetCDF-4** | Source data format |
| **Microsoft Excel** | 14-sheet analysis report generated by MATLAB |
| CSV | Exports for the results dashboard |
| **Git and GitHub** | Version control; one commit per verified step |
| Markdown | Generated test report, anomaly report, data log |

---

## Repository Structure

```
merra2-atmos-analysis/
├── run_all.m                  One-command pipeline (7 stages, quality gate)
├── src/                       Functions and scripts
│   ├── download_merra2.m      Automated OPeNDAP download
│   ├── load_merra2.m          Import, local time, height above ground
│   ├── validate_merra2.m      Valid-range checks
│   ├── add_derived.m, describe_stats.m, precipitable_water.m, ...   Analysis functions
│   ├── detect_anomalies.m     z-score and IQR anomaly detection
│   ├── density_altitude.m     Standard-atmosphere density altitude
│   ├── go_no_go.m             Drone advisor; limits in advisor_settings.m
│   ├── make_figures.m         All 8 portfolio figures
│   ├── export_report.m        Excel workbook and CSVs
│   ├── write_test_report.m    Generates docs/TEST_REPORT.md
│   ├── merra2_menu.m          Command-window menu with input validation
│   └── run_phase*.m           Step-by-step development scripts (kept as a record)
├── tests/                     118 automated tests; scenarios/advisor_scenarios.csv
├── docs/
│   ├── TEST_REPORT.md         Traceability matrix, campaign history, SIL, validation
│   ├── AR-01_pw_validation.md Anomaly report for the validation failure
│   ├── data_log.md            Downloads, issues and decisions
│   └── data_dictionary.csv    Variables, units, dimensions
├── outputs/
│   ├── figures/               Generated figures
│   ├── exports/               Excel report; report/ holds CSVs for the dashboard
│   └── test_results/          Latest results, requirement coverage, campaign log
└── data/                      Not stored in the repo; see data/README.md
```

**How to run** (MATLAB R2022a or later, both toolboxes above, and a free [NASA Earthdata](https://urs.earthdata.nasa.gov) account with the GES DISC application authorized):

```matlab
% 1. Save an Earthdata token by itself in C:\Users\<you>\earthdata_token.txt (outside the project)
run(fullfile('src', 'download_merra2.m'))   % 2. Download 8 daily files (~32 MB)
run_all                                     % 3. Import, validate, test, figures, Excel, test report
addpath('src'); merra2_menu                 % 4. Explore interactively
```

---

## Results & Key Findings

### What was accomplished
- A pipeline that rebuilds every result from raw data in about one minute.
- **118/118 tests passing; all 12 requirements verified; 16/16 SIL scenarios passing.**
- 8 figures, a 14-sheet Excel report, CSV exports and a generated test report.

### What the analysis revealed

![Phoenix time series](outputs/figures/phx_timeseries.png)

1. **Moisture arrived before the rain.** Column moisture (precipitable water) over Phoenix rose from a daily mean of 27.5 mm to 41.8 mm, climbing from July 11, two days before the first rain.
2. **The whole region moistened.** Regional mean precipitable water rose from 21.2 to 30.7 mm; the share of the region above 1 inch went from 27% to 70%.
3. **The moist layer deepened.** At 7 km above Phoenix, specific humidity rose from 0.4 to 2.3 g/kg and relative humidity from 16% to 70%.
4. **The winds reversed aloft.** At 5 km the wind turned from northerly (358°) to east-southeasterly (114°) and strengthened from 3.9 to 10.0 m/s: the classic monsoon flow as high pressure moved north of Arizona.
5. **Afternoons cooled.** Phoenix highs (lowest model layer) fell from 41.7 °C to 37.0 °C.
6. **Storm-cooled air appeared as anomalies.** 60% of temperature anomalies fell on July 13-14, and 92% were unusually cold.

![Regional moisture before and after](outputs/figures/pw_maps_early_late.png)

*Precipitable water before (Jul 8-9), after (Jul 13-14), and the change. Arrows show winds at about 600 hPa on one shared scale.*

| | Before (Jul 8-9) | After (Jul 13-14) |
|---|---|---|
| Phoenix precipitable water | 27.1 mm | 41.8 mm |
| Regional mean precipitable water | 21.2 mm | 30.7 mm |
| Region above 1 inch | 27% | 70% |
| Wind at 5 km above Phoenix (from) | 358°, 3.9 m/s | 114°, 10.0 m/s |

### Drone advisor: verified, but not fully valid

![Phoenix advisor timeline](outputs/figures/advisor_phoenix_timeline.png)

At Phoenix, all six NO-GO decisions came from heat on July 8-11. Every advisor requirement passes its tests, so the system was *built right*. On July 14, however, it gave 5 GO and 0 NO-GO decisions, its best flying day of the week, and reported CAUTION at 5 PM, about an hour before severe storms arrived. No requirement covers thunderstorm risk, which is the difference between **verification** (built right) and **validation** (the right system).

### Validation result
| Test | Observed | Model | Difference | Criterion | Result |
|---|---|---|---|---|---|
| T-11: precipitable water vs Phoenix balloon, Jul 8 5 AM | 36.0 mm | 30.2 mm | -5.8 mm | ±5 mm | **FAIL** |

The criterion was kept unchanged and the failure documented in [AR-01](docs/AR-01_pw_validation.md): code error ruled out; likely causes are a single comparison, a sharp moisture gradient, point vs grid-cell averaging, and a possible model timing lag.

---

## Limitations

- **One week of data:** results describe this event, not climate trends.
- **Reanalysis, not observations:** MERRA-2 blends observations with a model.
- **Resolution:** 3-hourly snapshots and ~55 km grid cells miss short, local storm features such as gusts.
- **Near-surface values** come from the lowest model layer (~65 m above ground), so Phoenix temperatures run cooler than station readings.
- **Anomalies** are relative to each grid point's own week, so the strong dry-to-moist trend makes the start and end of the week look unusual.
- **The advisor** uses illustrative, conservative limits and does not detect thunderstorm hazards; it is an educational model, not an operational flight tool.

---

## Sources

**Data**
- Global Modeling and Assimilation Office (GMAO) (2015), *MERRA-2 inst3_3d_asm_Nv: 3d, 3-Hourly, Instantaneous, Model-Level, Assimilation, Assimilated Meteorological Fields V5.12.4*, Greenbelt, MD, USA, Goddard Earth Sciences Data and Information Services Center (GES DISC). DOI: [10.5067/WWQSXQ8IVFW8](https://doi.org/10.5067/WWQSXQ8IVFW8)
- Gelaro, R., et al. (2017). The Modern-Era Retrospective Analysis for Research and Applications, Version 2 (MERRA-2). *Journal of Climate*, 30, 5419-5454. DOI: [10.1175/JCLI-D-16-0758.1](https://doi.org/10.1175/JCLI-D-16-0758.1)

**Event timing and observations**
- First measurable rain at Sky Harbor, 1:13 AM Jul 13 (National Weather Service, via KJZZ): https://www.kjzz.org/kjzz-news/2026-07-13/phoenix-could-see-more-thunderstorms-this-week-but-the-heat-isnt-going-anywhere
- Severe thunderstorm, dust storm and flash flood warnings, evening of Jul 14 (AZFamily): https://www.azfamily.com/2026/07/14/monsoon-brings-storm-dust-warnings-phoenix-area/
- Phoenix balloon precipitable water, 36 mm at 5 AM Jul 8 (University of Arizona weather discussion): https://discussions.weather.arizona.edu/?p=3356
- Phoenix sounding site WMO 74626, 33.45°N 111.95°W (NCAR EOL dataset documentation): https://data.eol.ucar.edu/dataset/82.040

---

**Author:** Wendy Morara, Aerospace Engineering, Arizona State University
