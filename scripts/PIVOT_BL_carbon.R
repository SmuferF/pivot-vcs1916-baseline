# =============================================================================
# PIVOT (VCS 1916) - Baseline live and dead forest carbon pools (script 3)
#
# MR1 section 5.1.3 (pp. 149-152), pools BP1-BP5: converts the baseline
# volumes of script 2 into above-ground biomass (BP1), below-ground biomass
# (BP3) and dead wood (BP4-BP5), then into tCO2e, by project year.
# BP2 (non-tree biomass) is not quantified: not required for IFM-ERA
# (VM0034 Table 5) and not included in the PDD (Table 46, p. 131).
#
# Input : <Instance ID>_BL_populations_yearly.csv - output of script 2 (v1.4)
#         MR1_Table50.csv (optional)                - MR1 Table 50, for the check of block 8
# Version: 1.1 (2026-12-08) - run log lists the check file only when block 8 runs; sign note on delta_tco2e
#          1.0 (2026-12-08)
#
# Output: <Instance ID>_BL_carbon.csv           - biomass by pool and tCO2e by project year,
#                                                  by substratum and instance total (MR1 Tables 50 and 51)
#         <Instance ID>_check_MR1_Table50.csv    - reproduction of MR1 Table 50 (if the file is given)
#         <Instance ID>_run_log_carbon.txt       - run log
# =============================================================================


# ---- BLOCK 1: PARAMETERS ----------------------------------------------------
# The only block to edit. Input files and conversion factors.
# Sources: PDD section 3.1.1 (pp. 131-140); MR1 sections 4.3.2 (pp. 122-123)
# and 5.1.1 (pp. 143-147). The source of each value is given next to it.

script_version <- "1.1"

populations_file <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/ACA_ERA_002/Inputdata/ACA_2021_ERA_002_BL_populations_yearly.csv"
mr1_table50_file <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/MR1_Table50.csv"   # optional ("" to skip block 8)
output_dir       <- dirname(populations_file)            # outputs saved next to the input

# Wood density (t.d.m/m3) by stratum - PDD Table 56, p. 140 (MR1 Table 22, p. 123)
wood_density <- data.frame(
  stratum      = c("Boreal", "Mixed", "Deciduous"),
  wood_density = c(0.43,     0.45,    0.47)
)

# Biomass expansion factors (dimensionless) by stratum x substratum - PDD Table 49, p. 134 (MR1 Table 23, p. 123)
bef <- data.frame(
  stratum    = rep(c("Boreal", "Mixed", "Deciduous"), each = 3),
  substratum = rep(c("Conifer", "Mixed", "Broadleaf"), times = 3),
  bef        = c(1.35, 1.33, 1.30,    # Boreal
                 1.30, 1.35, 1.40,    # Mixed
                 1.30, 1.35, 1.40)    # Deciduous
)

# Root-to-shoot ratio by IPCC domain and above-ground biomass (AGB, t.d.m/ha)
# PDD Table 50, p. 136 (IPCC 2006, Vol. 4, Table 4.4). MR1 Table 21 (p. 122) shows only the
# temperate values and prints 0.3 for 50-150 t/ha; the verified MR1 Table 50 uses 0.29 (PDD value).
# Class limits: AGB >= agb_min and AGB < agb_max; upper_included = TRUE also takes AGB = agb_max
# (150 t/ha belongs to the 50-150 class, IPCC). The first matching class is used.
# Applied to the instance weighted average AGB per ha of each project year (as in MR1 Table 50).
root_shoot <- data.frame(
  domain         = c("Boreal", "Boreal", "Temperate", "Temperate", "Temperate"),
  agb_min        = c(0,        75,       0,           50,          150),
  agb_max        = c(75,       Inf,      50,          150,         Inf),
  upper_included = c(FALSE,    FALSE,    FALSE,       TRUE,        FALSE),
  ratio          = c(0.39,     0.24,     0.40,        0.29,        0.20)
)
# IPCC domain of each PIVOT stratum - PIVOT decision (confirmed 2026-12-08): reading of PDD Table 50, p. 136
stratum_domain <- c("Boreal" = "Boreal", "Mixed" = "Temperate", "Deciduous" = "Temperate")

