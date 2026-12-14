% FC_PROJECT_FILES Resolve project paths and calculate file checksums.
% Supporting code for the manuscript:
%   Exploring the impact of alternate care sites on hospital strain in the
%   early stages of future pandemics: a modeling study.
% See FC_model_main.m and README.md for the study workflow and usage.

%% S1. Dispatch project-file operations
function varargout = fc_project_files(action, varargin)
    % Shared project paths and SHA-256 tools; never starts simulations.
    assert(nargin >= 1, 'FCEntry:ExplicitAction', 'fc_project_files requires an explicit action.');

    switch char(action)
        case 'canonical'
            varargout{1} = canonical(varargin{:});
        case 'fc_project_root'
            [varargout{1:nargout}] = fc_project_root(varargin{:});
        case 'fc_relocate_paths'
            [varargout{1:nargout}] = fc_relocate_paths(varargin{:});
        case 'fc_data_path'
            [varargout{1:nargout}] = fc_data_path(varargin{:});
        case 'fc_final_digest'
            [varargout{1:nargout}] = fc_final_digest(varargin{:});
        case 'final_digest'
            [varargout{1:nargout}] = final_digest(varargin{:});
        case 'fc_setup'
            [varargout{1:nargout}] = fc_setup(varargin{:});
        otherwise
            error('FCEntry:Action', 'Unknown fc_project_files action.');
    end
end

