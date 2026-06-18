// ============================================================
//  Batch Scale Bar + Channel Split Macro — 20x Fluorescence
//  Fiji/ImageJ (.ijm)
//
//  Reads ND2 files directly — no TIFF conversion needed.
//  Bio-Formats preserves channel order and metadata from
//  NIS-Elements acquisition.
//
//  Camera  : Prime 95B (11 µm pixel, 2×2 binning)
//  Objective: Plan Apo λ 20x (NA 0.75)
//  Pixel size: 1.0940 µm/px
//
//  Dyes: Phalloidin (green, Ch1) + DAPI (blue, Ch2)
//
//  Saves three PNGs per input file:
//         filename_CH1_Phalloidin_scalebar.png
//         filename_CH2_DAPI_scalebar.png
//         filename_Merge_scalebar.png
//
//  HOW TO USE:
//  1. Drag this file onto the Fiji toolbar → click Run
//  2. Select INPUT folder  (your .nd2 files)
//  3. Select OUTPUT folder (PNGs saved here)
//  4. Check the summary dialog when done
// ============================================================

// ── SETTINGS ─────────────────────────────────────────────────

scaleBarLength    = 100;          // µm — 100 µm standard for 20x
barThickness      = 8;            // pixels
fontSize          = 28;           // pt
barColour         = "White";
barBackground     = "None";
barPosition       = "Lower Right";
suffix            = "_scalebar";

// Fallback pixel size — safety net only, ND2 metadata should
// always provide the correct pixel size automatically.
// Prime 95B (11 µm pixel) + 20x Plan Apo + 2×2 binning = 1.0940 µm/px
fallbackPixelSize = 1.0940;       // µm per pixel

// Channel assignment — verify on first run by checking which
// channel appears green vs blue
ch1Number  = 1;
ch1Name    = "Ethdium";
ch1LUT     = "Red";

ch2Number  = 2;
ch2Name    = "SYBR-14";
ch2LUT     = "Green";

// Optional 3rd channel
useThreeChannels = false;
ch3Number  = 3;
ch3Name    = "Ch3";
ch3LUT     = "Red";

// ── END SETTINGS ─────────────────────────────────────────────

inputDir  = getDirectory("Select INPUT folder  (.nd2 files)");
outputDir = getDirectory("Select OUTPUT folder (PNG files saved here)");

fileList = getFileList(inputDir);

scaleBarCmd = "width="       + scaleBarLength
            + " height="     + barThickness
            + " font="       + fontSize
            + " color="      + barColour
            + " background=" + barBackground
            + " location=["  + barPosition + "]"
            + " bold"
            + " overlay";

setBatchMode(true);

processed    = 0;
skipped      = 0;
usedMetadata = 0;
usedFallback = 0;

