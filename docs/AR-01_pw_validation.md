# Anomaly Report AR-01: Precipitable water validation failure (T-11)

| Field | Value |
|---|---|
| **ID** | AR-01 |
| **Test** | T-11, external validation: MERRA-2 precipitable water (PW) vs Phoenix weather balloon |
| **Requirement** | DR-05 (analyze temporal, spatial and vertical patterns) |
| **Date found** | 2026-11-27 |
| **Status** | Closed, accepted as a known limitation |
| **Severity** | Low: affects absolute PW values, not the direction of the findings |

## 1. Expected vs observed

| | Value |
|---|---|
| Observation | Phoenix balloon sounding (WMO 74626), **36.0 mm** (1.42 in), 2026-07-08 05:00 MST (12 UTC) |
| MERRA-2, nearest grid point (33.50N, 111.875W) | **30.2 mm** |
| Difference | **-5.8 mm (-16.2%)** |
| Acceptance criterion | \|difference\| <= 5 mm |
| Result | **FAIL** (by 0.8 mm) |

## 2. Checks that rule out a code error

- **Algorithm:** `precipitable_water.m` passes three known-answer tests (constant humidity, linearly varying humidity, surface-layer contribution) with errors below 1e-9 mm.
- **Timing:** the model timestamp matches the balloon launch time exactly (12 UTC = 05:00 MST).
- **Location:** the balloon site (33.45N, 111.95W) is about 9 km from the grid point used, well inside one grid cell.

## 3. Evidence

- **Strong spatial gradient:** across the 3x3 neighborhood of grid points, model PW ranges from **20.0 to 34.6 mm**, a 14.6 mm spread over about 110 km. The model places a sharp moisture edge near Phoenix at this time.
- **Model moistens later than observed:** the model's daily maximum PW at Phoenix does not reach the observed 36 mm until Jul 12 (Jul 11 max 35.2 mm, Jul 12 max 40.0 mm). The balloon measured 36 mm on Jul 8.

## 4. Likely causes (most to least likely)

1. **Single comparison.** One balloon flight cannot tell a consistent bias from a one-time miss.
2. **Sharp moisture gradient.** When PW changes by ~15 mm across 110 km, a small shift in where the model places the moisture edge produces several mm of error at a fixed point.
3. **Point vs area.** The balloon samples a single column; the model value represents a ~55 km grid-cell average.
4. **Possible timing lag (hypothesis).** The model may bring monsoon moisture into the Phoenix area later than observed. Not confirmed with one data point.
5. **Secondhand observation.** The 36 mm value comes from a published forecast discussion, not the raw sounding file.
6. **Minor:** PW is integrated using mid-level pressures (layer thickness `DELP` was not downloaded); balloon drift and ascent time. Both are expected to be small next to causes 1-4.

## 5. Impact

- **Absolute PW values** at Phoenix may be low by roughly 5-6 mm (~16%) during the moisture onset. Report absolute values with this uncertainty.
- **Main finding unaffected:** the model shows PW rising from ~26 to ~42 mm between Jul 10 and Jul 13-14. The direction and approximate size of this rise do not depend on a fixed offset.
- **Go/no-go advisor unaffected:** it uses wind, temperature and density altitude, not PW.

## 6. Disposition

- The acceptance criterion is **unchanged (±5 mm)**. Changing a criterion after seeing a result would invalidate the test.
- The result stays recorded as **FAIL** in `outputs/test_results/validation_pw.csv`.
- Accepted as a **known limitation** and listed in the README limitations section.

## 7. Recommended follow-up (not performed)

1. Compare against all 14 Phoenix soundings for Jul 8-14 (12 UTC and 00 UTC, i.e. 05:00 and 17:00 MST) to estimate mean bias and typical error, and to test the timing-lag hypothesis.
2. Use PW values from the raw sounding files instead of a published summary.
3. Interpolate the model to the exact balloon site instead of using the nearest grid point.

## Sources

- Observed PW (36 mm, Jul 8 05:00 MST): University of Arizona weather discussion, July 8, 2026, https://discussions.weather.arizona.edu/?p=3356
- Balloon site location (WMO 74626, 33.45N, 111.95W): NCAR EOL dataset documentation, https://data.eol.ucar.edu/dataset/82.040
