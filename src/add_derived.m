function ds = add_derived(ds)
%ADD_DERIVED  Add derived atmospheric variables to a MERRA-2 dataset (DR-04).
%
%   ds = add_derived(ds)
%
%   Adds:
%     windSpeed    (m/s)  sqrt(U^2 + V^2)
%     windDirFrom  (deg)  direction the wind blows FROM (meteorological convention):
%                         0 = from north, 90 = from east, 180 = from south, 270 = from west.
%                         NaN when the wind is exactly calm (speed = 0).
%     T_C          (degC) T - 273.15
%     QV_gkg       (g/kg) QV * 1000
%     RH_pct       (%)    RH * 100
%     PL_hPa       (hPa)  PL / 100
%     PS_hPa       (hPa)  PS / 100

arguments
    ds (1,1) struct
end

for v = ["U","V","T","QV","RH","PL","PS"]
    assert(isfield(ds, v), 'add_derived: dataset is missing "%s".', v);
end

% Wind
ds.windSpeed = sqrt(ds.U.^2 + ds.V.^2);
dirFrom = mod(atan2d(-ds.U, -ds.V), 360);
dirFrom(dirFrom >= 360) = 0;            % guard against rounding to exactly 360
dirFrom(ds.windSpeed == 0) = NaN;       % calm: no direction
ds.windDirFrom = dirFrom;

% Unit conversions
ds.T_C    = ds.T  - 273.15;
ds.QV_gkg = ds.QV * 1000;
ds.RH_pct = ds.RH * 100;
ds.PL_hPa = ds.PL / 100;
ds.PS_hPa = ds.PS / 100;

% Units and metadata
if ~isfield(ds, 'units'), ds.units = struct(); end
ds.units.windSpeed   = "m s-1";
ds.units.windDirFrom = "degrees from (0 = N)";
ds.units.T_C         = "degC";
ds.units.QV_gkg      = "g kg-1";
ds.units.RH_pct      = "%";
ds.units.PL_hPa      = "hPa";
ds.units.PS_hPa      = "hPa";
if isfield(ds, 'meta') && isstruct(ds.meta)
    ds.meta.derived = "windSpeed, windDirFrom, T_C, QV_gkg, RH_pct, PL_hPa, PS_hPa (add_derived.m)";
end
end
