function [enhanced_img, color_corrected_img] = PCDE_Enhancement(raw_img)
    % Main pipeline for PCDE underwater image enhancement
    
    % Step 1: Piecewise Color Correction (PCC)
    color_corrected_img = PiecewiseColorCorrection(raw_img);
    
    % Step 2: Convert to HSV and extract the V channel
    hsv_img = rgb2hsv(color_corrected_img);
    V = hsv_img(:, :, 3);
    
    V_scaled = V;
    V_scaled = log(V_scaled + 1e-6);
    V_scaled = (V_scaled - min(V_scaled(:))) / (max(V_scaled(:)) - min(V_scaled(:)) + 1e-6);
    % Step 3: Dual Prior Layer Decomposition using ADMM
    [B_scaled, D_scaled] = DualPriorLayerDecomposition(V_scaled);

    B = B_scaled;
    D = D_scaled;
    
    % Step 4: Base Layer Enhancement
    B_enhanced = BaseLayerEnhancement(B);
    
    % Step 5: Detail Layer Enhancement
    D_enhanced = DetailLayerEnhancement(D);
    
    % Step 6: Recombine the layers and convert back to RGB
    V_enhanced = B_enhanced + 2 * D_enhanced;
    V_enhanced = min(max(V_enhanced, 0), 1); % Clip to [0,1] bounds
    
    hsv_img(:, :, 3) = V_enhanced;
    enhanced_img = hsv2rgb(hsv_img) * 255;
end

function I_CR = PiecewiseColorCorrection(I)
    % Eq. 1-4: Piecewise color correction to eliminate color cast
    I = double(I);
    
    % Eq. 1: Calculate the mean of each channel
    I_mean = [mean(mean(I(:,:,1))), mean(mean(I(:,:,2))), mean(mean(I(:,:,3)))];
    
    % Eq. 2: Reference mean
    I_ref = max(I_mean);
    
    I_max = [max(max(I(:,:,1))), max(max(I(:,:,2))), max(max(I(:,:,3)))];
    I_min = [min(min(I(:,:,1))), min(min(I(:,:,2))), min(min(I(:,:,3)))];
    
    % Eq. 3: Gain correction factors
    alpha = max(255 ./ (I_max - I_min + eps));
    beta  = max(I_mean / 255);
    
    I_CR = zeros(size(I));
    for c = 1:3
        Ic = I(:,:,c);
        Ic_mean = I_mean(c);
        
        % Split conditions based on the channel's mean threshold
        mask_greater = Ic > Ic_mean;
        mask_less_eq = Ic <= Ic_mean;
        
        Ic_cr = zeros(size(Ic));
        % Eq. 4: Piecewise transformation
        Ic_cr(mask_greater) = I_ref + alpha * (Ic(mask_greater) - Ic_mean);
        Ic_cr(mask_less_eq) = I_ref - beta * (Ic_mean - Ic(mask_less_eq));
        
        I_CR(:,:,c) = Ic_cr;
    end
    
    % Constrain to valid image ranges
    I_CR = uint8(min(max(I_CR, 0), 255));
end

function [B, D] = DualPriorLayerDecomposition(V)
    % ADMM solver for minimizing Eq. 5 based on Liang et al. CVPR 2018
    % This matches the exact algorithmic heuristics (e.g., parameter continuation) 
    % used in the original source code cited by the PCDE authors.
    
    % --- Hyperparameters defined in PCDE ---
    lambda1 = 0.25;  % Spatial prior weight
    lambda2 = 0.025; % Texture prior weight
    iter = 20;       % PCDE recommended iterations
    
    [hei, wid] = size(V);

    % --- Gradient filters ---
    fx = [1, -1];
    fy = [1; -1];
    otfFx = psf2otf(fx, [hei, wid]);   
    otfFy = psf2otf(fy, [hei, wid]);
    DxDy = abs(otfFy).^2 + abs(otfFx).^2;

    % --- Initialization ---
    B = V;
    % Liang's code concatenates the X and Y components horizontally
    C  = zeros(hei, wid*2);
    E  = zeros(hei, wid*2);
    L1 = zeros(hei, wid*2);
    L2 = zeros(hei, wid*2);
    
    % Initial penalty parameters
    ro1 = 1;
    ro2 = 1;
    
    % Precompute gradients of the input V channel
    DiffS = [-imfilter(V, fx, 'circular'), -imfilter(V, fy, 'circular')];
    
    for i = 1:iter
        
        CL = C + L1./ro1;
        EL = DiffS - E - L2./ro2;
        
        %% 1. Update Base Layer (B)
        C1L1 = CL(:, 1:wid);
        C2L2 = CL(:, 1+wid:end);
        E1L3 = EL(:, 1:wid);
        E2L4 = EL(:, 1+wid:end);
        
        Nomi = fft2(V) + ro1.*conj(otfFx).*fft2(C1L1) + ro1.*conj(otfFy).*fft2(C2L2) ...
             + ro2.*conj(otfFx).*fft2(E1L3) + ro2.*conj(otfFy).*fft2(E2L4);
             
        Denomi = 1 + (ro1 + ro2) .* DxDy;
        B_new = real(ifft2(Nomi./Denomi));
        
        % Compute gradients of the new Base Layer
        DiffB = [-imfilter(B_new, fx, 'circular'), -imfilter(B_new, fy, 'circular')];
        
        %% 2. Update C (Spatial Prior via L1 Shrinkage)
        BL_C = DiffB - L1./ro1;
        C_new = sign(BL_C) .* max(abs(BL_C) - lambda1./ro1, 0);
        
        %% 3. Update E (Texture Prior via L0 Hard Thresholding)
        BL_E = DiffS - DiffB - L2./ro2;
        E_new = BL_E;
        temp = BL_E.^2;
        % Hard threshold condition derived from L0 norm
        t = temp < 2.*lambda2./ro2;
        E_new(t) = 0;
        
        %% 4. Update Lagrange Multipliers (L1, L2)
        L1_new = L1 + ro1 * (C_new - DiffB);
        L2_new = L2 + ro2 * (E_new - DiffS + DiffB);
        
        %% 5. Update Penalty Parameters (Continuation Strategy)
        % This aggressive scaling is what makes the L0 minimization actually converge
        ro1 = ro1 * 4;
        ro2 = ro2 * 4;
        
        %% Save variables for next iteration
        B  = B_new;
        C  = C_new;
        E  = E_new;
        L1 = L1_new;
        L2 = L2_new;
    end

    %% Calculate the final Detail Layer
    D = V - B;

    %figure;
    %subplot(1,3,1); imshow(V, []); title('Original V Channel');
    %subplot(1,3,2); imshow(B, []); title('Base Layer');
    %subplot(1,3,3); imshow(D, []); title('Detail Layer');
end

function B_E = BaseLayerEnhancement(B)
    % Eq. 7: Base Layer enhancement utilizing local block dominants
    K_size = 19;
    delta = 2;
    theta = 0.65; % Gamma correction parameter
    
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