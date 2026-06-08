%% ===============================================================
% Process all SI images inside nested folders
% Save result as:
%
% ERI_<subfoldername>_PCDE.jpg
%
% Example:
% If folder name is 23
% Output = ERI_23_PCDE.jpg
%% ===============================================================

clear; clc;

root_dir = ".\UID2021";

%% First-level folders
lvl1 = dir(root_dir);
lvl1 = lvl1([lvl1.isdir]);
lvl1 = lvl1(~ismember({lvl1.name},{'.','..'}));

for i = 1:length(lvl1)

    folder1 = fullfile(root_dir, lvl1(i).name);

    %% Second-level folders
    lvl2 = dir(folder1);
    lvl2 = lvl2([lvl2.isdir]);
    lvl2 = lvl2(~ismember({lvl2.name},{'.','..'}));

    for j = 1:length(lvl2)

        folder2 = fullfile(folder1, lvl2(j).name);

        % Name of current subfolder
        subfolder_name = lvl2(j).name;

        fprintf('\nChecking folder: %s\n', folder2);

        %% Find SI images
        imgs1 = dir(fullfile(folder2,'SI*.jpg'));
        imgs2 = dir(fullfile(folder2,'SI*.png'));
        imgs3 = dir(fullfile(folder2,'SI*.bmp'));
        imgs4 = dir(fullfile(folder2,'SI*.jpeg'));

        SI_files = [imgs1; imgs2; imgs3; imgs4];

        if isempty(SI_files)
            fprintf('No SI image found.\n');
            continue;
        end

        %% Process SI image(s)
        for k = 1:length(SI_files)

            img_path = fullfile(folder2, SI_files(k).name);

            fprintf('Processing: %s\n', img_path);

            Input = imread(img_path);

            %% Run PCDE
            [Result, color_corrected_img] = PCDE_Enhancement(Input);

            %% New filename
            %new_name = ['ERI_' subfolder_name '_PCDE-MEDdt.jpg'];
            

            %save_path = fullfile(folder2, new_name);

            %imwrite(uint8(Result), save_path);
            imwrite(uint8(color_corrected_img), fullfile(folder2, ['ERI_' subfolder_name '_CC.jpg']));

            %fprintf('Saved: %s\n', save_path);

        end
    end
end

fprintf('\nAll folders completed.\n');