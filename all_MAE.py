import cv2
import numpy as np
from pathlib import Path

# Configuration
BASE_DIR = Path(__file__).parent / "UID2021"  # Point this to your main folder

def calculate_image_diff(path1, path2):
    img1 = cv2.imread(str(path1))
    img2 = cv2.imread(str(path2))
    
    if img1 is None or img2 is None:
        return None
    
    # Convert to float to avoid overflow during subtraction
    diff = np.mean(np.abs(img1.astype("float") - img2.astype("float")))
    return diff

def main():
    if not BASE_DIR.exists():
        print(f"Error: Directory {BASE_DIR} not found.")
        return

    # Iterate through each Letter Folder (A, B, C, etc.)
    for letter_folder in BASE_DIR.iterdir():
        if not letter_folder.is_dir():
            continue
            
        print(f"Processing Letter Folder: {letter_folder.name}")
        letter_diffs = []

        # Iterate through the 10 subfolders inside the letter folder
        for subfolder in letter_folder.iterdir():
            if not subfolder.is_dir():
                continue

            # Find the two specific files
            pcde_path = next(subfolder.glob("*CC.jpg"), None)
            original_path = next(subfolder.glob("*CC_original.jpg"), None)

            if pcde_path and original_path:
                diff = calculate_image_diff(pcde_path, original_path)
                if diff is not None:
                    letter_diffs.append(diff)
            else:
                print(f"  Warning: Missing pair in {subfolder.name}")

        # Calculate and display the average for this letter folder
        if letter_diffs:
            avg_diff = sum(letter_diffs) / len(letter_diffs)
            print(f"--- Average Difference for {letter_folder.name}: {avg_diff:.4f} ---\n")
        else:
            print(f"--- No valid image pairs found in {letter_folder.name} ---\n")

if __name__ == "__main__":
    main()