# Dead wood model by stratum (t.d.m/ha) - PDD Table 47, p. 132 (MR1 Table 45, p. 144), Barrette et al. (2013)
# Dead wood = exp(-a * AGE) * b + c * AGE
deadwood_model <- data.frame(
  stratum = c("Boreal", "Mixed",  "Deciduous"),
  a       = c(0.040,    0.033,    0.070),
  b       = c(44.902,   35.254,   25.497),
  c       = c(0.288,    0.183,    0.125)
)

# Decrease of harvest residues after a commercial cut (t.d.m/ha per year): slope of the linear
# trendlines of the dead wood curves - PDD Figure 31, p. 135 and text p. 134 (MR1 Figure 11, p. 146)
residue_decay <- data.frame(
  stratum = c("Boreal", "Mixed",  "Deciduous"),
  slope   = c(0.4926,   0.3154,   0.4269)
)

# Dead wood rule - reconstructed from the verified MR1 Table 50 (pp. 149-152), following PDD p. 134:
# - Barrette at stand age x share of the stand not yet cut by commercial cuts
# - plus the harvest-loss biomass of each commercial cut (loss volume x wood density),
#   decreasing linearly at the residue_decay slope until zero
# - the precommercial thinning (non-commercial) does not change dead wood

# Carbon fraction of dry matter - MR1 p. 47 (deviation: CF,wood = 0.5 only) and p. 123
carbon_fraction <- 0.5
co2_per_c       <- 44 / 12        # tCO2 per tC

# Block 8 only: harvest losses used in the MR1 Excel (conifer 10%, mixed 9%, broadleaf 8%:
# IPCC values inverted, see error report). Used only to reproduce MR1 Table 50, not in the baseline.
mr1_harvest_loss <- c(conifer = 0.10, mixed = 0.09, broadleaf = 0.08)


# ---- BLOCK 2: READ AND CHECK THE INPUT ---------------------------------------
# What this block does:
#   1. Reads the population x project year table of script 2 and takes the
#      instance ID and stratum from it.
#   2. Checks that the file is complete: required columns, one instance and
#      one stratum, stratum and substrata present in the factor tables of
#      block 1, no missing values, and project years 0 to the last year for
#      every population.
#   3. Adds to each row the factors of its stratum / substratum (wood density,
#      BEF) and identifies the treatments of each row:
#      - commercial cut: harvested > 0 and extracted > 0
#      - precommercial thinning: harvested > 0 and extracted = 0
#      - cut share = harvested / (standing after the cut + harvested)
# Output: table "pop" (one row per population x project year) and a summary.

pop <- read.csv(populations_file)

needed <- c("instance_id", "stratum", "substratum", "start_age", "age", "project_year", "area_ha",
            "standing_m3_ha", "harvested_m3_ha", "extracted_m3_ha", "loss_m3_ha")
if (!all(needed %in% names(pop))) stop("Missing columns: ", paste(setdiff(needed, names(pop)), collapse = ", "))
if (any(is.na(pop[, needed])))    stop("Missing values in the input file")

instance_id <- unique(pop$instance_id)
stratum     <- unique(pop$stratum)
if (length(instance_id) != 1 || length(stratum) != 1) stop("The file must contain one instance and one stratum")
if (!stratum %in% wood_density$stratum || !stratum %in% deadwood_model$stratum ||
    !stratum %in% residue_decay$stratum || !stratum %in% names(stratum_domain)) stop("Stratum not in block 1 tables: ", stratum)
if (!all(unique(pop$substratum) %in% bef$substratum[bef$stratum == stratum]))
  stop("Substratum not in the BEF table: ", paste(setdiff(unique(pop$substratum), bef$substratum), collapse = ", "))

pop$population <- paste(pop$substratum, pop$start_age, sep = "_")             # e.g. Broadleaf_50
last_year <- max(pop$project_year)
years_ok  <- tapply(pop$project_year, pop$population, function(y) identical(sort(y), 0:last_year))
if (!all(years_ok)) stop("Project years 0 to ", last_year, " not complete for: ", paste(names(years_ok)[!years_ok], collapse = ", "))