for (i = 0; i < fileList.length; i++) {

    filename  = fileList[i];
    lowerName = toLowerCase(filename);

    if (endsWith(filename, "/") || endsWith(filename, "\\")) continue;

    // Process ND2 files only
    if (!endsWith(lowerName, ".nd2")) {
        skipped++;
        continue;
    }

    // ── Open ND2 via Bio-Formats ──────────────────────────────
    // "open=false" suppresses the Bio-Formats GUI dialog
    // "autoscale=true" normalises display range on open
    // "split_channels=false" keeps all channels in one stack
    run("Bio-Formats Importer",
        "open=[" + inputDir + filename + "]"
        + " autoscale color_mode=Composite"
        + " open_all_series split_channels=false"
        + " split_z=false split_timepoints=false"
        + " view=Hyperstack stack_order=XYCZT");

    originalTitle = getTitle();

    // ── Set scale ─────────────────────────────────────────────
    getPixelSize(unit, pw, ph);
    if (unit == "pixel" || unit == "" || pw == 1) {
        run("Set Scale...",
            "distance=1 known=" + fallbackPixelSize
            + " pixel=1 unit=um");
        print("INFO: No metadata in " + filename
            + " — used fallback (" + fallbackPixelSize + " µm/px)");
        usedFallback++;
    } else {
        usedMetadata++;
    }

    // ── Check channel count ───────────────────────────────────
    getDimensions(width, height, channels, slices, frames);
    if (channels < 2) {
        print("WARNING: " + filename + " has only "
            + channels + " channel(s) — skipping split, saving as-is.");
        run("Grays");
        run("Scale Bar...", scaleBarCmd);
        run("Flatten");
        dotIndex = lastIndexOf(filename, ".");
        baseName = substring(filename, 0, dotIndex);
        saveAs("PNG", outputDir + baseName + "_Merge" + suffix + ".png");
        close("*");
        processed++;
        continue;
    }

    dotIndex = lastIndexOf(filename, ".");
    baseName = substring(filename, 0, dotIndex);

    // ── Channel 1 ─────────────────────────────────────────────
    selectWindow(originalTitle);
    run("Duplicate...", "duplicate channels=" + ch1Number);
    run("Grays");
    resetMinAndMax();
    run(ch1LUT);
    run("Scale Bar...", scaleBarCmd);
    run("Flatten");
    saveAs("PNG", outputDir + baseName + "_CH" + ch1Number
                            + "_" + ch1Name + suffix + ".png");
    close();

    // ── Channel 2 ─────────────────────────────────────────────
    selectWindow(originalTitle);
    run("Duplicate...", "duplicate channels=" + ch2Number);
    run("Grays");
    resetMinAndMax();
    run(ch2LUT);
    run("Scale Bar...", scaleBarCmd);
    run("Flatten");
    saveAs("PNG", outputDir + baseName + "_CH" + ch2Number
                            + "_" + ch2Name + suffix + ".png");
    close();

    // ── Channel 3 (optional) ──────────────────────────────────
    if (useThreeChannels && channels >= 3) {
        selectWindow(originalTitle);
        run("Duplicate...", "duplicate channels=" + ch3Number);
        run("Grays");
        resetMinAndMax();
        run(ch3LUT);
        run("Scale Bar...", scaleBarCmd);
        run("Flatten");
        saveAs("PNG", outputDir + baseName + "_CH" + ch3Number
                                + "_" + ch3Name + suffix + ".png");
        close();
    }

    // ── Merge ─────────────────────────────────────────────────
    selectWindow(originalTitle);
    run("Make Composite", "display=Composite");

    Stack.setChannel(ch1Number);
    run("Grays");
    resetMinAndMax();
    run(ch1LUT);

    Stack.setChannel(ch2Number);
    run("Grays");
    resetMinAndMax();
    run(ch2LUT);

    if (useThreeChannels && channels >= 3) {
        Stack.setChannel(ch3Number);
        run("Grays");
        resetMinAndMax();
        run(ch3LUT);
    }

    run("Stack to RGB");
    mergeTitle = getTitle();
    selectWindow(mergeTitle);
    run("Scale Bar...", scaleBarCmd);
    run("Flatten");
    saveAs("PNG", outputDir + baseName + "_Merge" + suffix + ".png");

    close("*");
    processed++;
}

setBatchMode(false);

// ── Log summary ───────────────────────────────────────────────
print("\n── Batch Scale Bar + Split Channels — Summary ───────");
print("Files processed : " + processed);
print("  Used metadata : " + usedMetadata);
print("  Used fallback : " + usedFallback
    + "  (" + fallbackPixelSize + " µm/px)");
print("Files skipped   : " + skipped + "  (non-nd2 or subfolder)");
print("Outputs saved to: " + outputDir);
print("─────────────────────────────────────────────────────");

showMessage("Done!",
    "Finished processing " + processed + " image(s).\n\n"
  + "For each input file, three PNGs were saved:\n"
  + "  filename_CH" + ch1Number + "_" + ch1Name + suffix + ".png\n"
  + "  filename_CH" + ch2Number + "_" + ch2Name + suffix + ".png\n"
  + "  filename_Merge" + suffix + ".png\n\n"
  + "Scale bar : " + scaleBarLength + " µm  |  "
  + "Font : " + fontSize + " pt  |  "
  + barColour + "\n\n"
  + "Used metadata : " + usedMetadata + " file(s)\n"
  + "Used fallback : " + usedFallback + " file(s)\n\n"
  + "Check Window > Log for per-file details.\n\n"
  + "Output folder:\n" + outputDir);

// ============================================================
//  TROUBLESHOOTING
// ============================================================
//
//  Problem: "Bio-Formats Importer" error on first run
//  Fix: Make sure the Bio-Formats plugin is installed.
//       In Fiji: Help > Update > Manage update sites
//       Enable "Bio-Formats" if not already ticked, then restart.
//
//  Problem: Channels are swapped (Phalloidin appears blue)
//  Fix: Swap ch1Name/ch1LUT with ch2Name/ch2LUT in SETTINGS
//
//  Problem: Bio-Formats dialog keeps popping up
//  Fix: This means the "open=false" flag isn't suppressing it
//       on your Fiji version. Just click OK each time, or
//       go to Plugins > Bio-Formats > Bio-Formats Plugins
//       Configuration and set "Do not display" for the options.
//
//  Problem: Scale bar looks wrong
//  Fix: ND2 metadata should set this automatically. Check
//       Image > Show Info (Ctrl+I) for pixel size to verify.
//
//  Problem: Only 1 file processed / others skipped
//  Fix: Make sure your files end in .nd2 (lowercase).
//       Rename if needed.
// ============================================================
