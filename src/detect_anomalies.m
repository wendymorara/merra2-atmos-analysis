function [flag, score, lower, upper] = detect_anomalies(x, method, options)
%DETECT_ANOMALIES  Flag unusual values with the z-score or IQR method (DR-06).
%
%   [flag, score, lower, upper] = detect_anomalies(x, "zscore")
%   [flag, score, lower, upper] = detect_anomalies(x, "iqr", 'Dim', 3, 'Threshold', 2)
%
%   Statistics are computed along dimension Dim (default 1), so for a
%   lon x lat x time array with Dim = 3, each grid point is judged against
%   its own time series.
%
%   Methods:
%     "zscore"  flag |x - mean| > Threshold * std          (default Threshold 3)
%               score = (x - mean) / std
%     "iqr"     flag x < Q1 - Threshold*IQR or x > Q3 + Threshold*IQR   (default 1.5)
%               score = distance beyond the nearer fence, in IQR units (0 inside)
%
%   NaNs are ignored in the statistics and never flagged. A series with no
%   spread (std or IQR = 0) produces no flags.
%   lower/upper are the bounds, same size as x after collapsing Dim.

arguments
    x double
    method (1,1) string {mustBeMember(method, ["zscore", "iqr"])}
    options.Dim       (1,1) double {mustBeInteger, mustBePositive} = 1
    options.Threshold double = []
end

dim = options.Dim;
nd  = max(ndims(x), dim);
perm = [dim, setdiff(1:nd, dim)];
xp = permute(x, perm);                         % analysis dimension first
szp = size(xp); szp(end+1:nd) = 1;
X = reshape(xp, szp(1), []);                   % n x (all other points)

switch method
    case "zscore"
        thr = 3;  if ~isempty(options.Threshold), thr = options.Threshold; end
        mu = mean(X, 1, 'omitnan');
        sd = std(X, 0, 1, 'omitnan');
        S  = (X - mu) ./ sd;
        S(:, sd == 0 | isnan(sd)) = 0;
        lo = mu - thr * sd;  hi = mu + thr * sd;
        F  = abs(S) > thr;

    case "iqr"
        thr = 1.5; if ~isempty(options.Threshold), thr = options.Threshold; end
        q   = prctile(X, [25 75], 1);
        q1  = q(1, :);  q3 = q(2, :);
        iqrV = q3 - q1;
        lo  = q1 - thr * iqrV;  hi = q3 + thr * iqrV;
        above = X > hi;
        below = X < lo;
        F   = above | below;
        dHi = X - hi;                          % implicit expansion over rows
        dLo = X - lo;
        S   = zeros(size(X));
        S(above) = dHi(above);
        S(below) = dLo(below);
        S = S ./ iqrV;
        S(:, iqrV == 0 | isnan(iqrV)) = 0;
        F(:, iqrV == 0 | isnan(iqrV)) = false;
end

F(isnan(X)) = false;
S(isnan(X)) = NaN;

% Back to the original shape
flag  = ipermute(reshape(F, szp), perm);
score = ipermute(reshape(S, szp), perm);
bszp = szp; bszp(1) = 1;
lower = ipermute(reshape(lo, bszp), perm);
upper = ipermute(reshape(hi, bszp), perm);
end
