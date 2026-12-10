# =============================================================================
# PIVOT (VCS 1916) - Baseline silviculture and instance consolidation (script 2)
#
# MR1 section 5.1.2 (second half): applies the common-practice treatment
# schedule (PDD Table 51) to the adjusted curves of script 1, then weights the
# results by the instance composition (area by substratum x age class).
#
# Input : <Instance ID>_CR_curves.csv  - output of script 1 (adjusted curves)
#         Instance area file (.xlsx)   - area (ha) by substratum x age class
# Version: 1.4 (2026-12-08) - exports the population x project year table (input of script 3)
#          1.3 (2026-12-04) - fixes duplicated project year 0 when past_treatments = TRUE
#          1.2 (2026-12-02) - adds project year 0 (T0) and the composition table
#
# Output: <Instance ID>_BL_composition.csv - instance composition (MR1 Tables 48-49 format)
#         <Instance ID>_BL_volumes.csv - standing, harvested, extracted and loss
#         volume (m3 and m3/ha) by project year, by substratum and instance total
#         <Instance ID>_BL_populations_yearly.csv - one row per population x project year (input of script 3)
# =============================================================================


# ---- BLOCK 1: PARAMETERS ----------------------------------------------------
# The only block to edit. Files, name lookup, starting ages, treatment
# schedule, harvest losses and simulation options.

script_version   <- "1.4"

curves_file      <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/ACA_ERA_002/Inputdata/ACA_2021_ERA_002_CR_curves.csv"
composition_file <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/ACA_ERA_002/Inputdata/ACA_2021_ERA_002_area_values_winrock.xlsx"

output_dir       <- dirname(curves_file)                 # outputs saved next to the curves

# Substratum names in the area file -> names used in the scripts
substratum_names <- c("Broadleaf" = "Broadleaf", "Coniferous" = "Conifer", "Mixedwood" = "Mixed")

# Stand age at project start by age class
# PIVOT assumption (not in PDD/MR1): class midpoint, >80 = 90; JIN/JIR = 50 and VIN/VIR = 80 as in script 1.
# Age classes as in PDD p. 131 (1-20, 21-40, 41-60, 61-80, 81+, JIN/JIR, VIN/VIR)
class_start_age <- c("Age 1-20" = 10, "Age 21-40" = 30, "Age 41-60" = 50, "Age 61-80" = 70,
                     "Age 81+"  = 90, "JIN/JIR"   = 50, "VIN/VIR"   = 80)

# Treatment schedule - PDD Table 51 (p. 136) / MR1 Table 47 (p. 147)
# - Selection cuts every 15 years from age 50 (PDD p. 20 and p. 85), up to 185
# - Mixed substratum follows broadleaf (PDD p. 20, 81, 85)
# - Boreal Mixed follows Boreal broadleaf (PIVOT decision; note PDD p. 58, criterion 2)
# - commercial = FALSE: removed volume is all left on site (loss), nothing extracted
sel   <- seq(50, 185, by = 15)                           # 50, 65, ... 185
sched <- function(stratum, substratum, treatment, age, harvest_pct, commercial)
  data.frame(stratum, substratum, treatment, age, harvest_pct, commercial)

treatments <- rbind(
  # Boreal
  sched("Boreal",    "Conifer",   "Harvest",                50,  1.00, TRUE),
  sched("Boreal",    "Broadleaf", "Commercial thinning",    50,  0.50, TRUE),
  sched("Boreal",    "Broadleaf", "Harvest",                70,  1.00, TRUE),
  sched("Boreal",    "Mixed",     "Commercial thinning",    50,  0.50, TRUE),
  sched("Boreal",    "Mixed",     "Harvest",                70,  1.00, TRUE),
  # Mixed forest
  sched("Mixed",     "Conifer",   "Selection cut",          sel, 0.35, TRUE),
  sched("Mixed",     "Broadleaf", "Precommercial thinning", 30,  0.30, FALSE),
  sched("Mixed",     "Broadleaf", "Selection cut",          sel, 0.30, TRUE),
  sched("Mixed",     "Mixed",     "Precommercial thinning", 30,  0.30, FALSE),
  sched("Mixed",     "Mixed",     "Selection cut",          sel, 0.30, TRUE),
  # Deciduous forest
  sched("Deciduous", "Conifer",   "Selection cut",          sel, 0.35, TRUE),
  sched("Deciduous", "Broadleaf", "Precommercial thinning", 30,  0.30, FALSE),
  sched("Deciduous", "Broadleaf", "Selection cut",          sel, 0.30, TRUE),
  sched("Deciduous", "Mixed",     "Precommercial thinning", 30,  0.30, FALSE),
  sched("Deciduous", "Mixed",     "Selection cut",          sel, 0.30, TRUE)
)

