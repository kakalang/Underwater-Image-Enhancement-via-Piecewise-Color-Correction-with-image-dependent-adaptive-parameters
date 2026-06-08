function [enhanced_img, color_corrected_img] = PCDE_Enhancement_adaptive(raw_img)
    % Main pipeline for Adaptive PCDE underwater image enhancement
    
    % Step 1: Piecewise Color Correction (PCC)
    color_corrected_img = PiecewiseColorCorrection(raw_img);
    
    % Step 2: Convert to HSV and extract the V channel
    hsv_img = rgb2hsv(color_corrected_img);
    V = hsv_img(:, :, 3);
    
    V_scaled = log(V + 1e-6);
    V_scaled = (V_scaled - min(V_scaled(:))) / ...
              (max(V_scaled(:)) - min(V_scaled(:)) + 1e-6);

    % Step 3: Dual Prior Layer Decomposition
    [B_scaled, D_scaled] = DualPriorLayerDecomposition(V_scaled);

    B = B_scaled;
    D = D_scaled;
    
    % Step 4: Adaptive Base Layer Enhancement
    B_enhanced = BaseLayerEnhancement(B);
    
    % Step 5: Adaptive Detail Layer Enhancement
    D_enhanced = DetailLayerEnhancement(D);
    
    % Step 6: Recombine
    V_enhanced = B_enhanced + 2 * D_enhanced;
    V_enhanced = min(max(V_enhanced,0),1);
    
    hsv_img(:,:,3) = V_enhanced;
    enhanced_img = hsv2rgb(hsv_img) * 255;
end


function I_CR = PiecewiseColorCorrection(I)

    I = double(I);

    I_mean = [mean2(I(:,:,1)), mean2(I(:,:,2)), mean2(I(:,:,3))];
    I_ref = median(I_mean);

    I_max = [max(I(:,:,1),[],'all'), max(I(:,:,2),[],'all'), max(I(:,:,3),[],'all')];
    I_min = [min(I(:,:,1),[],'all'), min(I(:,:,2),[],'all'), min(I(:,:,3),[],'all')];

    alpha = max(255 ./ (I_max - I_min + eps));
    beta  = max(I_mean / 255);

    cast_strength = std(I_mean)/mean(I_mean);              % ********
    alpha = alpha * (1 + cast_strength);                  % ********
    beta  = beta  * (1 + 0.5*cast_strength);             % ********

    I_CR = zeros(size(I));

    for c = 1:3

        Ic = I(:,:,c);
        Ic_mean = I_mean(c);

        mask1 = Ic > Ic_mean;
        mask2 = Ic <= Ic_mean;

        temp = zeros(size(Ic));

        temp(mask1) = I_ref + alpha*(Ic(mask1)-Ic_mean);
        temp(mask2) = I_ref - beta*(Ic_mean-Ic(mask2));

        I_CR(:,:,c) = temp;
    end

    I_CR = uint8(min(max(I_CR,0),255));
end


function [B,D] = DualPriorLayerDecomposition(V)

    lambda1 = 0.25;
    lambda2 = 0.025;
    iter = 20;

    [hei,wid] = size(V);

    fx = [1,-1];
    fy = [1;-1];

    otfFx = psf2otf(fx,[hei wid]);
    otfFy = psf2otf(fy,[hei wid]);

    DxDy = abs(otfFx).^2 + abs(otfFy).^2;

    B = V;

    C  = zeros(hei,wid*2);
    E  = zeros(hei,wid*2);
    L1 = zeros(hei,wid*2);
    L2 = zeros(hei,wid*2);

    ro1 = 1;
    ro2 = 1;

    DiffS = [-imfilter(V,fx,'circular'), -imfilter(V,fy,'circular')];

    for i = 1:iter

        CL = C + L1/ro1;
        EL = DiffS - E - L2/ro2;

        C1 = CL(:,1:wid);
        C2 = CL(:,wid+1:end);

        E1 = EL(:,1:wid);
        E2 = EL(:,wid+1:end);

        Nomi = fft2(V) ...
             + ro1*conj(otfFx).*fft2(C1) ...
             + ro1*conj(otfFy).*fft2(C2) ...
             + ro2*conj(otfFx).*fft2(E1) ...
             + ro2*conj(otfFy).*fft2(E2);

        Denomi = 1 + (ro1+ro2).*DxDy;

        B = real(ifft2(Nomi./Denomi));

        DiffB = [-imfilter(B,fx,'circular'), -imfilter(B,fy,'circular')];

        tmp = DiffB - L1/ro1;
        C = sign(tmp).*max(abs(tmp)-lambda1/ro1,0);

        tmp2 = DiffS - DiffB - L2/ro2;
        E = tmp2;
        E(tmp2.^2 < 2*lambda2/ro2) = 0;

        L1 = L1 + ro1*(C-DiffB);
        L2 = L2 + ro2*(E-DiffS+DiffB);

        ro1 = ro1*4;
        ro2 = ro2*4;
    end

    D = V - B;
end



function B_E = BaseLayerEnhancement(B)
    % Eq. 7: Base Layer enhancement utilizing local block dominants
    K_size = 19;
    %delta = 2;
    brightness = mean(B(:));
    contrast = std2(B);                                  % ********     
    theta = 0.55 + 0.4*(1-brightness);                  % ********
    delta = 1.2 + 2*(1-contrast);

    
    % Extract low-frequency component using local mean via box filter
    u_B = imboxfilt(B, [K_size, K_size]);
    

    % Unsharp masking amplification
    B_EK = u_B + delta * (B - u_B);
    
    % Clip values to >=0 to prevent imaginary outcomes during fractional power
    B_EK = max(B_EK, 0);
    B_E = B_EK .^ theta;
end

function D_E = DetailLayerEnhancement(D)
    % Eq. 8: Non-linear stretch for Detail Layer texture sharpening
    % Providing missing sigma parameter omitted in the original paper
    sigma = 0.8; 
    max_D = max(abs(D(:)));

    if max_D == 0
        D_E = D;
        return;
    end

    D_E = sign(D) .* ((abs(D) / max_D) .^ sigma) .* max_D;
end