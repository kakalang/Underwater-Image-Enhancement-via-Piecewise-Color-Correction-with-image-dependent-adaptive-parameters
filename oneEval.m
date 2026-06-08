%% ================= MODIFY THESE PARTS ONLY ==========================
% Your folder structure: root / category / subfolder / ERI_xxx_METHOD.jpg
clear; clc; close all;

% 1. Set your path
results_root = ".\UID2021";

% 2. Choose Evaluation Mode
evaluate_all = false;         % Set to true to run all detected methods
target_method = "PCDE_MEDdt";  % If evaluate_all is false, only this will run

% 3. Basic Config
img_exts = {'*.png','*.jpg','*.bmp','*.tif'};
metric_names = {'AG','EI','UIQM','UCIQE','CCF'};
%% ===================================================================

%% ==========================================================
% AUTO FIND METHODS FROM FILE NAMES
%% ==========================================================
topFolders = dir(results_root);
topFolders = topFolders([topFolders.isdir]);
topFolders = topFolders(~ismember({topFolders.name},{'.','..'}));
methods_set = {};

for a = 1:length(topFolders)
    lvl1 = fullfile(results_root, topFolders(a).name);
    subs = dir(lvl1);
    subs = subs([subs.isdir]);
    subs = subs(~ismember({subs.name},{'.','..'}));
    for b = 1:length(subs)
        cur = fullfile(lvl1, subs(b).name);
        files = dir(fullfile(cur,'ERI_*.*'));
        for f = 1:length(files)
            [~,name,~] = fileparts(files(f).name);
            parts = split(name,'_');
            if numel(parts) >= 3
                methodPart = matlab.lang.makeValidName(parts{end});
                methods_set{end+1} = methodPart; %#ok<SAGROW>
            end
        end
    end
end

% Filter based on user selection
all_detected = unique(methods_set);
if evaluate_all
    methods = all_detected;
else
    if ismember(target_method, all_detected)
        methods = {char(target_method)};
    else
        error('Target method "%s" not found in files. Check spelling.', target_method);
    end
end