# Harvest loss (share of harvested volume left on site) - IPCC 2006, Vol. 4, Ch. 4, p. 4.14
# Mixed = broadleaf value (PIVOT decision)
harvest_loss <- data.frame(
  substratum = c("Conifer", "Mixed", "Broadleaf"),
  loss       = c(0.08,      0.10,    0.10)
)

past_treatments <- FALSE   # FALSE: stands start at the curve value for their age today
                           # TRUE : stands treated since age 0 (old Excel approach, comparison only)
max_age         <- 200     # last stand age simulated (same range as script 1)
# Regrowth after a cut: harvested share regrows immediately along the adjusted curve (PIVOT decision)

library(readxl)

treatments
harvest_loss

# ---- BLOCK 2: INSTANCE COMPOSITION -----------------------------------------
# What this block does:
#   1. Reads the adjusted curves from script 1 (_CR_curves.csv) and takes from
#      it the stratum of the instance (e.g. Deciduous). The instance ID is taken
#      from the file name (ACA_2021_ERA_002_CR_curves.csv -> ACA_2021_ERA_002).
#   2. Reads the instance area file: one line per substratum x age class with
#      its area in ha (e.g. "Broadleaf_Age 21-40" = 52.9 ha).
#   3. Splits each label into substratum ("Broadleaf") and age class
#      ("Age 21-40"), translates the substratum name with substratum_names
#      (Coniferous -> Conifer, Mixedwood -> Mixed) and adds the stand age at
#      project start from class_start_age (Age 21-40 -> 30).
#   4. Stops with an error if a substratum or age class is not in block 1.
#   5. Saves the instance composition in the format of MR1 Tables 48-49
#      (p. 148): instance area, forest composition by substratum (%) and forest
#      class age (%), with the area in ha -> <Instance ID>_BL_composition.csv
#   6. Drops classes with 0 ha for the next blocks.
# Output: table "area" (substratum, age class, starting age, area in ha) and
#         <Instance ID>_BL_composition.csv

curves      <- read.csv(curves_file)
stratum     <- unique(curves$stratum)
instance_id <- sub("_CR_curves.csv$", "", basename(curves_file))

area <- as.data.frame(read_excel(composition_file))
names(area) <- c("label", "area_ha")
area$substratum <- unname(substratum_names[sub("_.*$", "", area$label)])    # text before "_"
area$age_class  <- sub("^[^_]*_", "", area$label)                           # text after "_"
area$start_age  <- unname(class_start_age[area$age_class])

if (any(is.na(area$substratum))) stop("Substratum not in substratum_names: ", paste(area$label[is.na(area$substratum)], collapse = ", "))
if (any(is.na(area$start_age)))  stop("Age class not in class_start_age: ",   paste(area$label[is.na(area$start_age)],  collapse = ", "))

# Instance composition (MR1 Tables 48-49 format)
total_ha   <- sum(area$area_ha)
comp_sub   <- tapply(area$area_ha, factor(area$substratum, levels = c("Conifer", "Mixed", "Broadleaf")), sum)
comp_class <- tapply(area$area_ha, factor(area$age_class,  levels = names(class_start_age)), sum)
comp_sub[is.na(comp_sub)] <- 0; comp_class[is.na(comp_class)] <- 0

composition <- data.frame(
  instance_id = instance_id,
  stratum     = stratum,
  parameter   = c("Instance area", rep("Forest composition", length(comp_sub)), rep("Forest class age", length(comp_class))),
  category    = c("Total", names(comp_sub), sub("^Age ", "", names(comp_class))),
  area_ha     = round(c(total_ha, comp_sub, comp_class), 2),
  percent     = round(100 * c(total_ha, comp_sub, comp_class) / total_ha, 2)
)
write.csv(composition, file.path(output_dir, paste0(instance_id, "_BL_composition.csv")), row.names = FALSE)

area <- area[area$area_ha > 0, c("substratum", "age_class", "start_age", "area_ha")]

cat(instance_id, stratum, "| total area (ha):", round(sum(area$area_ha), 2), "\n")
composition[, c("parameter", "category", "area_ha", "percent")]

