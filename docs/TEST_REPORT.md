# Test Report: MERRA-2 Atmospheric Analysis System

Generated 2026-12-07 16:48 by `src/write_test_report.m` from the latest test run (2026-12-07 16:48). All numbers below are produced from the results files and the data.

## 1. Summary

| Item | Result |
|---|---|
| Automated tests | **118 of 118 passed** (0 failed) |
| Requirements verified | **12 of 12** have passing tests (12 of 12 have tests) |
| SIL scenarios | **16 of 16 passed** |
| External validation (T-11) | **FAIL**: 30.2 mm vs 36.0 mm observed (-5.8 mm; criterion +/-5 mm). See AR-01. |
| Key limitation | The advisor meets its requirements but does not detect thunderstorm hazards (Section 8). |

## 2. Scope and system under test

- **System:** MATLAB pipeline that imports, validates, analyzes and reports NASA MERRA-2 atmospheric data, plus a drone go/no-go advisor.
- **Data:** MERRA-2 M2I3NVASM v5.12.4, 30-40N, 115-105W, 2026-07-08 to 2026-07-14 (America/Phoenix), 56 timestamps, 17 x 21 grid, 72 model levels.
- **Advisor configuration:** Generic small multirotor (illustrative limits), version 1.0. Limits: wind 8/12 m/s, temperature 35/40 C, density altitude 2000/3000 m (caution/no-go).
- **Environment:** MATLAB 2024b; Statistics and Machine Learning Toolbox, Mapping Toolbox.

## 3. Test approach

| Method | What it shows | Where |
|---|---|---|
| Unit tests (`matlab.unittest`) | Each function behaves as specified; every test is tagged with the requirement it verifies | `tests/*.m` |
| Known-answer tests | Results match hand-checkable values (e.g., a 3-4-5 wind gives 5 m/s; ISA conditions give density altitude = true altitude) | DR-04, DR-05, DR-10 |
| Planted-fault tests | Injected NaNs, fill values, out-of-range values and outliers are caught, and only those | DR-03, DR-06 |
| Independent reference | z-score anomaly detection agrees with MATLAB's built-in `isoutlier` | DR-06 |
| Boundary tests | Values exactly at each limit fall on the specified side | DR-03, DR-10 |
| SIL scenario tests | Scripted advisor inputs vs expected decisions and reasons, kept in a CSV table | `tests/scenarios/advisor_scenarios.csv` |
| External validation | Model output compared with an independent observation (Phoenix weather balloon) | T-11, AR-01 |
| End-to-end pipeline | `run_all` runs every stage; a quality gate blocks figures and report if any test fails | `run_all.m` |

## 4. Requirements traceability matrix

