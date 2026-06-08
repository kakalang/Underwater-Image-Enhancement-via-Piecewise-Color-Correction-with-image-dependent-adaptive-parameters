clear; clc; close all;

results_root = ".\UID2021";   

img_exts = {'*.png','*.jpg','*.bmp','*.tif'};

metric_names = {'AG','EI','UIQM','UCIQE','CCF'};

%% ==========================================================
% AUTO FIND METHODS FROM FILE NAMES
% pattern: ERI_xxx_METHOD.jpg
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

            %name = files(f).name;


            [~,name,~] = fileparts(files(f).name);   % removes .jpg/.png automatically

            parts = split(name,'_');
            
            if numel(parts) >= 3
                methodPart_raw = parts{end};   % gets method only
            
                methodPart = matlab.lang.makeValidName(methodPart_raw);
            
                methods_set{end+1} = methodPart; %#ok<SAGROW>
            end
        end
    end
end

methods = unique(methods_set);

% Filter the set first, then get unique values


fprintf('\nDetected methods:\n');
disp(methods');

%% ==========================================================
% STORAGE
%% ==========================================================

for m = 1:length(methods)
    method = methods{m};

    for k = 1:length(metric_names)
        allResults.(method).(metric_names{k}) = [];
    end
end

%% ==========================================================
% MAIN LOOP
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

            if ~startsWith(file,'ERI_')
                 continue;
            end
            % 
            % parts = split(file,'_');
            % 
            % method = parts{end};
            % method = erase(method,'.jpg');
            % method = erase(method,'.png');
            % method = erase(method,'.bmp');
            % method = erase(method,'.tif');

            [~,name,~] = fileparts(file);   % remove extension first

            parts = split(name,'_');
            
            method_raw = parts{end};
            
            method = matlab.lang.makeValidName(method_raw);

            img = imread(fullfile(curFolder,file));

            if size(img,3)==1
                img = repmat(img,[1 1 3]);
            end

            if ~isa(img,'uint8')
                img = im2uint8(img);
            end

            img_d = double(img);

            AG    = compute_AG(img_d);
            EI    = compute_EI(img_d);
            UIQM  = compute_UIQM(img_d,0.0282,0.2953,3.5753);
            UCIQE = compute_UCIQE(img,[0.4680    0.2745    0.2576]);
            CCF   = compute_CCF(img_d);

            allResults.(method).AG(end+1)    = AG;
            allResults.(method).EI(end+1)    = EI;
            allResults.(method).UIQM(end+1)  = UIQM;
            allResults.(method).UCIQE(end+1) = UCIQE;
            allResults.(method).CCF(end+1)   = CCF;

        end
    end
end

%% ==========================================================
% FINAL TABLE
%% ==========================================================

fprintf('\n============= AVERAGE RESULTS PER METHOD =============\n');

rows = {};
AGv=[]; EIv=[]; UIQMv=[]; UCIQEv=[]; CCFv=[];

for m = 1:length(methods)

    method = methods{m};

    rows{end+1} = method; %#ok<SAGROW>

    AGv(end+1)    = mean(allResults.(method).AG,'omitnan');
    EIv(end+1)    = mean(allResults.(method).EI,'omitnan');
    UIQMv(end+1)  = mean(allResults.(method).UIQM,'omitnan');
    UCIQEv(end+1) = mean(allResults.(method).UCIQE,'omitnan');
    CCFv(end+1)   = mean(allResults.(method).CCF,'omitnan');

end

T = table(AGv',EIv',UIQMv',UCIQEv',CCFv', ...
    'VariableNames',{'AG','EI','UIQM','UCIQE','CCF'}, ...
    'RowNames',rows');

disp(T)

writetable(T,'Method_Averages.csv','WriteRowNames',true);
fprintf('\nSaved: Method_Averages.csv\n');


%% =========================================================================
%  METRIC IMPLEMENTATIONS  (corrected)
%% =========================================================================
 
% ── Utility ──────────────────────────────────────────────────────────────
function gray = to_gray_uint8(img)
    gray = 0.299*double(img(:,:,1)) + ...
           0.587*double(img(:,:,2)) + ...
           0.114*double(img(:,:,3));
end
 
%% ── AG ───────────────────────────────────────────────────────────────────
function ag = compute_AG(img)
% Average Gradient – operates on [0,255] grayscale double.
    gray    = to_gray_uint8(img);
    [Gx,Gy] = gradient(gray);
    ag      = mean(sqrt((Gx.^2 + Gy.^2)/2), 'all');
end
 
%% ── EI ───────────────────────────────────────────────────────────────────
function ei = compute_EI(img)
% Edge Intensity via Sobel on [0,255] grayscale.
    grayImg  = to_gray_uint8(img);
    [Gmag, Gdir] = imgradient(grayImg, 'sobel');
    ei    = mean(sqrt(Gmag.^2 + Gdir.^2), 'all'); 
    % gray  = to_gray_uint8(img);
    % sx    = [-1 0 1; -2 0 2; -1 0 1];
    % ex    = imfilter(gray, sx,  'replicate');
    % ey    = imfilter(gray, sx', 'replicate');
    % ei    = mean(sqrt(ex.^2 + ey.^2), 'all');
end

function uiqm = compute_UIQM(image, c1, c2, c3)

    if ~exist('c1', 'var')
        c1 = 0.0282;
    end
    
    if ~exist('c2', 'var')
        c2 = 0.2953;
    end
    
    if ~exist('c3', 'var')
        c3 = 3.5753;
    end
    
    uicm = UICM(image);
    uism = UISM(image);
    uiconm = UIConM(image);
    
    uiqm = c1 * uicm + c2 * uism + c3 * uiconm;

end
 
% %% ── UIQM ─────────────────────────────────────────────────────────────────
% function uiqm = compute_UIQM(img, c1, c2, c3)
% % Panetta, Gao & Agaian (2015)  IEEE J. Oceanic Eng.
% %
% % KEY FIX: EME and LOGAMEE must receive values in [0,255].
% % Only the ratio R-G and (R+G)/2-B (used in UICM) are unitless.
% 
%     R = double(img(:,:,1));   % [0,255]
%     G = double(img(:,:,2));
%     B = double(img(:,:,3));
% 
%     %% UICM – Underwater Image Colorfulness Measure
%     % Opponent colour channels (unitless differences, still [−255,255])
%     RG = R - G;
%     YB = (R + G)/2 - B;
% 
%     % Asymmetric alpha-trimmed mean (alpha = 0.1 per original paper)
%     mu_RG  = alpha_trimmed_mean(RG(:), 0.1);
%     mu_YB  = alpha_trimmed_mean(YB(:), 0.1);
%     sig_RG = std(RG(:));
%     sig_YB = std(YB(:));
% 
%     uicm = -0.0268 * sqrt(mu_RG^2 + mu_YB^2) + ...
%             0.1586 * sqrt(sig_RG^2 + sig_YB^2);
% 
%     %% UISM – Underwater Image Sharpness Measure
%     % EME on each channel in [0,255]  ← was broken when input was /255
%     k1 = 8; k2 = 8;
%     EME_R = EME(R, k1, k2);
%     EME_G = EME(G, k1, k2);
%     EME_B = EME(B, k1, k2);
%     uism  = 0.299*EME_R + 0.587*EME_G + 0.114*EME_B;
% 
%     %% UIConM – Underwater Image Contrast Measure
%     % LOGAMEE on luminance in [0,255]
%     lum     = 0.299*R + 0.587*G + 0.114*B;
%     uiconm  = LOGAMEE(lum, k1, k2);
% 
%     uiqm = c1*uicm + c2*uism + c3*uiconm;
% end
% 
% function v = alpha_trimmed_mean(x, alpha)
% % Discard top and bottom (alpha/2) fraction then average.
%     x  = sort(x(:));
%     n  = numel(x);
%     lo = floor(alpha/2 * n) + 1;
%     hi = n - floor(alpha/2 * n);
%     v  = mean(x(lo:hi));
% end
% 
% function eme = EME(channel, k1, k2)
% % Block-based Enhancement Measure Estimation on [0,255] values.
%     [H,W] = size(channel);
%     bh = floor(H/k1);
%     bw = floor(W/k2);
%     s  = 0;  cnt = 0;
%     for i = 1:k1
%         for j = 1:k2
%             blk   = channel((i-1)*bh+1:i*bh, (j-1)*bw+1:j*bw);
%             Imax  = max(blk(:));
%             Imin  = min(blk(:));
%             if Imin > 0 && Imax > 0
%                 s   = s + (Imax/Imin)^2;
%                 cnt = cnt + 1;
%             end
%         end
%     end
%     if cnt > 0
%         eme = (2/(k1*k2)) * log(s/cnt + eps);
%     else
%         eme = 0;
%     end
% end
% 
% function v = LOGAMEE(channel, k1, k2)
% % Log-based Agaian Measure of Enhancement on [0,255] luminance.
%     [H,W] = size(channel);
%     bh = floor(H/k1);
%     bw = floor(W/k2);
%     s  = 0;  cnt = 0;
%     for i = 1:k1
%         for j = 1:k2
%             blk  = channel((i-1)*bh+1:i*bh, (j-1)*bw+1:j*bw);
%             Imax = max(blk(:));
%             Imin = min(blk(:));
%             denom = Imax + Imin;
%             if denom > 0
%                 t = (Imax - Imin) / (denom + eps);
%                 if t > 0
%                     s   = s + t * log(t + eps);
%                     cnt = cnt + 1;
%                 end
%             end
%         end
%     end
%     if cnt > 0
%         v = (2/(k1*k2)) * abs(s);
%     else
%         v = 0;
%     end
% end
 
% %% ── UCIQE ────────────────────────────────────────────────────────────────
% function uciqe = compute_UCIQE(img, w1, w2, w3)
% % Yang & Sowmya (2015)  IEEE TIP
% %
% % KEY FIX: sigma_c is normalised by max possible chroma in Lab (~127),
% % con_l is already divided by 100 (L* range), giving all terms in [0,1].
% 
%     lab = rgb2lab(img);           % L*: [0,100]   a*,b*: [~-128, ~127]
%     L   = lab(:,:,1);
%     a   = lab(:,:,2);
%     b   = lab(:,:,3);
% 
%     % Chroma standard deviation – normalise to [0,1]
%     chroma  = sqrt(a.^2 + b.^2); % range roughly [0, 180]
%     sigma_c = std(chroma(:)) / 128;   % ← FIX: normalise by max chroma
% 
%     % Luminance contrast: top 1% minus bottom 1% of L*, divided by 100
%     L_sort  = sort(L(:));
%     n       = numel(L_sort);
%     lo      = max(1,   round(0.01*n));
%     hi      = min(n,   round(0.99*n));
%     con_l   = (L_sort(hi) - L_sort(lo)) / 100;   % ← FIX: /100
% 
%     % Mean saturation from HSV (already in [0,1])
%     hsv  = rgb2hsv(img);
%     mu_s = mean(hsv(:,:,2), 'all');
% 
%     uciqe = w1*sigma_c + w2*con_l + w3*mu_s;
% end

%%%Underwater Color Image Quality Metric%%%%%%%
function Qualty_Val=compute_UCIQE(I,Coe_Metric)

%%% Trained coefficients are c1=0.4680, c2=0.2745, c3=0.2576.
%% UCIQE=c1*Var_Chr+c2*Con_lum+c3*Aver_Sat
%%%%%%%   Var_chr   is ¦Òc : the standard deviation of chroma
%%%%%%%   Con_lum is conl: the contrast of luminance
%%%%%%%   Aver_Sat  is ¦Ìs : the average of saturation
%%%%%%%   Coe_Metric=[c1, c2, c3]are weighted coefficients.
    if nargin==1
        %% According to training result mentioned in the paper:
        %% Obtained coefficients are c1=0.4680, c2=0.2745, c3=0.2576.
        Coe_Metric=[0.4680    0.2745    0.2576];
    end
    %%%Transform to Lab color space
    cform = makecform('srgb2lab');
    Img_lab = applycform(I, cform);
    
    Img_lum=double(Img_lab(:,:,1));
    Img_lum=Img_lum./255+ eps;
    
    Img_a=double(Img_lab(:,:,2))./255;
    Img_b=double(Img_lab(:,:,3))./255;
    %%%% Chroma
    Img_Chr=sqrt(Img_a(:).^2+Img_b(:).^2);
    %%%% Saturation
    Img_Sat=Img_Chr./sqrt(Img_Chr.^2+Img_lum(:).^2);
    
    %% Average of saturation
    Aver_Sat=mean(Img_Sat);
    %% Average of Chroma
    Aver_Chr=mean(Img_Chr);
    %%% Variance of Chroma
    Var_Chr =sqrt(mean((abs(1-(Aver_Chr./Img_Chr).^2))));
    %%% Contrast of luminance
    Tol=stretchlim(Img_lum);
    Con_lum=Tol(2)-Tol(1);
    %%% get final quality value
    Qualty_Val=Coe_Metric(1)*Var_Chr+Coe_Metric(2)*Con_lum+Coe_Metric(3)*Aver_Sat;
end
% %% ── CCF ──────────────────────────────────────────────────────────────────
% function ccf = compute_CCF(img, w1, w2, w3)
% % Wang et al. (2018)  Computers & Electrical Engineering
% %
% % KEY FIX: all sub-indices computed on [0,255] values.
% % This produces the natural 15-35 output range of the original paper.
% 
%     R = double(img(:,:,1));   % [0,255]
%     G = double(img(:,:,2));
%     B = double(img(:,:,3));
% 
%     %% Colorfulness Index (C) — Hasler & Suesstrunk 2003, on [0,255]
%     rg     = R - G;
%     yb     = 0.5*(R + G) - B;
%     mu_rg  = mean(rg(:));
%     mu_yb  = mean(yb(:));
%     sig_rg = std(rg(:));
%     sig_yb = std(yb(:));
%     C = sqrt(sig_rg^2 + sig_yb^2) + 0.3*sqrt(mu_rg^2 + mu_yb^2);
%     % C is naturally in ~[0, 100] range on 8-bit images
% 
%     %% Contrast Index (K) — global Michelson on [0,255]
%     gray  = 0.299*R + 0.587*G + 0.114*B;
%     Imax  = max(gray(:));
%     Imin  = min(gray(:));
%     K     = (Imax - Imin) / (Imax + Imin + eps);
%     % K in [0,1]
% 
%     %% Fog Density Index (F) — dark channel prior, normalised to [0,1]
%     % FIX: compute on [0,1] image just for dark channel ratio, then keep [0,1]
%     img01   = double(img) / 255;
%     dark_ch = min(img01, [], 3);
%     dark_ch = imerode(dark_ch, ones(15));   % min-filter patch 15x15
%     F       = mean(dark_ch(:));             % in [0,1]; larger = more fog
% 
%     % Scale terms so all contribute comparably (matching Wang et al. Table II)
%     % C ~ [0,100], K ~ [0,1], F ~ [0,1]  →  multiply K and F by 100
%     ccf = w1*C + w2*(K*100) - w3*(F*100);
% end

function [quality] = compute_CCF(im)
    quality=1;
end

% function [quality] = compute_CCF(im)
% 
% %-------------CCF_colorfulness -----------------
%     imColor = double(im);
% 
%     R = imColor(:,:,1);
%     G = imColor(:,:,2);
%     B = imColor(:,:,3);
% 
%     RR = log(R+0.00001) - mean2(log(R+0.00001));
%     GG = log(G+0.00001) - mean2(log(G+0.00001));
%     BB = log(B+0.00001) - mean2(log(B+0.00001));
% 
%     alpha = RR-GG;
%     beta = 0.5*(RR+GG)-BB;
% 
%     mu_alpha=mean(mean(alpha));
%     mu_beta=mean(mean(beta));
%     var_alpha=var(var(alpha));
%     var_beta=var(var(beta));
% 
%     CCF_colorfulness=1000*((sqrt(var_alpha+var_beta)+0.3*sqrt(mu_alpha*mu_alpha+mu_beta*mu_beta))/85.59);    
% 
% %-------------CCF_contrast----------------------
% 
%     im1=rgb2gray(im);
%     CCF_contrast = CCFcontrast(im1);
% 
% %-------------CCF_FADE--------------------------
% 
%     CCF_FADE = FADE(im);
% 
% %------------ normalization ------------------
% 
%     CCF_colorfulness=mapminmax(CCF_colorfulness,1,10);
%     CCF_contrast=mapminmax(CCF_contrast,1,10);
%     CCF_FADE=10-mapminmax(CCF_FADE,1,10);
% 
% % ------------calculate image quality with coefficients---------------------
% 
%     c=[0.17593 0.61759 0.33988 ];
%     quality = c(1)*(CCF_colorfulness) + c(2)*(CCF_contrast) + c(3)*(CCF_FADE)   ;
% 
% end
% 
