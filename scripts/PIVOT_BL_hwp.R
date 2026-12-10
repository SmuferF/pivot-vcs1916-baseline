# =============================================================================
# PIVOT (VCS 1916) - Baseline harvested wood products (script 4)
#
# MR1 section 5.1.3.1 (pp. 152-159), pools BP8-BP9 (HWP in use and in
# landfill): converts the volume extracted by the baseline harvests of
# script 2 into CO2 in delivered roundwood and the CO2 still stored in HWP,
# by project year. VM0034 section 8.1.1.2, default approach (Eq. 2, 3 and 4).
#
# Input : <Instance ID>_BL_volumes.csv - output of script 2 (extracted_m3)
# Version: 1.0 (2026-12-08)
#
# Output: <Instance ID>_BL_hwp.csv     - extracted volume, roundwood biomass, CO2
#                                         delivered (North America / offshore) and HWP stock
#                                         by project year (MR1 Tables 52-53, 56-57 and 58)
#         <Instance ID>_run_log_hwp.txt - run log
# =============================================================================


# ---- BLOCK 1: PARAMETERS ----------------------------------------------------
# The only block to edit. Input file and HWP factors.
# Sources: VM0034 section 8.1.1.2 (pp. 49-59); PDD pp. 138-142; MR1 section
# 5.1.3.1 (pp. 152-159). The source of each value is given next to it.

script_version <- "1.0"

volumes_file <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/ACA_ERA_002/Inputdata/ACA_2021_ERA_002_BL_volumes.csv"
# Extracted volumes are merchantable wood without bark, as required by VM0034 step 1 (p. 54)
# (confirmed by PIVOT, 2026-12-08)
output_dir   <- dirname(volumes_file)                   # outputs saved next to the input

# Wood density (t.d.m/m3) by stratum, applied to delivered roundwood (VM0034 Eq. 2)
# PDD Table 56, p. 140 (MR1 Table 22, p. 123; MR1 Eq. 10, p. 155). PIVOT uses the stratum
# average, not the species values of VM0034 Table 8B (same as the PIVOT calculation tool).
wood_density <- data.frame(
  stratum      = c("Boreal", "Mixed", "Deciduous"),
  wood_density = c(0.43,     0.45,    0.47)
)

# Carbon fraction of roundwood dry mass - VM0034 Eq. 3, p. 56 (PDD p. 138; MR1 p. 153)
carbon_fraction_rw <- 0.5
co2_per_c          <- 44 / 12     # tCO2 per tC (molecular mass of CO2 / C)

# Destination of the delivered roundwood - PDD Table 53, pp. 138-139 (MR1 Table 54, p. 155),
# Government of Quebec (2016): North America = Quebec 58.4% + United States 15.8% +
# rest of Canada 24.4%; offshore = other 1.4%
share_north_america <- 0.986
share_offshore      <- 0.014

# Fraction of CO2 still stored in HWP (in use + landfill) y years after harvest
# VM0034 Table 9, pp. 58-59: columns "QC products used in North America" and "Products used
# offshore" (PDD Table 57, pp. 142-143; MR1 Table 55, pp. 157-158)
hwp_factor <- data.frame(
  years         = c(0:20, seq(25, 100, by = 5)),
  north_america = c(0.652, 0.633, 0.609, 0.588, 0.569, 0.552, 0.537, 0.523, 0.510, 0.499, 0.489,
                    0.479, 0.470, 0.462, 0.454, 0.447, 0.441, 0.435, 0.429, 0.423, 0.418,
                    0.395, 0.377, 0.361, 0.347, 0.335, 0.324, 0.314, 0.305, 0.297, 0.289,
                    0.282, 0.276, 0.270, 0.265, 0.260, 0.256),
  offshore      = c(0.760, 0.727, 0.724, 0.721, 0.710, 0.698, 0.686, 0.674, 0.662, 0.651, 0.639,
                    0.628, 0.616, 0.605, 0.594, 0.583, 0.573, 0.562, 0.552, 0.542, 0.532,
                    0.484, 0.440, 0.401, 0.365, 0.332, 0.302, 0.275, 0.251, 0.229, 0.208,
                    0.190, 0.173, 0.158, 0.144, 0.131, 0.120)
)
# PIVOT decisions (not covered by Table 9, the PDD or MR1; MR1 only reported years 0-4):
# - years between tabulated values: linear interpolation (PIVOT decision, confirmed 2026-12-08;
#   traceable to VM0034 Table 9 only; matches the annual factors of the
#   PIVOT calculation tool within 0.0005 for North America; offshore identical except years
#   51-54, where the tool deviates by up to 0.0024)
# - more than 100 years after harvest: 100-year value held (long-term storage; VM0034 assesses
#   HWP storage over a 100-year period, p. 52)