# Factors of the stratum / substratum
pop$wood_density <- wood_density$wood_density[wood_density$stratum == stratum]
pop$bef          <- bef$bef[bef$stratum == stratum][match(pop$substratum, bef$substratum[bef$stratum == stratum])]

# Treatments of each row
pop$commercial_cut <- pop$harvested_m3_ha > 0 & pop$extracted_m3_ha > 0
pop$pct            <- pop$harvested_m3_ha > 0 & pop$extracted_m3_ha == 0
pop$cut_share      <- ifelse(pop$harvested_m3_ha > 0, pop$harvested_m3_ha / (pop$standing_m3_ha + pop$harvested_m3_ha), 0)

pop <- pop[order(pop$population, pop$project_year), ]
rownames(pop) <- NULL

instance_area <- sum(pop$area_ha[pop$project_year == 0])
cat(instance_id, stratum, "| populations:", length(unique(pop$population)),
    "| area (ha):", round(instance_area, 2), "| project years: 0 -", last_year, "\n")

summary_pop <- do.call(rbind, lapply(split(pop, pop$population), function(x) data.frame(
  population      = x$population[1],
  area_ha         = round(x$area_ha[1], 2),
  commercial_cuts = sum(x$commercial_cut),
  pct             = sum(x$pct),
  cut_share       = paste(unique(round(x$cut_share[x$commercial_cut], 2)), collapse = "/"))))
rownames(summary_pop) <- NULL
summary_pop


# ---- BLOCK 3: ABOVE-GROUND BIOMASS (BP1) ------------------------------------
# What this block does:
#   For each population and project year:
#   AGB (t.d.m/ha) = standing volume (m3/ha) x wood density x BEF
#   AGB (t.d.m)    = AGB per ha x area of the population
# Output: columns agb_tdm_ha and agb_tdm in table "pop".

pop$agb_tdm_ha <- pop$standing_m3_ha * pop$wood_density * pop$bef
pop$agb_tdm    <- pop$agb_tdm_ha * pop$area_ha


# ---- BLOCK 4: DEAD WOOD (BP4-BP5) -------------------------------------------
# What this block does:
#   For each population, year by year (rule of block 1, as in MR1 Table 50):
#   1. Share not yet cut = product of (1 - cut share) of the commercial cuts
#      up to that year (1 at T0; the precommercial thinning is not counted).
#   2. Barrette part = Barrette model of the stratum at stand age x share not yet cut.
#   3. Residue part = for each commercial cut, harvest-loss biomass
#      (loss volume x wood density, t.d.m/ha) minus slope x years since the
#      cut, not below zero; residues of successive cuts are added.
#   4. Dead wood (t.d.m/ha) = Barrette part + residue part; x area -> t.d.m.
# Output: columns deadwood_barrette_tdm_ha, deadwood_residue_tdm_ha,
#         deadwood_tdm_ha and deadwood_tdm in table "pop".

dm      <- deadwood_model[deadwood_model$stratum == stratum, ]
slope   <- residue_decay$slope[residue_decay$stratum == stratum]
barrette <- function(age) exp(-dm$a * age) * dm$b + dm$c * age

pop <- do.call(rbind, lapply(split(pop, pop$population), function(x) {
  x <- x[order(x$project_year), ]
  uncut_share <- cumprod(1 - ifelse(x$commercial_cut, x$cut_share, 0))
  cut_year    <- x$project_year[x$commercial_cut]
  residue_0   <- x$loss_m3_ha[x$commercial_cut] * x$wood_density[x$commercial_cut]      # t.d.m/ha left at each cut
  x$deadwood_barrette_tdm_ha <- barrette(x$age) * uncut_share
  x$deadwood_residue_tdm_ha  <- sapply(x$project_year, function(t)
    sum(ifelse(t >= cut_year, pmax(0, residue_0 - slope * (t - cut_year)), 0)))
  x
}))
rownames(pop) <- NULL

