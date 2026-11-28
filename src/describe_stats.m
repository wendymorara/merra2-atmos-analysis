function S = describe_stats(ds, varNames, options)
%DESCRIBE_STATS  Descriptive statistics for one or more variables (DR-04).
%
%   S = describe_stats(ds, ["T_C","windSpeed"])
%   S = describe_stats(ds, "T_C", 'Levels', 72, 'LatRange', [33 34], ...
%                      'LonRange', [-112.5 -111.25], 'TimeRange', [t1 t2])
%
%   Returns one table row per variable: N, NumNaN, PctMissing, Mean, Median,
%   Std, Variance, Min, Max, P5, P25, P75, P95, IQR. NaNs are excluded.
%
%   Wind direction is an angle, so an ordinary average is wrong (the mean of
%   350 and 10 degrees is 0, not 180). For "windDirFrom" the Mean is the
%   circular (vector) mean, and Median/Std/Variance/percentiles are NaN.
%
%   Filters are passed to subset_merra2.

arguments
    ds (1,1) struct
    varNames string
    options.LatRange  (1,2) double = [-Inf Inf]
    options.LonRange  (1,2) double = [-Inf Inf]
    options.Levels    double       = []
    options.TimeRange datetime     = datetime.empty
end

sub = subset_merra2(ds, 'LatRange', options.LatRange, 'LonRange', options.LonRange, ...
                        'Levels', options.Levels, 'TimeRange', options.TimeRange);

n = numel(varNames);
Variable = varNames(:);
Units    = strings(n, 1);
[N, NumNaN, PctMissing, Mean, Median, Std, Variance, Min, Max, P5, P25, P75, P95, IQR] = deal(nan(n, 1));

for k = 1:n
    v = varNames(k);
    assert(isfield(sub, v), ...
        'describe_stats: no variable "%s" (run add_derived first for derived variables).', v);
    if isfield(sub, 'units') && isfield(sub.units, v), Units(k) = sub.units.(v); end

    x  = double(sub.(v)(:));
    isMissing = isnan(x);
    xv = x(~isMissing);
    N(k)          = numel(xv);
    NumNaN(k)     = nnz(isMissing);
    PctMissing(k) = 100 * NumNaN(k) / numel(x);
    if isempty(xv), continue; end

    Min(k) = min(xv);
    Max(k) = max(xv);

    if v == "windDirFrom"
        m = mod(atan2d(mean(sind(xv)), mean(cosd(xv))), 360);
        if abs(m - 360) < 1e-9, m = 0; end
        Mean(k) = m;                                   % circular mean
        continue
    end

    Mean(k)     = mean(xv);
    Median(k)   = median(xv);
    Std(k)      = std(xv);
    Variance(k) = var(xv);
    p = prctile(xv, [5 25 75 95]);
    P5(k) = p(1); P25(k) = p(2); P75(k) = p(3); P95(k) = p(4);
    IQR(k) = p(3) - p(2);
end

S = table(Variable, Units, N, NumNaN, PctMissing, Mean, Median, Std, Variance, ...
          Min, Max, P5, P25, P75, P95, IQR);
end