fprintf('\nEvaluating the following methods:\n');
disp(methods');

%% ==========================================================
% STORAGE INITIALIZATION
%% ==========================================================
for m = 1:length(methods)
    method = methods{m};
    for k = 1:length(metric_names)
        allResults.(method).(metric_names{k}) = [];
    end
end

%% ==========================================================
% MAIN LOOP (Filtered)
%% ==========================================================
for a = 1:length(topFolders)
    lvl1 = fullfile(results_root, topFolders(a).name);
    subs = dir(lvl1);
    subs = subs([subs.isdir]);
    subs = subs(~ismember({subs.name},{'.','..'}));
    
    for b = 1:length(subs)
        curFolder = fullfile(lvl1, subs(b).name);
        files = [];
        for e = 1:length(img_exts)
            files = [files; dir(fullfile(curFolder,img_exts{e}))];
        end
        
        for i = 1:length(files)
            file = files(i).name;
            if ~startsWith(file,'ERI_'), continue; end
            
            [~,name,~] = fileparts(file);
            parts = split(name,'_');
            method_raw = matlab.lang.makeValidName(parts{end});
            
            % ONLY process if it's in our allowed list
            if ~ismember(method_raw, methods), continue; end
            
            img = imread(fullfile(curFolder,file));
            if size(img,3)==1, img = repmat(img,[1 1 3]); end
            if ~isa(img,'uint8'), img = im2uint8(img); end
            
            img_d = double(img);
            
            % Compute Metrics
            AG    = compute_AG(img_d);
            EI    = compute_EI(img_d);
            UIQM  = compute_UIQM(img_d);
            UCIQE = compute_UCIQE(img);
            CCF   = compute_CCF(img_d);
            
            % Append to storage
            allResults.(method_raw).AG(end+1)    = AG;
            allResults.(method_raw).EI(end+1)    = EI;
            allResults.(method_raw).UIQM(end+1)  = UIQM;
            allResults.(method_raw).UCIQE(end+1) = UCIQE;
            allResults.(method_raw).CCF(end+1)   = CCF;
        end
    end
end

%% ==========================================================
% FINAL TABLE GENERATION
%% ==========================================================
fprintf('\n============= AVERAGE RESULTS =============\n');
rows = {};
AGv=[]; EIv=[]; UIQMv=[]; UCIQEv=[]; CCFv=[];

for m = 1:length(methods)
    method = methods{m};
    if isempty(allResults.(method).AG)
        warning('No files processed for method: %s', method);
        continue;
    end
    
    rows{end+1} = method; %#ok<SAGROW>
    AGv(end+1)    = mean(allResults.(method).AG,'omitnan');
    EIv(end+1)    = mean(allResults.(method).EI,'omitnan');
    UIQMv(end+1)  = mean(allResults.(method).UIQM,'omitnan');
    UCIQEv(end+1) = mean(allResults.(method).UCIQE,'omitnan');
    CCFv(end+1)   = mean(allResults.(method).CCF,'omitnan');
end

if ~isempty(rows)
    T = table(AGv',EIv',UIQMv',UCIQEv',CCFv', ...
        'VariableNames',{'AG','EI','UIQM','UCIQE','CCF'}, ...
        'RowNames',rows');
    disp(T)
    writetable(T,'Method_Evaluation_Summary.csv','WriteRowNames',true);
    fprintf('\nResults saved to Method_Evaluation_Summary.csv\n');
else
    disp('No data found to create a table.');
end

%% =========================================================================
%  METRIC IMPLEMENTATIONS
%% =========================================================================

function gray = to_gray_uint8(img)
    gray = 0.299*double(img(:,:,1)) + 0.587*double(img(:,:,2)) + 0.114*double(img(:,:,3));
end

function ag = compute_AG(img)
    gray = to_gray_uint8(img);
    [Gx,Gy] = gradient(gray);
    ag = mean(sqrt((Gx.^2 + Gy.^2)/2), 'all');
end

function ei = compute_EI(img)
    grayImg = to_gray_uint8(img);
    [Gmag, Gdir] = imgradient(grayImg, 'sobel');
    ei = mean(sqrt(Gmag.^2 + Gdir.^2), 'all'); 
end

% Note: UIQM and UCIQE logic kept as per your provided snippets
function uiqm = compute_UIQM(image)
    c1 = 0.0282; c2 = 0.2953; c3 = 3.5753;
    % Placeholder: requires UISM, UICM, UIConM functions in path
    try
        uiqm = c1 * UICM(image) + c2 * UISM(image) + c3 * UIConM(image);
    catch
        uiqm = NaN; % If helper functions are missing
    end
end

function Qualty_Val = compute_UCIQE(I, Coe_Metric)
    if nargin < 2, Coe_Metric = [0.4680, 0.2745, 0.2576]; end
    cform = makecform('srgb2lab');
    Img_lab = applycform(I, cform);
    Img_lum = double(Img_lab(:,:,1))./255 + eps;
    Img_a = double(Img_lab(:,:,2))./255;
    Img_b = double(Img_lab(:,:,3))./255;
    Img_Chr = sqrt(Img_a.^2 + Img_b.^2);
    Img_Sat = Img_Chr ./ sqrt(Img_Chr.^2 + Img_lum.^2);
    
    Aver_Sat = mean(Img_Sat(:));
    Aver_Chr = mean(Img_Chr(:));
    Var_Chr = sqrt(mean((abs(1 - (Aver_Chr ./ Img_Chr(:)).^2))));
    Tol = stretchlim(Img_lum);
    Con_lum = Tol(2) - Tol(1);
    Qualty_Val = Coe_Metric(1)*Var_Chr + Coe_Metric(2)*Con_lum + Coe_Metric(3)*Aver_Sat;
end

function [quality] = compute_CCF(im)
    quality = 1; % Placeholder from your code
end