pop$deadwood_tdm_ha <- pop$deadwood_barrette_tdm_ha + pop$deadwood_residue_tdm_ha
pop$deadwood_tdm    <- pop$deadwood_tdm_ha * pop$area_ha


# ---- BLOCK 5: CONSOLIDATION AND BELOW-GROUND BIOMASS (BP3) ------------------
# What this block does:
#   1. Sums volume, AGB and dead wood by substratum and for the instance
#      total, by project year (t.d.m and m3).
#   2. Root-to-shoot ratio of each year: from the instance weighted average
#      AGB per ha (total AGB / instance area), with the class of block 1 for
#      the domain of the stratum (as in MR1 Table 50).
#   3. BGB (t.d.m) = AGB x ratio of that year, for each substratum and the total.
# Output: table "carbon" (one row per substratum or Total x project year).

pop$standing_m3              <- pop$standing_m3_ha * pop$area_ha
pop$deadwood_barrette_tdm    <- pop$deadwood_barrette_tdm_ha * pop$area_ha
pop$deadwood_residue_tdm     <- pop$deadwood_residue_tdm_ha * pop$area_ha

sum_vars <- c("area_ha", "standing_m3", "agb_tdm", "deadwood_barrette_tdm", "deadwood_residue_tdm", "deadwood_tdm")
by_sub   <- aggregate(pop[, sum_vars], by = list(substratum = pop$substratum, project_year = pop$project_year), FUN = sum)
total    <- aggregate(pop[, sum_vars], by = list(project_year = pop$project_year), FUN = sum)
total$substratum <- "Total"
carbon   <- rbind(by_sub, total[, names(by_sub)])

rs <- root_shoot[root_shoot$domain == stratum_domain[stratum], ]
ratio_of <- function(agb_ha) {
  hit <- which(agb_ha >= rs$agb_min & (agb_ha < rs$agb_max | (rs$upper_included & agb_ha == rs$agb_max)))
  rs$ratio[hit[1]]
}
year_ratio <- sapply(total$agb_tdm / instance_area, ratio_of)                         # one ratio per project year
names(year_ratio) <- total$project_year

carbon$root_shoot_ratio <- year_ratio[as.character(carbon$project_year)]
carbon$bgb_tdm          <- carbon$agb_tdm * carbon$root_shoot_ratio


# ---- BLOCK 6: CARBON STOCK (tCO2e) AND OUTPUT -------------------------------
# What this block does:
#   1. Total biomass (t.d.m) = AGB + BGB + dead wood.
#   2. tCO2e = total biomass x carbon fraction x 44/12.
#   3. Per-hectare values (/ area of the substratum or instance) and the
#      change in tCO2e from the previous project year: delta_tco2e = stock(t) -
#      stock(t-1), so a loss of stock is negative (VM0034 Eq. 33). The sign
#      convention of the net reductions is applied when baseline and project
#      are combined.
#   4. Saves <Instance ID>_BL_carbon.csv (per ha columns = MR1 Table 50;
#      tco2e of the Total rows = MR1 Table 51).
# Output: table "carbon" and the CSV file.

carbon$total_tdm <- carbon$agb_tdm + carbon$bgb_tdm + carbon$deadwood_tdm
carbon$tco2e     <- carbon$total_tdm * carbon_fraction * co2_per_c

for (v in c("standing_m3", "agb_tdm", "bgb_tdm", "deadwood_tdm", "total_tdm", "tco2e"))
  carbon[[paste0(v, "_ha")]] <- carbon[[v]] / carbon$area_ha

carbon <- carbon[order(carbon$substratum, carbon$project_year), ]
carbon$delta_tco2e <- ave(carbon$tco2e, carbon$substratum, FUN = function(x) c(NA, diff(x)))

carbon <- data.frame(instance_id = instance_id, stratum = stratum,
                     carbon[, c("substratum", "project_year", "area_ha", "standing_m3", "standing_m3_ha",
                                "agb_tdm", "root_shoot_ratio", "bgb_tdm", "deadwood_barrette_tdm",
                                "deadwood_residue_tdm", "deadwood_tdm", "total_tdm", "tco2e",
                                "agb_tdm_ha", "bgb_tdm_ha", "deadwood_tdm_ha", "total_tdm_ha", "tco2e_ha", "delta_tco2e")])
