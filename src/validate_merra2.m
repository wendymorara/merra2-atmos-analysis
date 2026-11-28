function [report, flags, dsClean] = validate_merra2(ds, ranges)
%VALIDATE_MERRA2  Flag missing and out-of-range values in a MERRA-2 dataset (DR-03).
%
%   report = validate_merra2(ds)
%   [report, flags, dsClean] = validate_merra2(ds)
%   [...] = validate_merra2(ds, ranges)
%
%   A value is flagged if it is missing (NaN or a leftover fill value >1e14)
%   or outside its variable's valid range. Range limits are inclusive.
%
%   Outputs:
%     report   table: Variable, ValidMin, ValidMax, NumValues, NumMissing,
%              NumBelow, NumAbove, NumFlagged, PctFlagged
%     flags    struct of logical arrays (true = flagged), same size as each variable
%     dsClean  copy of ds with flagged values set to NaN
%
%   Valid ranges (documented decision, Phase 2): wide physical limits that
%   catch impossible values, not merely unusual ones. RH up to 1.1 is allowed
%   because the model can slightly exceed saturation (observed max 1.02).

arguments
    ds     (1,1) struct
    ranges (1,1) struct = defaultRanges()
end

names = string(fieldnames(ranges));
n = numel(names);
ValidMin = zeros(n,1); ValidMax = ValidMin; NumValues = ValidMin;
NumMissing = ValidMin; NumBelow = ValidMin; NumAbove = ValidMin;
flags = struct();
dsClean = ds;

for k = 1:n
    v = names(k);
    assert(isfield(ds, v), 'Dataset has no variable "%s".', v);
    x   = ds.(v);
    lim = ranges.(v);

    missing = isnan(x) | abs(x) > 1e14;
    below   = ~missing & x < lim(1);
    above   = ~missing & x > lim(2);
    f       = missing | below | above;

    ValidMin(k)   = lim(1);
    ValidMax(k)   = lim(2);
    NumValues(k)  = numel(x);
    NumMissing(k) = nnz(missing);
    NumBelow(k)   = nnz(below);
    NumAbove(k)   = nnz(above);
    flags.(v)     = f;

    if nargout > 2
        x(f) = NaN;
        dsClean.(v) = x;
    end
end

NumFlagged = NumMissing + NumBelow + NumAbove;
PctFlagged = 100 * NumFlagged ./ NumValues;
Variable   = names;
report = table(Variable, ValidMin, ValidMax, NumValues, NumMissing, ...
               NumBelow, NumAbove, NumFlagged, PctFlagged);
end

function r = defaultRanges()
% Valid physical ranges (units as stored in the file)
r.T     = [150    340];      % K
r.U     = [-150   150];      % m/s
r.V     = [-150   150];      % m/s
r.QV    = [0      0.04];     % kg/kg
r.RH    = [0      1.1];      % fraction
r.OMEGA = [-20    20];       % Pa/s
r.H     = [-500   90000];    % m above sea level
r.PL    = [0      110000];   % Pa
r.PS    = [50000  110000];   % Pa
end
