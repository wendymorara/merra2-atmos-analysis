%% diagnose_download.m
% Troubleshooting helper for download_merra2.m (HTTP 500 errors).
% Sends five small test requests that each change one thing, and reports
% the server's status code, content type, size, and any error text.
% The token is never printed.

clear; clc;
import matlab.net.http.*

%% Token
tokenFile = fullfile(getenv('USERPROFILE'), 'earthdata_token.txt');
if ~isfile(tokenFile) && isfile([tokenFile '.txt']), tokenFile = [tokenFile '.txt']; end
assert(isfile(tokenFile), 'Token file not found: %s', tokenFile);
token = strtrim(erase(fileread(tokenFile), char(65279)));
fprintf('Token file: %s  (%d characters, starts "%s...")\n\n', ...
        tokenFile, strlength(token), extractBefore(token, min(6, strlength(token))));

%% Request pieces
base = "https://opendap.earthdata.nasa.gov/collections/C1276812900-GES_DISC/granules/" + ...
       "M2I3NVASM.5.12.4%3AMERRA2_400.inst3_3d_asm_Nv.";
enc  = @(s) replace(s, ["[", "]", ";"], ["%5B", "%5D", "%3B"]);
r4   = "[0:7][0:71][240:260][104:120]";
tiny = "/lon[104:120]";
full = "/lon[104:120];/time[0:7];/lat[240:260];/lev[0:71];/PS[0:7][240:260][104:120]" + ...
       ";/T" + r4 + ";/U" + r4 + ";/V" + r4 + ";/QV" + r4 + ...
       ";/RH" + r4 + ";/OMEGA" + r4 + ";/H" + r4 + ";/PL" + r4;
phis = "/PHIS[0:0][240:260][104:120]";

%            label                                   date        constraint  token?
tests = { "A  no token,   lon only,   Jul 01",      "20260701", tiny,       false
          "B  token,      lon only,   Jul 01",      "20260701", tiny,       true
          "C  token,      lon only,   Jul 08",      "20260708", tiny,       true
          "D  token,      full (no PHIS), Jul 08",  "20260708", full,       true
          "E  token,      PHIS only,  Jul 08",      "20260708", phis,       true };

opts = HTTPOptions('ConvertResponse', false, 'ConnectTimeout', 60, 'ResponseTimeout', 180);

%% Run
for k = 1:size(tests, 1)
    [label, ymd, ce, useToken] = tests{k, :};
    url = base + ymd + ".nc4.dap.nc4?dap4.ce=" + enc(ce);

    req = RequestMessage('GET');
    if useToken
        req = req.addFields(HeaderField('Authorization', char("Bearer " + token)));
    end

    fprintf('%s\n', label);
    try
        [resp, ~, hist] = req.send(matlab.net.URI(char(url)), opts);
        status = double(resp.StatusCode);

        ct = "";
        f = resp.getFields('Content-Type');
        if ~isempty(f), ct = string(f(1).Value); end

        data   = resp.Body.Data;
        nBytes = numel(data);

        hosts = strings(1, numel(hist));
        for h = 1:numel(hist), hosts(h) = string(hist(h).URI.Host); end

        fprintf('   status %d | %s | %.1f KB | via: %s\n', status, ct, nBytes/1e3, strjoin(unique(hosts, 'stable'), ' -> '));
        if nBytes > 0 && (contains(ct, ["text", "html", "xml", "json"]) || nBytes < 2000)
            snippet = regexprep(char(data(1:min(end, 400)))', '\s+', ' ');
            fprintf('   response text: %s\n', snippet);
        end
    catch me
        fprintf('   ERROR: %s\n', me.message);
    end
    fprintf('\n');
end

fprintf(['How to read this:\n' ...
         '  A should fail (401 or a redirect to urs.earthdata.nasa.gov) - proves login is required.\n' ...
         '  B fails  -> token/login problem.\n' ...
         '  B works, C fails -> problem with the July 8 file itself.\n' ...
         '  C works, D fails -> the full request (size or format) is the problem.\n' ...
         '  D works, E fails -> PHIS is the problem.\n']);