# ---- BLOCK 2: READ AND CHECK THE INPUT ---------------------------------------
# What this block does:
#   1. Reads the volumes of script 2 and takes the instance ID and stratum.
#   2. Checks the file: required columns, one instance and one stratum, the
#      stratum in the wood density table, no missing or negative extracted
#      volume, project years 0 to the last year for every substratum, and
#      the substrata adding up to the instance total.
#   3. Keeps the instance total by project year: extracted volume (m3) and
#      instance area (ha). All substrata of an instance share the same wood
#      density, so the total is enough for the HWP calculation.
# Output: table "hwp" (one row per project year) and a summary.

vol <- read.csv(volumes_file)

needed <- c("instance_id", "stratum", "substratum", "project_year", "extracted_m3", "area_ha")
if (!all(needed %in% names(vol))) stop("Missing columns: ", paste(setdiff(needed, names(vol)), collapse = ", "))
if (any(is.na(vol[, needed])))    stop("Missing values in the input file")
if (any(vol$extracted_m3 < 0))    stop("Negative extracted volume in the input file")

instance_id <- unique(vol$instance_id)
stratum     <- unique(vol$stratum)
if (length(instance_id) != 1 || length(stratum) != 1) stop("The file must contain one instance and one stratum")
if (!stratum %in% wood_density$stratum) stop("Stratum not in the wood density table: ", stratum)
if (!"Total" %in% vol$substratum) stop("No instance total (substratum = Total) in the input file")

last_year <- max(vol$project_year)
years_ok  <- tapply(vol$project_year, vol$substratum, function(y) identical(sort(y), 0:last_year))
if (!all(years_ok)) stop("Project years 0 to ", last_year, " not complete for: ", paste(names(years_ok)[!years_ok], collapse = ", "))

total   <- vol[vol$substratum == "Total", ]
total   <- total[order(total$project_year), ]
sub_sum <- tapply(vol$extracted_m3[vol$substratum != "Total"], vol$project_year[vol$substratum != "Total"], sum)
if (max(abs(sub_sum[as.character(total$project_year)] - total$extracted_m3)) > 1e-6)
  stop("Substrata do not add up to the instance total (extracted_m3)")

hwp <- data.frame(project_year = total$project_year,
                  area_ha      = total$area_ha,
                  extracted_m3 = total$extracted_m3)

harvest_years <- hwp$project_year[hwp$extracted_m3 > 0]
cat(instance_id, stratum, "| area (ha):", round(hwp$area_ha[1], 2), "| project years: 0 -", last_year,
    "| total extracted (m3):", round(sum(hwp$extracted_m3)), "\n")
cat("Harvest years:", paste(head(harvest_years, 12), collapse = ", "), if (length(harvest_years) > 12) "...", "\n")
hwp[hwp$extracted_m3 > 0, ][1:6, ]


# ---- BLOCK 3: CO2 IN DELIVERED ROUNDWOOD (VM0034 Eq. 2 and 3) ---------------
# What this block does:
#   For each project year (harvest year y):
#   1. Roundwood biomass (t.d.m) = extracted volume (m3) x wood density of the
#      stratum (VM0034 Eq. 2; MR1 Eq. 10, p. 155).
#   2. CO2 in delivered roundwood (tCO2) = biomass x carbon fraction x 44/12
#      (VM0034 Eq. 3; MR1 Eq. 9, p. 153).
#   3. Split by destination: North America (98.6%) and offshore (1.4%)
#      (MR1 Table 54, p. 155).
#   4. Per-hectare values (/ instance area), as in MR1 Tables 52-53 (p. 154).
# Output: columns rw_biomass_tdm, co2_delivered_na, co2_delivered_offshore
#         (and per ha) in table "hwp".

wd <- wood_density$wood_density[wood_density$stratum == stratum]

hwp$rw_biomass_tdm         <- hwp$extracted_m3 * wd
hwp$co2_delivered          <- hwp$rw_biomass_tdm * carbon_fraction_rw * co2_per_c
hwp$co2_delivered_na       <- hwp$co2_delivered * share_north_america
hwp$co2_delivered_offshore <- hwp$co2_delivered * share_offshore

hwp$extracted_m3_ha           <- hwp$extracted_m3 / hwp$area_ha
hwp$co2_delivered_na_ha       <- hwp$co2_delivered_na / hwp$area_ha
hwp$co2_delivered_offshore_ha <- hwp$co2_delivered_offshore / hwp$area_ha

cat("Wood density:", wd, "| tCO2 per m3 delivered:", round(wd * carbon_fraction_rw * co2_per_c, 4),
    "| total CO2 delivered (tCO2):", round(sum(hwp$co2_delivered)), "\n")