# ---- BLOCK 3: ONE HECTARE, YEAR BY YEAR -------------------------------------
# What this block does:
#   For each substratum and starting age present in the instance (block 2), it
#   simulates one hectare from its starting age up to max_age, applying the
#   treatment schedule of block 1 for the instance stratum.
#   - The hectare is followed as "pieces" of forest of different ages. At the
#     start there is one piece: the whole hectare at its starting age.
#   - Standing volume each year = sum of (share of each piece x adjusted curve
#     volume at the age of that piece).
#   - At each treatment: harvested = % x standing volume; every piece keeps
#     (1 - %) of its share and the harvested share becomes a new piece of age 0
#     that regrows along the same adjusted curve (no delay).
#   - Extracted = harvested x (1 - loss) for commercial treatments, 0 otherwise;
#     loss = harvested - extracted (left on site).
#   - Project year 0 (T0) = stock at project start, before any treatment.
#     Project year 1 = first year, after the treatments due at the starting age.
#   - past_treatments = FALSE: the hectare starts at the curve value for its
#     starting age; only treatments from that age onward are applied.
#     past_treatments = TRUE: treatments are applied since age 0 (old Excel).
# Output: table "per_ha" (m3/ha), one row per substratum x starting age x age.

simulate_ha <- function(V, start_age, cuts, loss) {
  share <- 1; born <- 0                                   # pieces: share of the hectare and age at which they started
  first <- if (past_treatments) 0 else start_age
  res <- NULL
  for (a in first:max_age) {
    standing  <- sum(share * V[a - born + 1])             # V[1] = volume at age 0; before any treatment this year
    if (a == start_age) {                                 # T0: stock at project start, before any treatment
      res <- rbind(res, data.frame(age = a, project_year = 0, standing_m3_ha = standing,
                                   harvested_m3_ha = 0, extracted_m3_ha = 0, loss_m3_ha = 0))
    }
    harvested <- 0; extracted <- 0
    cut <- cuts[cuts$age == a, ]
    if (nrow(cut) == 1) {
      harvested <- cut$harvest_pct * standing
      extracted <- if (cut$commercial) harvested * (1 - loss) else 0
      share <- c(share * (1 - cut$harvest_pct), cut$harvest_pct)   # harvested share regrows from age 0
      born  <- c(born, a)
    }
    res <- rbind(res, data.frame(age             = a,
                                 project_year    = a - start_age + 1,                   # year 1 = project start
                                 standing_m3_ha  = sum(share * V[a - born + 1]),        # after any treatment
                                 harvested_m3_ha = harvested,
                                 extracted_m3_ha = extracted,
                                 loss_m3_ha      = harvested - extracted))
  }
  res[res$age >= start_age, ]                            # T0 and project years only (drops the past phase when past_treatments = TRUE)
}



per_ha <- NULL
for (s in unique(area$substratum)) {
  V    <- curves$adjusted_commercial_volume_m3_ha[curves$substratum == s][order(curves$age[curves$substratum == s])]
  cuts <- treatments[treatments$stratum == stratum & treatments$substratum == s, ]
  loss <- harvest_loss$loss[harvest_loss$substratum == s]
  for (a0 in unique(area$start_age[area$substratum == s])) {
    per_ha <- rbind(per_ha, data.frame(substratum = s, start_age = a0, simulate_ha(V, a0, cuts, loss)))
  }
}

table(per_ha$substratum, per_ha$start_age)                 # number of years simulated

# ---- BLOCK 4: INSTANCE BASELINE (CONSOLIDATION) -----------------------------
# What this block does:
#   1. Adds up the area of classes that share a substratum and starting age
#      (e.g. Broadleaf "Age 41-60" and "JIN/JIR" both start at 50).
#   2. Multiplies each simulated hectare of block 3 by its area (ha), giving
#      volumes in m3 for each substratum x starting age, by project year.
#   3. Keeps the project years covered by all classes (a stand starting at 80
#      reaches max_age in project year 121, so later years would be incomplete).
#   4. Sums by substratum and for the whole instance, by project year, and
#      adds the per-hectare values (m3 / area of the substratum or instance).
# Output: table "baseline" and file <Instance ID>_BL_volumes.csv:
#         standing, harvested, extracted and loss volume (m3 and m3/ha) by
#         project year, for each substratum and the instance total.

area_sa <- aggregate(area_ha ~ substratum + start_age, data = area, FUN = sum)
inst    <- merge(per_ha, area_sa, by = c("substratum", "start_age"))

vars <- c("standing", "harvested", "extracted", "loss")
for (v in vars) inst[[paste0(v, "_m3")]] <- inst[[paste0(v, "_m3_ha")]] * inst$area_ha

last_year <- min(tapply(inst$project_year, paste(inst$substratum, inst$start_age), max))
inst      <- inst[inst$project_year <= last_year, ]