rownames(carbon) <- NULL

write.csv(carbon, file.path(output_dir, paste0(instance_id, "_BL_carbon.csv")), row.names = FALSE)

print(carbon[carbon$substratum == "Total" & carbon$project_year %in% c(0, 1, 2, 16, 31, last_year),
             c("project_year", "standing_m3_ha", "agb_tdm_ha", "bgb_tdm_ha", "deadwood_tdm_ha",
               "total_tdm_ha", "tco2e_ha", "tco2e", "delta_tco2e")], digits = 5)


# ---- BLOCK 7: PLOT OF THE POOLS ---------------------------------------------
# What this block does:
#   Instance total per hectare by project year: AGB, BGB, dead wood and total
#   biomass (t.d.m/ha, left) and carbon stock (tCO2e/ha, right).

tt <- carbon[carbon$substratum == "Total", ]
par(mfrow = c(1, 2))
plot(tt$project_year, tt$total_tdm_ha, type = "l", lwd = 2, col = "black", ylim = c(0, max(tt$total_tdm_ha)),
     xlab = "Project year", ylab = "Biomass (t.d.m/ha)", main = paste(instance_id, "- baseline pools"))
lines(tt$project_year, tt$agb_tdm_ha,      lwd = 2, col = "steelblue")
lines(tt$project_year, tt$bgb_tdm_ha,      lwd = 2, col = "darkgreen")
lines(tt$project_year, tt$deadwood_tdm_ha, lwd = 2, col = "darkorange")
legend("topright", c("Total", "Above-ground (BP1)", "Below-ground (BP3)", "Dead wood (BP4-BP5)"),
       col = c("black", "steelblue", "darkgreen", "darkorange"), lwd = 2, bty = "n", cex = 0.8)
plot(tt$project_year, tt$tco2e_ha, type = "l", lwd = 2, col = "black", ylim = c(0, max(tt$tco2e_ha)),
     xlab = "Project year", ylab = "Carbon stock (tCO2e/ha)", main = paste(instance_id, "- baseline carbon stock"))
par(mfrow = c(1, 1))


# ---- BLOCK 8: CHECK AGAINST MR1 TABLE 50 (OPTIONAL) -------------------------
# What this block does:
#   Recalculates the verified MR1 Table 50 (FHI instances, Deciduous stratum,
#   pp. 149-152) from its own volumes with the factors and rules of blocks
#   3-6, and reports the largest difference for each pool. MR1 values are
#   rounded to 0.1, so differences of a few tenths are expected.
#   - Commercial cuts: forest age >= 50 with a drop in total volume
#   - Harvest losses: those of the MR1 Excel (mr1_harvest_loss, block 1)
# Output: <Instance ID>_check_MR1_Table50.csv and a summary (skipped if no file).