hwp[hwp$extracted_m3 > 0, c("project_year", "extracted_m3", "rw_biomass_tdm", "co2_delivered_na",
                            "co2_delivered_offshore", "extracted_m3_ha", "co2_delivered_na_ha",
                            "co2_delivered_offshore_ha")][1:6, ]

# ---- BLOCK 4: HWP STOCK BY PROJECT YEAR (VM0034 Eq. 4) ----------------------
# What this block does:
#   For each project year t, the CO2 still stored in HWP (in use + landfill)
#   from all harvests up to t (MR1 Eq. 11, p. 156):
#   stock(t) = sum over harvest years y <= t of
#              CO2 delivered NA(y) x factor NA(t - y) + CO2 delivered offshore(y) x factor offshore(t - y)
#   - factor(0) applies in the harvest year itself (65.2% NA, 76.0% offshore), as in MR1
#   - factors between tabulated years are interpolated linearly; after 100 years
#     the 100-year value is kept (block 1)
#   - change from the previous year = stock(t) - stock(t-1)
# Output: columns hwp_stock_na, hwp_stock_offshore, hwp_stock_tco2e (and per ha)
#         and delta_hwp_tco2e in table "hwp".

factor_of <- function(years, column) approx(hwp_factor$years, hwp_factor[[column]], xout = pmin(years, 100), rule = 2)$y

harvest <- hwp[hwp$co2_delivered > 0, ]                                   # harvest years only
hwp$hwp_stock_na <- sapply(hwp$project_year, function(t) {
  h <- harvest[harvest$project_year <= t, ]
  sum(h$co2_delivered_na * factor_of(t - h$project_year, "north_america"))
})
hwp$hwp_stock_offshore <- sapply(hwp$project_year, function(t) {
  h <- harvest[harvest$project_year <= t, ]
  sum(h$co2_delivered_offshore * factor_of(t - h$project_year, "offshore"))
})
hwp$hwp_stock_tco2e    <- hwp$hwp_stock_na + hwp$hwp_stock_offshore
hwp$hwp_stock_tco2e_ha <- hwp$hwp_stock_tco2e / hwp$area_ha
hwp$delta_hwp_tco2e    <- c(NA, diff(hwp$hwp_stock_tco2e))


# ---- BLOCK 5: OUTPUT --------------------------------------------------------
# What this block does:
#   Saves <Instance ID>_BL_hwp.csv, one row per project year:
#   - extracted volume and roundwood biomass (MR1 Tables 52-53)
#   - CO2 delivered to North America and offshore (MR1 Tables 52-53)
#   - HWP stock per ha (MR1 Tables 56-57) and for the instance (MR1 Table 58)
#   - change in HWP stock from the previous year (stock(t) - stock(t-1))
# Output: the CSV file and a summary of selected years.

out <- data.frame(instance_id = instance_id, stratum = stratum,
                  hwp[, c("project_year", "area_ha", "extracted_m3", "extracted_m3_ha", "rw_biomass_tdm",
                          "co2_delivered_na", "co2_delivered_offshore", "co2_delivered_na_ha", "co2_delivered_offshore_ha",
                          "hwp_stock_na", "hwp_stock_offshore", "hwp_stock_tco2e", "hwp_stock_tco2e_ha", "delta_hwp_tco2e")])
write.csv(out, file.path(output_dir, paste0(instance_id, "_BL_hwp.csv")), row.names = FALSE)

print(out[out$project_year %in% c(0, 1, 2, 10, 11, 16, 31, 61, last_year),
          c("project_year", "extracted_m3", "co2_delivered_na", "co2_delivered_offshore",
            "hwp_stock_tco2e", "hwp_stock_tco2e_ha", "delta_hwp_tco2e")], digits = 6)


# ---- BLOCK 6: PLOT ----------------------------------------------------------
# What this block does:
#   CO2 delivered in each harvest year (bars) and HWP stock remaining
#   (line), instance total in tCO2e by project year.

hy <- hwp[hwp$co2_delivered > 0, ]
plot(hy$project_year, hy$co2_delivered, type = "h", lwd = 3, col = "grey60", xlim = range(hwp$project_year),
     ylim = c(0, max(hwp$co2_delivered, hwp$hwp_stock_tco2e)),
     xlab = "Project year", ylab = "tCO2e", main = paste(instance_id, "- baseline HWP (BP8-BP9)"))
lines(hwp$project_year, hwp$hwp_stock_tco2e, lwd = 2, col = "steelblue")
legend("topleft", c("CO2 delivered in the harvest year", "HWP stock (in use + landfill)"),
       col = c("grey60", "steelblue"), lwd = c(3, 2), bty = "n", cex = 0.85)