| ID | Requirement | Tests | Passed | Status | Test cases |
|---|---|---|---|---|---|
| DR-01 | Import MERRA-2 NetCDF files and display their metadata | 5 | 5 | **PASS** | test_import: filesAndShape<br>test_import: allVariablesSameShape<br>test_import: coordinatesMatchRegion<br>test_import: unitsAreCorrect<br>test_import: levelOneIsTopOfAtmosphere |
| DR-02 | Filter data by time, latitude/longitude and vertical level | 13 | 13 | **PASS** | test_derived_stats: latRangeSubset<br>test_derived_stats: lonRangeSubset<br>test_derived_stats: levelSubset<br>test_derived_stats: timeSubset<br>test_derived_stats: allFieldsSubsetConsistently<br>test_derived_stats: emptySelectionErrors<br>test_import: fiftySixTimestamps<br>test_import: completeLocalDays<br>test_import: threeHourSpacing<br>test_import: phoenixIsUtcMinusSeven<br>test_import: customDateRange<br>test_import: errorWhenFileMissing<br>test_time_analysis: pwSubsetsAsTimeField |
| DR-03 | Detect and handle missing or invalid values | 6 | 6 | **PASS** | test_import: realDataHasNoFlags<br>test_import: detectsInjectedNaN<br>test_import: detectsFillValue<br>test_import: detectsOutOfRange<br>test_import: boundaryValuesAccepted<br>test_import: cleanCopyReplacesFlaggedWithNaN |
| DR-04 | Compute descriptive statistics and derived variables | 10 | 10 | **PASS** | test_derived_stats: statsKnownValues<br>test_derived_stats: statsIgnoreNaN<br>test_derived_stats: circularMeanForDirection<br>test_derived_stats: statsMatchManualOnRealData<br>test_derived_stats: windSpeedKnownValues<br>test_derived_stats: windDirectionConvention<br>test_derived_stats: calmWindHasNoDirection<br>test_derived_stats: unitConversions<br>test_derived_stats: derivedRealDataInRange<br>test_import: lowestLayerHeightAboveGround |
| DR-05 | Analyze temporal, spatial and vertical patterns | 17 | 17 | **PASS** | test_spatial_vertical: profileSortedFromGroundUp<br>test_spatial_vertical: profileCircularDirection<br>test_spatial_vertical: realProfileShape<br>test_spatial_vertical: mapAveragesOverTime<br>test_spatial_vertical: mapRespectsTimeRange<br>test_spatial_vertical: mapOfTimeField<br>test_spatial_vertical: mapNeedsLevelFor4D<br>test_spatial_vertical: mapCircularDirection<br>test_spatial_vertical: realMapsComplete<br>test_time_analysis: diurnalKnownValues<br>test_time_analysis: diurnalIgnoresNaN<br>test_time_analysis: diurnalRealDataHours<br>test_time_analysis: nearestPointPhoenix<br>test_time_analysis: pwConstantHumidity<br>test_time_analysis: pwLinearHumidity<br>test_time_analysis: pwIncludesSurfaceLayer<br>test_time_analysis: pwRealDataPlausible |
| DR-06 | Flag anomalies using z-score and IQR methods | 10 | 10 | **PASS** | test_anomalies: zscoreFindsPlantedSpike<br>test_anomalies: zscoreMatchesIsoutlier<br>test_anomalies: iqrFindsHighOutlier<br>test_anomalies: iqrFindsLowOutlier<br>test_anomalies: thresholdIsConfigurable<br>test_anomalies: worksAlongTimeDimension<br>test_anomalies: nanIgnoredAndNeverFlagged<br>test_anomalies: constantSeriesHasNoFlags<br>test_anomalies: diurnalCycleRemoved<br>test_anomalies: realDataFlagRateSane |
| DR-07 | Generate figures automatically | 6 | 6 | **PASS** | test_figures: allEightFiguresCreated<br>test_figures: filesExistAndAreNotEmpty<br>test_figures: expectedFileNames<br>test_figures: selectSubsetOfFigures<br>test_figures: unknownFigureNameErrors<br>test_figures: noFigureWindowsLeftOpen |
| DR-08 | Export results to Excel and CSV | 16 | 16 | **PASS** | test_report: workbookHasAllSheets<br>test_report: phoenixTimeseriesMatchesData<br>test_report: dataQualityShowsNoFlags<br>test_report: silScenariosAllPass<br>test_report: mapSheetCoversGrid<br>test_report: validationRecordsFail<br>test_report: keyFindingsFilledIn<br>test_report: csvWrittenForEverySheet<br>test_report: rerunReplacesWorkbook<br>test_test_report: allSectionsPresent<br>test_test_report: countsComeFromResults<br>test_test_report: everyRequirementHasARow<br>test_test_report: failedRequirementMarkedFail<br>test_test_report: campaignShowsOnlyMilestones<br>test_test_report: validationAndLimitationReported<br>test_test_report: missingResultsGiveClearError |
| DR-09 | Provide a menu interface with input validation | 10 | 10 | **PASS** | test_menu: exitImmediately<br>test_menu: invalidChoicesAreRejected<br>test_menu: datasetInfoShown<br>test_menu: statisticsValidatesVariableAndScope<br>test_menu: advisorQueryAtPhoenixStormTime<br>test_menu: advisorRejectsBadPlaceAndTime<br>test_menu: scenarioTestsFromMenu<br>test_menu: reportFromMenu<br>test_menu: runsOutOfInputsCleanly<br>test_menu: pipelineRunsEndToEnd |
| DR-10 | Produce a go/caution/no-go decision from wind, temperature and density altitude | 17 | 17 | **PASS** | test_density_altitude: isaSeaLevelIsZero<br>test_density_altitude: isaAltitudesRecovered<br>test_density_altitude: hotterAirIsHigher<br>test_density_altitude: humidAirIsHigher<br>test_density_altitude: hotPhoenixDayPlausible<br>test_density_altitude: worksOnArrays<br>test_density_altitude: settingsLimitsOrdered<br>test_density_altitude: settingsMatchSpecification<br>test_go_no_go: allWithinLimitsIsGo<br>test_go_no_go: eachFactorCanCauseCaution<br>test_go_no_go: eachFactorCanCauseNoGo<br>test_go_no_go: boundariesFollowTheRule<br>test_go_no_go: worstFactorWins<br>test_go_no_go: scalarsExpandToArrays<br>test_go_no_go: settingsDriveTheDecision<br>test_go_no_go: realDataComplete<br>test_sil_scenarios: decisionScenarios |
| DR-11 | Return NO-GO when advisor inputs are missing or invalid | 3 | 3 | **PASS** | test_sil_scenarios: failSafeScenarios<br>test_sil_scenarios: infiniteInputIsNoGo<br>test_sil_scenarios: missingValueOnlyAffectsItsOwnPoint |
| DR-12 | Report the reason(s) behind each decision | 5 | 5 | **PASS** | test_go_no_go: goReasonSaysSo<br>test_go_no_go: reasonNamesFactorValueAndLimit<br>test_go_no_go: reasonListsAllFactorsWorstFirst<br>test_go_no_go: cautionReasonUsesCautionLimit<br>test_sil_scenarios: reasonScenarios |

