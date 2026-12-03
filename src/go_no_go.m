function [decision, reason, codes] = go_no_go(wind, temp, da, cfg)
%GO_NO_GO  Drone flight go/no-go advisor (DR-10, DR-11, DR-12).
%
%   [decision, reason, codes] = go_no_go(wind, temp, da)
%   [decision, reason, codes] = go_no_go(wind, temp, da, cfg)
%
%   Inputs (same size, or scalars that expand):
%     wind  wind speed at the flight layer (m/s)
%     temp  air temperature at the flight layer (degC)
%     da    density altitude at the flight layer (m)
%     cfg   limits from advisor_settings() (default)
%
%   Outputs (same size as the inputs):
%     decision  0 = GO, 1 = CAUTION, 2 = NO-GO   (cfg.labels(decision+1) gives the text)
%     reason    string explaining the decision, worst factor first, e.g.
%               "NO-GO: temperature 41.2 C > 40 C | CAUTION: wind 9.1 m/s >= 8 m/s"
%     codes     struct with the per-factor codes .wind, .temp, .da
%
%   Rule for each factor:  GO if x < caution;  CAUTION if caution <= x <= nogo;
%   NO-GO if x > nogo. Overall decision = worst factor.
%   Fail-safe (DR-11): a missing or invalid input (NaN, Inf, negative wind)
%   makes that factor NO-GO.
%
%   Educational model with illustrative limits - not an operational flight tool.

arguments
    wind double
    temp double
    da   double
    cfg  (1,1) struct = advisor_settings()
end

% Expand scalars so all inputs share one size
sz   = size(wind + temp + da);
wind = wind + zeros(sz);  temp = temp + zeros(sz);  da = da + zeros(sz);

% Validity (fail-safe)
okW = isfinite(wind) & wind >= 0;
okT = isfinite(temp);
okD = isfinite(da);

% Per-factor codes
cW = factorCode(wind, cfg.wind, okW);
cT = factorCode(temp, cfg.temp, okT);
cD = factorCode(da,   cfg.da,   okD);
decision = max(max(cW, cT), cD);
codes = struct('wind', cW, 'temp', cT, 'da', cD);

% Reasons: NO-GO parts first, then CAUTION parts
n = numel(decision);
cols = strings(n, 6);
cols(:, 1) = factorText(wind(:), cW(:), okW(:), 2, "wind %.1f m/s > %g m/s",         cfg.wind.nogo, "wind");
cols(:, 2) = factorText(temp(:), cT(:), okT(:), 2, "temperature %.1f C > %g C",      cfg.temp.nogo, "temperature");
cols(:, 3) = factorText(da(:),   cD(:), okD(:), 2, "density altitude %.0f m > %g m", cfg.da.nogo,   "density altitude");
cols(:, 4) = factorText(wind(:), cW(:), okW(:), 1, "wind %.1f m/s >= %g m/s",          cfg.wind.caution, "");
cols(:, 5) = factorText(temp(:), cT(:), okT(:), 1, "temperature %.1f C >= %g C",       cfg.temp.caution, "");
cols(:, 6) = factorText(da(:),   cD(:), okD(:), 1, "density altitude %.0f m >= %g m",  cfg.da.caution,   "");

R = strings(n, 1);
for c = 1:6
    has = cols(:, c) ~= "";
    sep = has & R ~= "";
    R(sep) = R(sep) + " | ";
    R(has) = R(has) + cols(has, c);
end
R(R == "") = "GO: all factors within limits";
reason = reshape(R, sz);
end

%% --- local functions ---
function c = factorCode(x, lim, ok)
    c = zeros(size(x));
    c(x >= lim.caution) = 1;
    c(x >  lim.nogo)    = 2;
    c(~ok) = 2;                                     % fail-safe
end

function s = factorText(x, code, ok, level, fmt, limit, name)
    % Text for one factor at one severity level; "" where it does not apply.
    s = strings(numel(x), 1);
    prefix = ["", "CAUTION: ", "NO-GO: "];
    m = ok & code == level;
    if any(m)
        vals = [x(m), repmat(limit, nnz(m), 1)];      % one row per value: [value, limit]
        s(m) = prefix(level + 1) + compose(fmt, vals);
    end
    if level == 2 && name ~= ""
        bad = ~ok;
        s(bad) = "NO-GO: " + name + " missing or invalid";
    end
end