# ---- BLOCK 7: CHECK AGAINST MR1 TABLES 52-53 AND 56-57 ----------------------
# What this block does:
#   Recalculates MR1 Tables 53/56 (FHI_2017_ERA_001) and 52/57 (FHI_2017_LtPF_001),
#   Deciduous stratum, from their own input (one harvest in 2018 of 32.9 and 41.6
#   m3/ha) with blocks 3-4, and compares with the published values (pp. 154-159).
#   - CO2 delivered and the North America / offshore columns: should match
#     within MR1 rounding (0.1)
#   - MR1 "total" column: from 2019 it equals stock + change from the previous
#     year (formula "=SUM(C:D)+C-C(-1)+D-D(-1)" in sheet "BP HWP" of the PIVOT
#     calculation tool), so it is expected to differ (error report)
# Output: printed table and a summary line for the run log.

mr1 <- data.frame(
  instance  = rep(c("FHI_2017_ERA_001", "FHI_2017_LtPF_001"), each = 5),
  year      = rep(0:4, 2),                                   # years after the 2018 harvest (2018-2022)
  input_m3  = rep(c(32.9, 41.6), each = 5),
  na_mr1    = c(18.3, 17.7, 17.1, 16.5, 15.9,   23.0, 22.4, 21.5, 20.8, 20.1),
  off_mr1   = c(0.3, 0.3, 0.3, 0.3, 0.3,        0.4, 0.4, 0.4, 0.4, 0.4),
  total_mr1 = c(18.55, 17.46, 16.67, 16.15, 15.67, 23.42, 22.03, 21.04, 20.38, 19.78)
)
wd_dec   <- wood_density$wood_density[wood_density$stratum == "Deciduous"]
co2_in   <- mr1$input_m3 * wd_dec * carbon_fraction_rw * co2_per_c
mr1$na_calc    <- co2_in * share_north_america * factor_of(mr1$year, "north_america")
mr1$off_calc   <- co2_in * share_offshore      * factor_of(mr1$year, "offshore")
mr1$total_calc <- mr1$na_calc + mr1$off_calc
print(mr1[, c("instance", "year", "na_mr1", "na_calc", "off_mr1", "off_calc", "total_mr1", "total_calc")], digits = 4)

co2_na_2018 <- round(c(32.9, 41.6) * wd_dec * carbon_fraction_rw * co2_per_c * share_north_america, 1)
check_summary <- paste0("CO2 delivered to North America in 2018 (tCO2/ha): FHI_ERA ", co2_na_2018[1],
                        " / FHI_LtPF ", co2_na_2018[2], " (MR1 Tables 53/52: 28.0 / 35.3)",
                        " | ",
                        "max diff NA column = ", round(max(abs(mr1$na_calc - mr1$na_mr1)), 3),
                        " | max diff offshore column = ", round(max(abs(mr1$off_calc - mr1$off_mr1)), 3),
                        " | max diff MR1 total column = ", round(max(abs(mr1$total_calc - mr1$total_mr1)), 3), " (MR1 formula error)")
cat("Check MR1:", check_summary, "\n")


# ---- BLOCK 8: RUN LOG -------------------------------------------------------
# Saves <Instance ID>_run_log_hwp.txt next to the outputs: date, script
# version, input file (name, size, MD5 checksum), R version, parameters and
# the result of the MR1 check, so the VVB can trace and reproduce the output.

log_file <- file.path(output_dir, paste0(instance_id, "_run_log_hwp.txt"))
writeLines(c(
  "PIVOT (VCS 1916) - Script 4: Baseline harvested wood products (BP8-BP9)",
  paste("Script version:", script_version),
  paste("Run date:      ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Instance:      ", instance_id, "| Stratum:", stratum, "| Area (ha):", round(hwp$area_ha[1], 2),
        "| Project years: 0 -", last_year),
  "Input file:",
  paste0("  ", volumes_file, " | size (bytes): ", file.size(volumes_file), " | MD5: ", unname(tools::md5sum(volumes_file))),
  paste("Output:        ", paste0(instance_id, "_BL_hwp.csv")),
  paste("R version:     ", R.version.string),
  "", "Parameters:",
  paste("wood density:", wd, "| carbon fraction:", carbon_fraction_rw, "| CO2/C:", round(co2_per_c, 4),
        "| share North America:", share_north_america, "| share offshore:", share_offshore),
  "HWP factors (VM0034 Table 9): linear interpolation between tabulated years; 100-year value kept after 100 years",
  "", capture.output(print(hwp_factor, row.names = FALSE)),
  "", paste("Totals: extracted (m3):", round(sum(hwp$extracted_m3)), "| CO2 delivered (tCO2):", round(sum(hwp$co2_delivered)),
            "| HWP stock in last year (tCO2e):", round(tail(hwp$hwp_stock_tco2e, 1))),
  "", paste("Check MR1:", check_summary)
), log_file)

log_file