by_sub <- aggregate(cbind(standing_m3, harvested_m3, extracted_m3, loss_m3) ~ substratum + project_year, data = inst, FUN = sum)
total  <- aggregate(cbind(standing_m3, harvested_m3, extracted_m3, loss_m3) ~ project_year, data = inst, FUN = sum)
total$substratum <- "Total"

baseline <- rbind(by_sub, total[, names(by_sub)])
sub_area <- c(tapply(area$area_ha, area$substratum, sum), Total = sum(area$area_ha))
baseline$area_ha <- sub_area[baseline$substratum]
for (v in vars) baseline[[paste0(v, "_m3_ha")]] <- baseline[[paste0(v, "_m3")]] / baseline$area_ha

baseline <- data.frame(instance_id = instance_id, stratum = stratum,
                       baseline[order(baseline$substratum, baseline$project_year), ])
rownames(baseline) <- NULL

write.csv(baseline, file.path(output_dir, paste0(instance_id, "_BL_volumes.csv")), row.names = FALSE)
write.csv(data.frame(instance_id = instance_id, stratum = stratum, inst),
          file.path(output_dir, paste0(instance_id, "_BL_populations_yearly.csv")), row.names = FALSE)   # one row per population x project year (input of script 3)

cat("Project years:", last_year, "\n")
print(baseline[baseline$substratum == "Total" & baseline$project_year %in% c(0, 1, 2, 16, 31, last_year),
               c("project_year", "standing_m3", "extracted_m3", "loss_m3", "standing_m3_ha")], digits = 5)

# ---- BLOCK 5: PLOT BASELINE VS ADJUSTED CURVE -------------------------------
# What this block does:
#   Compares, by project year, the baseline standing volume (block 4, with the
#   treatments) with the adjusted Chapman-Richards curve without treatments,
#   both applied to the same instance composition (same areas and starting
#   ages). One panel per substratum and one for the instance total (m3/ha).

nh <- merge(inst[, c("substratum", "start_age", "project_year", "age", "area_ha")],
            curves[, c("substratum", "age", "adjusted_commercial_volume_m3_ha")], by = c("substratum", "age"))
nh$curve_m3 <- nh$adjusted_commercial_volume_m3_ha * nh$area_ha

par(mfrow = c(2, 2))
for (s in c(unique(area$substratum), "Total")) {
  b <- baseline[baseline$substratum == s, ]
  x <- if (s == "Total") nh else nh[nh$substratum == s, ]
  curve_ha <- tapply(x$curve_m3, x$project_year, sum) / sub_area[s]
  plot(b$project_year, b$standing_m3_ha, type = "l", col = "steelblue", lwd = 2,
       ylim = c(0, max(curve_ha, b$standing_m3_ha)), main = paste(instance_id, "-", s),
       xlab = "Project year", ylab = "Standing volume (m3/ha)")
  lines(as.numeric(names(curve_ha)), curve_ha, col = "black", lwd = 2, lty = 2)
  legend("bottomright", c("Baseline (with treatments)", "Adjusted curve (no treatments)"),
         col = c("steelblue", "black"), lwd = 2, lty = c(1, 2), bty = "n", cex = 0.8)
}
par(mfrow = c(1, 1))


# ---- BLOCK 6: RUN LOG -------------------------------------------------------
# Saves <Instance ID>_run_log_BL.txt next to the outputs: date, script version,
# input files (name, size, MD5 checksum), R and package versions, and the
# parameter values used, so the VVB can trace and reproduce the output.

log_file <- file.path(output_dir, paste0(instance_id, "_run_log_BL.txt"))
in_files <- c(curves_file, composition_file)
writeLines(c(
  "PIVOT (VCS 1916) - Script 2: Baseline silviculture and instance consolidation",
  paste("Script version:", script_version),
  paste("Run date:      ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Instance:      ", instance_id, "| Stratum:", stratum, "| Area (ha):", round(sum(area$area_ha), 2)),
  "Input files:",
  paste0("  ", in_files, " | size (bytes): ", file.size(in_files), " | MD5: ", unname(tools::md5sum(in_files))),
  paste("Outputs:       ", paste0(instance_id, c("_BL_composition.csv", "_BL_volumes.csv", "_BL_populations_yearly.csv"), collapse = ", ")),
  paste("R version:     ", R.version.string),
  paste("readxl:        ", as.character(packageVersion("readxl"))),
  "", "Parameters:",
  paste("past_treatments:", past_treatments, "| max_age:", max_age, "| project years:", last_year),
  "", capture.output(print(substratum_names)), "", capture.output(print(class_start_age)), "",
  capture.output(print(harvest_loss)), "",
  capture.output(print(treatments[treatments$stratum == stratum, ], row.names = FALSE))
), log_file)

log_file