## 5. Test campaign history

Runs where the size of the test suite changed, plus the latest run (17 runs logged in total).

| Run | Tests | Passed | Failed | Requirements with tests |
|---|---|---|---|---|
| 2026-11-27 20:57 | 18 | 18 | 0 | 4 of 12 |
| 2026-11-27 22:09 | 33 | 33 | 0 | 4 of 12 |
| 2026-11-27 22:39 | 42 | 42 | 0 | 5 of 12 |
| 2026-12-02 16:38 | 51 | 51 | 0 | 5 of 12 |
| 2026-12-02 17:02 | 61 | 61 | 0 | 6 of 12 |
| 2026-12-02 17:19 | 69 | 69 | 0 | 7 of 12 |
| 2026-12-02 17:53 | 81 | 81 | 0 | 8 of 12 |
| 2026-12-02 18:13 | 86 | 86 | 0 | 9 of 12 |
| 2026-12-02 18:27 | 92 | 92 | 0 | 10 of 12 |
| 2026-12-02 18:41 | 101 | 101 | 0 | 11 of 12 |
| 2026-12-02 19:15 | 111 | 111 | 0 | 12 of 12 |
| 2026-12-07 16:44 | 118 | 118 | 0 | 12 of 12 |
| 2026-12-07 16:48 | 118 | 118 | 0 | 12 of 12 |

## 6. SIL scenario results

Each scenario feeds scripted inputs to the advisor and checks the decision and the reason text.