check_summary <- "not run"
if (nzchar(mr1_table50_file) && file.exists(mr1_table50_file)) {
  t50  <- read.csv(mr1_table50_file)
  subs <- c(conifer = "Conifer", mixed = "Mixed", broadleaf = "Broadleaf")
  wd_d <- wood_density$wood_density[wood_density$stratum == "Deciduous"]
  bf_d <- setNames(bef$bef[bef$stratum == "Deciduous"], bef$substratum[bef$stratum == "Deciduous"])
  dm_d <- deadwood_model[deadwood_model$stratum == "Deciduous", ]
  sl_d <- residue_decay$slope[residue_decay$stratum == "Deciduous"]
  rs_d <- root_shoot[root_shoot$domain == stratum_domain["Deciduous"], ]
  r_d  <- function(a) rs_d$ratio[which(a >= rs_d$agb_min & (a < rs_d$agb_max | (rs_d$upper_included & a == rs_d$agb_max)))[1]]

  t50$agb_calc <- rowSums(sapply(names(subs), function(k) t50[[paste0(k, "_m3_ha")]] * wd_d * bf_d[subs[k]]))
  t50$bgb_calc <- t50$agb_tdm_ha * sapply(t50$agb_tdm_ha, r_d)

  uncut <- 1; cuts <- NULL; dw <- numeric(nrow(t50))
  for (i in seq_len(nrow(t50))) {
    a <- t50$forest_age[i]
    if (i > 1 && a >= 50 && t50$total_m3_ha[i] < t50$total_m3_ha[i - 1]) {
      uncut <- uncut * t50$total_m3_ha[i] / t50$total_m3_ha[i - 1]
      lost  <- sum(sapply(names(subs), function(k) (t50[[paste0(k, "_m3_ha")]][i - 1] - t50[[paste0(k, "_m3_ha")]][i]) * mr1_harvest_loss[k]))
      cuts  <- rbind(cuts, data.frame(age = a, residue_0 = lost * wd_d))
    }
    res   <- if (is.null(cuts)) 0 else sum(pmax(0, cuts$residue_0 - sl_d * (a - cuts$age)))
    dw[i] <- (exp(-dm_d$a * a) * dm_d$b + dm_d$c * a) * uncut + res
  }
  t50$deadwood_calc <- dw
  t50$tco2e_calc    <- (t50$agb_tdm_ha + t50$bgb_tdm_ha + t50$deadwood_tdm_ha) * carbon_fraction * co2_per_c

  diffs <- c(AGB      = max(abs(t50$agb_calc      - t50$agb_tdm_ha)),
             BGB      = max(abs(t50$bgb_calc      - t50$bgb_tdm_ha)),
             Deadwood = max(abs(t50$deadwood_calc - t50$deadwood_tdm_ha)),
             tCO2e    = max(abs(t50$tco2e_calc    - t50$tco2e_ha)))
  write.csv(t50, file.path(output_dir, paste0(instance_id, "_check_MR1_Table50.csv")), row.names = FALSE)
  check_summary <- paste0(names(diffs), " max abs diff = ", round(diffs, 3), collapse = " | ")
  cat("Check MR1 Table 50 (", nrow(t50), " forest ages): ", check_summary, "\n", sep = "")
}


# ---- BLOCK 9: RUN LOG -------------------------------------------------------
# Saves <Instance ID>_run_log_carbon.txt next to the outputs: date, script
# version, input files (name, size, MD5 checksum), R version, parameters and
# the result of the MR1 check, so the VVB can trace and reproduce the output.

log_file <- file.path(output_dir, paste0(instance_id, "_run_log_carbon.txt"))
in_files <- c(populations_file, if (nzchar(mr1_table50_file) && file.exists(mr1_table50_file)) mr1_table50_file)
writeLines(c(
  "PIVOT (VCS 1916) - Script 3: Baseline live and dead forest carbon pools (BP1-BP5)",
  paste("Script version:", script_version),
  paste("Run date:      ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Instance:      ", instance_id, "| Stratum:", stratum, "| Domain:", stratum_domain[stratum],
        "| Area (ha):", round(instance_area, 2), "| Project years: 0 -", last_year),
  "Input files:",
  paste0("  ", in_files, " | size (bytes): ", file.size(in_files), " | MD5: ", unname(tools::md5sum(in_files))),
  paste("Outputs:       ", paste0(instance_id, c("_BL_carbon.csv", if (check_summary != "not run") "_check_MR1_Table50.csv"), collapse = ", ")),
  paste("R version:     ", R.version.string),
  "", "Parameters:",
  paste("carbon_fraction:", carbon_fraction, "| CO2/C:", round(co2_per_c, 4)),
  "", capture.output(print(wood_density, row.names = FALSE)),
  "", capture.output(print(bef[bef$stratum == stratum, ], row.names = FALSE)),
  "", capture.output(print(rs, row.names = FALSE)),
  "", capture.output(print(dm, row.names = FALSE)),
  paste("Residue decay slope (t.d.m/ha/yr):", slope),
  "", paste("Check MR1 Table 50:", check_summary)
), log_file)

log_file
