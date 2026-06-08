clc; clear ;close all

images_dir=".\UIQS\D";
listing = cat(1, dir(fullfile(images_dir, '*.jpg')));
% The final output will be saved in this directory:
%results_dir = fullfile(images_dir, 'Result_all');
results_dir =".\UIEB\results_all";
% Preparations for saving resultss.
if ~exist(results_dir, 'dir'), mkdir(results_dir); end

for i_img = 1:1:length(listing)
    Input = imread(fullfile(images_dir,listing(i_img).name));  
    [~, img_name, ~] = fileparts(listing(i_img).name);
    img_name = strrep(img_name, '_input', '');
        
    [Result, color_corrected_img] = PCDE_Enhancement(Input);
    imwrite(uint8(Result), fullfile(results_dir, [img_name, '_PCDE.jpg']));
    %imwrite(uint8(color_corrected_img), fullfile(results_dir, [img_name, '_CC.jpg']));
end