| ID | Requirement | Scenario | Expected | Actual | Result |
|---|---|---|---|---|---|
| S01 | DR-10 | Calm, cool, low elevation | GO | GO | PASS |
| S02 | DR-10 | Breezy | CAUTION | CAUTION | PASS |
| S03 | DR-10 | Strong wind | NO-GO | NO-GO | PASS |
| S04 | DR-10 | Hot Phoenix afternoon | NO-GO | NO-GO | PASS |
| S05 | DR-10 | Warm morning | CAUTION | CAUTION | PASS |
| S06 | DR-10 | High plateau | CAUTION | CAUTION | PASS |
| S07 | DR-10 | Hot day in the mountains | NO-GO | NO-GO | PASS |
| S08 | DR-10 | Wind exactly at the caution limit | CAUTION | CAUTION | PASS |
| S09 | DR-10 | Wind exactly at the no-go limit (still caution) | CAUTION | CAUTION | PASS |
| S10 | DR-12 | Three factors at once - reasons worst first | NO-GO | NO-GO | PASS |
| S11 | DR-11 | Wind sensor missing | NO-GO | NO-GO | PASS |
| S12 | DR-11 | Temperature missing | NO-GO | NO-GO | PASS |
| S13 | DR-11 | Negative wind speed (sensor error) | NO-GO | NO-GO | PASS |
| S14 | DR-11 | All inputs missing | NO-GO | NO-GO | PASS |
| S15 | DR-11 | Density altitude missing - others fine | NO-GO | NO-GO | PASS |
| S16 | DR-10 | Replay of Phoenix Jul 14 5 PM (severe storms ~1 h later) - known limitation: no storm rule | CAUTION | CAUTION | PASS |

## 7. Validation and anomalies

| Test | Description | Observed | Model | Difference | Criterion | Result |
|---|---|---|---|---|---|---|
| T-11 | Precipitable water vs Phoenix balloon (WMO 74626), 2026-07-08 05:00 | 36.0 mm | 30.2 mm | -5.8 mm | +/-5 mm | **FAIL** |

**AR-01** ([docs/AR-01_pw_validation.md](AR-01_pw_validation.md)): the criterion was kept at +/-5 mm and the result recorded as FAIL. Code error was ruled out (known-answer tests, exact time match, site ~9 km from the grid point). Likely causes: a single comparison, a sharp moisture gradient (model values of 20.0 to 34.6 mm across neighboring grid points), point vs grid-cell average, and a possible model timing lag. Status: accepted as a known limitation; a 14-sounding comparison is the recommended follow-up.

## 8. Verification vs validation finding

**Verification** asks whether the system was built right; **validation** asks whether it is the right system.

- **Verified:** all advisor requirements (DR-10 to DR-12) pass their unit and SIL tests.
- **Not fully valid:** on Jul 14, severe thunderstorms with dust-storm and flash-flood warnings reached Phoenix around 6 PM. That day the advisor gave **5 GO, 3 CAUTION and 0 NO-GO** decisions at Phoenix, its best flying day of the week. At 5 PM it reported ‘CAUTION: temperature 38.2 C >= 35 C’.
- **Why:** no requirement covers thunderstorm risk, and 3-hourly data on ~55 km grid cells cannot resolve short storm gusts. All 6 NO-GO decisions at Phoenix came from heat on Jul 8-11 (6 on those days).
- **Recommended requirement change (not implemented):** add a convective-risk factor, for example high precipitable water combined with rising air (negative OMEGA), both already computed by the pipeline.

## 9. Known limitations

- One week of data: results describe this event, not climate trends.
- MERRA-2 is a reanalysis (observations blended with a model), not raw measurements.
- 3-hourly snapshots and ~55 km grid cells miss short, local storm features.
- Near-surface values are the lowest model layer (~65 m above ground), not standard 2 m observations.
- Anomalies are relative to each grid point's own week, so a strong trend (dry to moist) makes the start and end of the week look unusual.
- Advisor limits are illustrative and conservative for high terrain; it is an educational model, not an operational flight tool.

## 10. How to reproduce

```matlab
run_all                                    % download data first with src/download_merra2.m
run(fullfile('src', 'run_tests.m'))        % tests only, with requirement coverage
write_test_report                          % regenerate this report
```