%% S2. Resolve current and historical paths
function root = fc_project_root(root)
    % New canonical project root; accept the former local output root at read time.
    canonical = fileparts(fileparts(mfilename('fullpath')));

    if nargin < 1 || isempty(root)
        root = canonical;
        return
    end
    root = char(fc_relocate_paths(root));
    q = regexprep(strrep(root, '\', '/'), '/+$', '');
    base = strrep(canonical, '\', '/');

    if strcmpi(q, [base, '/output']) || strcmpi(q, [base, '/working'])
        root = canonical;
    end
end

function value = fc_relocate_paths(value)
    % Resolve recorded old local paths in memory; never rewrite scientific data.
    root = fileparts(fileparts(mfilename('fullpath')));

    if ischar(value) || (isstring(value) && isscalar(value))
        was_string = isstring(value);
        s = strrep(char(value), '\', '/');
        base = strrep(root, '\', '/');
        old = [base, '/output/'];

        % Preserve immutable legacy references after the archive directory migration.
        prefixes = {[base, '/archive'], 'archive', [base, '/output/archive'], 'output/archive'};

        for i = 1:numel(prefixes)
            prefix = prefixes{i};

            if strcmpi(s, prefix)
                suffix = '';
            elseif startsWith(lower(s), lower([prefix, '/']))
                suffix = s(numel(prefix) + 2:end);
            else
                continue
            end
            target = fullfile(root, 'working', 'archive', suffix);

            if was_string
                value = string(target);
            else
                value = target;
            end
            break
        end

        if startsWith(lower(s), lower(old))
            rest = s(numel(old) + 1:end);
            top = regexp(rest, '^[^/]+', 'match', 'once');

            if any(strcmpi(top, {'data', 'code', 'reports'}))
                target = fullfile(root, rest);

                if was_string
                    value = string(target);
                else
                    value = target;
                end
            end
        end

        % Recorded code sources refer to preserved historical bytes, not new helpers.
        candidate = strrep(char(value), '\', '/');
        prefix = [base, '/code/'];

        if startsWith(lower(candidate), lower(prefix))
            historical = fullfile(root, 'working', 'archive', 'structure_reorganization', ...
                '20261210_code_directory_migration', 'code', candidate(numel(prefix) + 1:end));

            if isfile(historical)
                if was_string
                    value = string(historical);
                else
                    value = historical;
                end
            end
        end

        % Resolve archived data roots without modifying frozen metadata or old logs.
        planfile = fullfile(root, 'working', 'archive', 'data_organization_20261210', ...
            'migration_manifest.json');

        if isfile(planfile)
            persistent saved_stamp saved_plan
            info = dir(planfile);
            stamp = [info.bytes, info.datenum];

            if isempty(saved_stamp) || ~isequal(saved_stamp, stamp)
                saved_plan = jsondecode(fileread(planfile));
                saved_stamp = stamp;
            end
            key = strrep(char(value), '\', '/');
            project_prefix = [base, '/'];

            if startsWith(lower(key), lower(project_prefix))
                key = key(numel(project_prefix) + 1:end);
            elseif isempty(regexp(key, '^([A-Za-z]:/|/)', 'once')) && ~startsWith(key, 'data/')
                key = ['data/', key];
            end

            if startsWith(key, 'working/data/')
                key = key(numel('working/') + 1:end);
            end

            for j = 1:numel(saved_plan.roots)
                z = saved_plan.roots(j);
                oldroot = z.original;

                if strcmpi(key, oldroot) || startsWith(lower(key), lower([oldroot, '/']))
                    mapped = strrep(z.archive, '\', '/');

                    if startsWith(lower(mapped), 'archive/')
                        mapped = ['working/', mapped];
                    end
                    target = fullfile(root, [mapped, key(numel(oldroot) + 1:end)]);

                    if isfile(target) || isfolder(target)
                        if was_string
                            value = string(target);
                        else
                            value = target;
                        end
                    end
                    break
                end
            end
        end

        % Active transitional inputs, reports and utilities now live under working/.
        candidate = strrep(char(value), '\', '/');

        for top = {'data', 'reports', 'tools'}
            prefix = [base, '/', top{1}, '/'];
            relative_prefix = [top{1}, '/'];

            if strcmpi(candidate, [base, '/', top{1}])
                suffix = '';
            elseif startsWith(lower(candidate), lower(prefix))
                suffix = candidate(numel(prefix) + 1:end);
            elseif startsWith(lower(candidate), lower(relative_prefix))
                suffix = candidate(numel(relative_prefix) + 1:end);
            else
                continue
            end
            target = fullfile(root, 'working', top{1}, suffix);

            if was_string
                value = string(target);
            else
                value = target;
            end
            break
        end
    elseif isstruct(value)
        for k = 1:numel(value)
            for f = fieldnames(value)'
                value(k).(f{1}) = fc_relocate_paths(value(k).(f{1}));
            end
        end
    elseif iscell(value)
        for k = 1:numel(value)
            value{k} = fc_relocate_paths(value{k});
        end
    end
end

%% S3. Locate existing data files
function p = fc_data_path(root, varargin)
    % Resolve current and recorded local data paths without directory links.
    % Historical server paths/configuration are never changed by this resolver.
    root = fc_project_root(root);
    d = fullfile(root, 'working', 'data');

    if isempty(varargin)
        p = d;
        return
    end
    logical = char(fc_relocate_paths(fullfile(varargin{:})));
    logical = strrep(logical, '\', '/');
    base = strrep(char(d), '\', '/');

    if startsWith(lower(logical), lower([base, '/']))
        logical = logical(numel(base) + 2:end);
    elseif startsWith(lower(logical), 'data/')
        logical = logical(6:end);
    end

    if isfile(logical) || isfolder(logical)
        p = logical;
        return
    end
    p = fullfile(d, logical);

    if isfile(p) || isfolder(p)
        return
    end
    persistent cached_file cached_stamp index basename_index
    manifest = fullfile(d, 'reproducibility', 'data_layout_manifest.json');

    if ~isfile(manifest)
        return
    end
    info = dir(manifest);
    stamp = [info.bytes, info.datenum];

    if isempty(cached_file) || ~strcmp(cached_file, manifest) || ~isequal(cached_stamp, stamp)
        s = jsondecode(fileread(manifest));
        index = containers.Map('KeyType', 'char', 'ValueType', 'char');
        basename_index = containers.Map('KeyType', 'char', 'ValueType', 'char');

        for k = 1:numel(s.entries)
            key = lower(strrep(s.entries(k).old_relative, '\', '/'));
            target = s.entries(k).new_relative;
            index(key) = target;
            [~, n, e] = fileparts(key);
            bn = [n, e];

            if ~isKey(basename_index, bn)
                basename_index(bn) = target;
            elseif ~strcmp(basename_index(bn), target)
                basename_index(bn) = '';
            end
        end

        for k = 1:numel(s.aliases)
            index(lower(strrep(s.aliases(k).old_relative, '\', '/'))) = s.aliases(k).target_relative;
        end
        cached_file = manifest;
        cached_stamp = stamp;
    end
    key = lower(logical);

    % On-demand historical cache regeneration stays below source_results.
    for old = {'reproducibility/final_cache', 'reproducibility/sample_substitution_cache'}
        if startsWith(key, old{1})
            suffix = regexprep(logical(numel(old{1}) + 1:end), '^[\\/]+', '');
            p = fullfile(d, 'source_results', 'derived_cache', erase(old{1}, 'reproducibility/'), suffix);
            return
        end
    end

    if isKey(index, key)
        p = fullfile(d, index(key));
        return
    end
    [~, n, e] = fileparts(key);
    bn = [n, e];

    if isKey(basename_index, bn) && ~isempty(basename_index(bn))
        p = fullfile(d, basename_index(bn));
        return
    end

    % Unregistered future local output is contained within the data hierarchy.
    if isempty(fileparts(logical))
        if startsWith(key, 'diagnostic_')
            p = fullfile(d, 'reproducibility', 'audits', logical);
        elseif endsWith(key, {'.json', '.sha256'})
            p = fullfile(d, 'reproducibility', 'manifests', logical);
        else
            p = fullfile(d, 'source_results', 'representative', logical);
        end
    end
end

%% S4. Calculate SHA-256 checksums
function h = fc_final_digest(file)
    % Local streaming hash for packaging/acceptance; no shell per source file.
    if ispc
        stream = System.IO.File.OpenRead(char(file));
        cleanup = onCleanup(@()stream.Close());
        algorithm = System.Security.Cryptography.SHA256.Create();
        c = onCleanup(@()algorithm.Dispose());
        bytes = uint8(algorithm.ComputeHash(stream));
        h = lower(reshape(dec2hex(bytes, 2).', 1, []));
    else
        h = final_digest(file);
    end
end

function h = final_digest(file)
    assert(~contains(file, '''') && ~contains(file, '"') && ~contains(file, newline));

    if ispc
        command = sprintf( ...
            'powershell.exe -NoProfile -NonInteractive -Command "(Get-FileHash -LiteralPath ''%s'' -Algorithm SHA256).Hash"', ...
            file);
    else
        command = sprintf('sha256sum -- "%s"', file);
    end
    [status, out] = system(command);
    assert(status == 0, 'FinalRun:Hash', 'Hash command failed');
    tokens = regexp(lower(out), '[0-9a-f]{64}', 'match');
    assert(numel(tokens) == 1);
    h = tokens{1};
end

%% S5. Configure saved-result access
function [mat_file, code] = fc_setup(mat_file)
    % Add only maintained local code directories; never add archived code via genpath.
    code = fileparts(mfilename('fullpath'));
    addpath(code);

    if nargin < 1 || isempty(mat_file)
        current = fullfile(fileparts(code), 'output', 'FC_model_final_results.mat');

        if isfile(current)
            mat_file = current;
        else
            mat_file = fullfile(fileparts(code), 'working', 'data', 'FC_model_final_results.mat');
        end
    end
    mat_file = fc_relocate_paths(mat_file);
    assert(isfile(mat_file), 'Unified final MAT file not found.');
end


%% Normalize protected paths without a JVM
function p = canonical(p)
    % Do not require a JVM for a local statistics-only MATLAB installation.
    validateattributes(p, {'char', 'string'}, {'nonempty'});
    p = char(p);
    assert(isrow(p) && ~contains(p, newline), 'FCPostprocess:Path', 'A single path is required.');

    if ispc
        p = char(System.IO.Path.GetFullPath(p));
        ancestor = p;

        % Fail closed on junction/symlink ancestors rather than bypass output guards.
        while ~isempty(ancestor)
            if isfolder(ancestor) || isfile(ancestor)
                attrs = System.IO.File.GetAttributes(ancestor);
                assert(~attrs.HasFlag(System.IO.FileAttributes.ReparsePoint), 'FCPostprocess:ReparsePath', ...
                    'Use an explicit path without junction or symbolic-link ancestors.');
            end
            parent = fileparts(ancestor);

            if strcmp(parent, ancestor)
                break
            end
            ancestor = parent;
        end
    else
        quoted = strrep(p, '''', '''"''"''');
        [status, value] = system(['realpath -m -- ''' quoted '''']);
        assert(status == 0, 'FCPostprocess:Path', 'Cannot resolve source/destination path.');
        p = strtrim(value);
    end
end
