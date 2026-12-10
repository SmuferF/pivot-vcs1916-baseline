# =============================================================================
# PIVOT (VCS 1916) - Total baseline (script 6)
#
# MR1 section 5.1.12 (pp. 173-174, Table 75): total baseline emission reductions
# and removals by project year and by reporting period. VM0034 section 8.2,
# Equations 31-33:
#   TBE(t)    = dTR_BP(t) + dTE_BS(t)                                    (Eq. 31)
#   dTR_BP(t) = change in forest pools BP1-BP5 (script 3) + change in HWP
#               stock BP8-BP9 (script 4)                                 (Eq. 32)
#   dTE_BS(t) = - baseline emissions BE1-BE10 (script 5)                 (Eq. 33)
# Removals are positive and emissions negative (VM0034 Eq. 31).
#
# Inputs: <Instance ID>_BL_carbon.csv    - output of script 3 (forest pools stock)
#         <Instance ID>_BL_hwp.csv       - output of script 4 (HWP stock)
#         <Instance ID>_BL_emissions.csv - output of script 5 (BE1-BE10)
# Version: 1.0 (2026-12-09)
#
# Output: <Instance ID>_BL_total.csv         - TBE by project year
#         <Instance ID>_BL_total_periods.csv - TBE by reporting period (if dates are set)
#         <Instance ID>_run_log_total.txt    - run log
# =============================================================================


# ---- BLOCK 1: PARAMETERS ----------------------------------------------------
# The only block to edit. Input files, how baseline emissions enter TBE, and the
# calendar dates of the project years and reporting periods.
# Sources: VM0034 section 8.2 (pp. 98-100); MR1 section 5.1.12 (pp. 173-174).

script_version <- "1.0"

input_dir      <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/ACA_ERA_002/Inputdata"
instance_id    <- "ACA_2021_ERA_002"
carbon_file    <- file.path(input_dir, paste0(instance_id, "_BL_carbon.csv"))      # script 3
hwp_file       <- file.path(input_dir, paste0(instance_id, "_BL_hwp.csv"))         # script 4
emissions_file <- file.path(input_dir, paste0(instance_id, "_BL_emissions.csv"))   # script 5
output_dir     <- input_dir                                                        # outputs saved next to the inputs

# -- 1.1 How baseline emissions enter TBE (VM0034 Eq. 33) ----------------------
# "annual"         : dTE_BS(t) = - emissions of year t. Every tonne emitted is counted once
#                    (TE in Eq. 33 read as emissions to date). Same as sheet "Balance Instance",
#                    column G, of the PIVOT calculation tool (Clean VCU versions).
# "mr1_difference" : dTE_BS(t) = -(emissions of year t - emissions of year t-1), as in MR1
#                    Table 75 and sheet "Balance LtPF" (column I) of the ACA tool version:
#                    the emissions of a year are subtracted and added back the next year,
#                    so only the last year's emissions remain in the total (error report).
# PIVOT default: "annual" (correction to MR1, 2026-12-08). "mr1_difference" kept for comparison.
emission_mode <- "annual"

# -- 1.2 Calendar dates --------------------------------------------------------
# Project year t covers 12 months: from year1_start + (t - 1) years to year1_start + t years.
# Year 0 is the initial inventory (T0). Reporting periods are prorated by days, as MR1
# Table 75 did for 1 January - 18 July 2022 (199/365 of the 2022 change).
# Leave year1_start as NA to report by project year only (block 6 is skipped).
# Instance start date (= first day of project year 1): MR1 section 3.3.1.4 (p. 55) - inclusion
# date of ACA_2021_ERA_002, ACA_2021_LTPF_002 and SMB_2022_LTPF_003 = 19-07-2022 (end of data
# processing and modelling, "Baseline Adjustment" document); FHI instances = 1 January 2018.
year1_start <- as.Date("2022-07-19")
reporting_periods <- data.frame(
  period = c("MR2"),                                  # monitoring period 2 (PIVOT, 2026-12-09)
  start  = as.Date(c("2022-07-19")),
  end    = as.Date(c("2025-11-15"))
)

stopifnot(emission_mode %in% c("annual", "mr1_difference"))
cat("Instance:", instance_id, "| emission mode:", emission_mode,
    "| year 1 starts:", ifelse(is.na(year1_start), "not set (project years only)", format(year1_start)), "\n")


# ---- BLOCK 2: READ AND CHECK THE INPUTS --------------------------------------
# What this block does:
#   1. Reads the outputs of scripts 3, 4 and 5. From script 3 it keeps the
#      instance total (substratum = "Total").
#   2. Checks that the three files belong to the same instance and stratum,
#      have one row per project year from 0 to the same last year, the same
#      instance area, and no missing values.
#   3. Builds table "bl", one row per project year: area, forest pools stock
#      (BP1-BP5, tCO2e), HWP stock (BP8-BP9, tCO2e) and baseline emissions of
#      the year (BE1-BE10, tCO2e, positive = emitted), total and by source.
# Output: table "bl" and a summary.

carbon    <- read.csv(carbon_file)
hwp       <- read.csv(hwp_file)
emissions <- read.csv(emissions_file)

check_cols <- function(df, cols, name) {
  if (!all(cols %in% names(df))) stop(name, ": missing columns: ", paste(setdiff(cols, names(df)), collapse = ", "))
  if (any(is.na(df[, cols])))    stop(name, ": missing values")
}
check_cols(carbon,    c("instance_id", "stratum", "substratum", "project_year", "area_ha", "tco2e"), "script 3 file")
check_cols(hwp,       c("instance_id", "stratum", "project_year", "area_ha", "hwp_stock_tco2e"), "script 4 file")
check_cols(emissions, c("instance_id", "stratum", "project_year", "area_ha", "be3_be8_tco2e", "be4_be9_tco2e",
                        "be10_tco2e", "be_total_tco2e"), "script 5 file")

carbon <- carbon[carbon$substratum == "Total", ]
files  <- list("script 3" = carbon, "script 4" = hwp, "script 5" = emissions)
for (n in names(files)) {
  d <- files[[n]]
  if (!identical(unique(d$instance_id), instance_id)) stop(n, " file is not instance ", instance_id)
  files[[n]] <- d[order(d$project_year), ]
}
carbon <- files[["script 3"]]; hwp <- files[["script 4"]]; emissions <- files[["script 5"]]

stratum <- unique(c(carbon$stratum, hwp$stratum, emissions$stratum))
if (length(stratum) != 1) stop("The three files do not have the same stratum: ", paste(stratum, collapse = ", "))

last_year <- max(carbon$project_year)
for (n in names(files)) {
  y <- files[[n]]$project_year
  if (!identical(as.integer(y), 0:as.integer(last_year))) stop(n, " file: project years must be 0 to ", last_year, ", one row each")
}
if (max(abs(c(hwp$area_ha, emissions$area_ha) - rep(carbon$area_ha, 2))) > 1e-6) stop("Instance area differs between the three files")

bl <- data.frame(project_year   = carbon$project_year,
                 area_ha        = carbon$area_ha,
                 pools_tco2e    = carbon$tco2e,                 # BP1-BP5 stock (script 3)
                 hwp_tco2e      = hwp$hwp_stock_tco2e,          # BP8-BP9 stock (script 4)
                 be3_be8_tco2e  = emissions$be3_be8_tco2e,      # emissions of the year (script 5)
                 be4_be9_tco2e  = emissions$be4_be9_tco2e,
                 be10_tco2e     = emissions$be10_tco2e,
                 emissions_tco2e = emissions$be_total_tco2e)

cat(instance_id, stratum, "| area (ha):", round(bl$area_ha[1], 2), "| project years: 0 -", last_year, "\n")
cat("Forest pools (tCO2e): T0", round(bl$pools_tco2e[1]), "| year 1", round(bl$pools_tco2e[2]), "| year", last_year, round(bl$pools_tco2e[last_year + 1]),
    "\nHWP stock (tCO2e):    T0", round(bl$hwp_tco2e[1]), "| year 1", round(bl$hwp_tco2e[2]), "| year", last_year, round(bl$hwp_tco2e[last_year + 1]),
    "\nEmissions (tCO2e):    total", round(sum(bl$emissions_tco2e)), "| year 1", round(bl$emissions_tco2e[2], 1), "\n")
head(bl, 4)


# ---- BLOCK 3: NET CHANGE IN BASELINE POOLS (dTR_BP, VM0034 Eq. 32) ------------
# What this block does:
#   For each project year t >= 1 (year 0 = T0 is the starting point):
#   - change in forest pools BP1-BP5 = stock(t) - stock(t-1)        (script 3)
#   - change in HWP pools BP8-BP9    = stock(t) - stock(t-1)        (script 4)
#   - dTR_BP(t) = sum of both changes. Positive = net removal, negative = net
#     loss of carbon from the baseline pools.
#   A harvest moves carbon from the forest to the HWP pools: the forest change is
#   negative and the HWP change positive in the harvest year; what is not stored
#   in HWP (in use or landfill) is the net loss.
#   Correction to the PIVOT calculation tool: the HWP change uses the HWP stock of
#   script 4 (sheet "BP HWP" "total" column = stock + change; the latest Clean VCU
#   version leaves HWP out of TBE: "Balance Instance" F = BI instead of BL).
# Output: columns d_pools_tco2e, d_hwp_tco2e and d_tr_bp_tco2e (and per ha) in table "bl".

bl$d_pools_tco2e    <- c(NA, diff(bl$pools_tco2e))
bl$d_hwp_tco2e      <- c(NA, diff(bl$hwp_tco2e))
bl$d_tr_bp_tco2e    <- bl$d_pools_tco2e + bl$d_hwp_tco2e
bl$d_tr_bp_tco2e_ha <- bl$d_tr_bp_tco2e / bl$area_ha

yrs <- c(1, 2, 3, 10, 16, 17, 31, last_year)
print(bl[bl$project_year %in% yrs, c("project_year", "pools_tco2e", "d_pools_tco2e", "hwp_tco2e", "d_hwp_tco2e",
                                     "d_tr_bp_tco2e", "d_tr_bp_tco2e_ha")], digits = 7)
cat("Sum of dTR_BP over years 1 -", last_year, "(tCO2e):", round(sum(bl$d_tr_bp_tco2e, na.rm = TRUE)),
    "= pools", round(bl$pools_tco2e[last_year + 1] - bl$pools_tco2e[1]), "+ HWP", round(bl$hwp_tco2e[last_year + 1] - bl$hwp_tco2e[1]), "\n")


# ---- BLOCK 4: BASELINE EMISSIONS (dTE_BS, VM0034 Eq. 33) ---------------------
# What this block does:
#   For each project year t >= 1, with the rule of block 1.1:
#   - "annual"        : dTE_BS(t) = -(emissions of year t)
#   - "mr1_difference": dTE_BS(t) = -(emissions of year t - emissions of year t-1)
#   Emissions are negative (VM0034 Eq. 31: an increase in emission reductions is
#   positive). The annual emissions by source are kept for the output.
# Output: column d_te_bs_tco2e (and per ha) in table "bl".

if (emission_mode == "annual") {
  bl$d_te_bs_tco2e <- c(NA, -bl$emissions_tco2e[-1])
} else {
  bl$d_te_bs_tco2e <- c(NA, -diff(bl$emissions_tco2e))
}
bl$d_te_bs_tco2e_ha <- bl$d_te_bs_tco2e / bl$area_ha

print(bl[bl$project_year %in% yrs, c("project_year", "emissions_tco2e", "d_te_bs_tco2e", "d_te_bs_tco2e_ha")], digits = 7)
cat("Emission mode:", emission_mode, "| sum of dTE_BS over years 1 -", last_year, "(tCO2e):", round(sum(bl$d_te_bs_tco2e, na.rm = TRUE), 1),
    "| emissions of all years:", round(sum(bl$emissions_tco2e), 1), "\n")


# ---- BLOCK 5: TOTAL BASELINE (TBE, VM0034 Eq. 31) AND OUTPUT -----------------
# What this block does:
#   1. TBE(t) = dTR_BP(t) + dTE_BS(t) for each project year t >= 1 (tCO2e and per ha).
#   2. Cumulative TBE from T0 (sum of TBE over years 1 to t).
#   3. "To-date" value, as the first column of MR1 Table 75:
#      to_date(t) = forest pools + HWP at T0 + cumulative TBE(t)
#      (with "annual": forest pools(t) + HWP(t) - all emissions up to t).
#   4. Saves <Instance ID>_BL_total.csv, one row per project year.
# Output: the CSV file and a summary.

bl$tbe_tco2e     <- bl$d_tr_bp_tco2e + bl$d_te_bs_tco2e
bl$tbe_tco2e_ha  <- bl$tbe_tco2e / bl$area_ha
bl$tbe_cum_tco2e <- c(0, cumsum(bl$tbe_tco2e[-1]))
bl$to_date_tco2e <- bl$pools_tco2e[1] + bl$hwp_tco2e[1] + bl$tbe_cum_tco2e

# Check: sum of the yearly components = change in stocks - counted emissions
stopifnot(abs(bl$tbe_cum_tco2e[last_year + 1] -
              (bl$pools_tco2e[last_year + 1] - bl$pools_tco2e[1] + bl$hwp_tco2e[last_year + 1] - bl$hwp_tco2e[1] +
               sum(bl$d_te_bs_tco2e, na.rm = TRUE))) < 1e-6)

out <- data.frame(instance_id = instance_id, stratum = stratum, emission_mode = emission_mode,
                  bl[, c("project_year", "area_ha",
                         "pools_tco2e", "hwp_tco2e", "be3_be8_tco2e", "be4_be9_tco2e", "be10_tco2e", "emissions_tco2e",
                         "d_pools_tco2e", "d_hwp_tco2e", "d_tr_bp_tco2e", "d_te_bs_tco2e", "tbe_tco2e",
                         "tbe_cum_tco2e", "to_date_tco2e",
                         "d_tr_bp_tco2e_ha", "d_te_bs_tco2e_ha", "tbe_tco2e_ha")])
write.csv(out, file.path(output_dir, paste0(instance_id, "_BL_total.csv")), row.names = FALSE)

print(out[out$project_year %in% c(0, yrs), c("project_year", "d_tr_bp_tco2e", "d_te_bs_tco2e", "tbe_tco2e",
                                             "tbe_cum_tco2e", "to_date_tco2e", "tbe_tco2e_ha")], digits = 7)
cat("TBE years 1 -", last_year, "(tCO2e):", round(bl$tbe_cum_tco2e[last_year + 1]),
    "= pools", round(sum(bl$d_tr_bp_tco2e, na.rm = TRUE)), "+ emissions", round(sum(bl$d_te_bs_tco2e, na.rm = TRUE)),
    "| years 1-5:", round(bl$tbe_cum_tco2e[6]), "| years 1-10:", round(bl$tbe_cum_tco2e[11]), "\n")


# ---- BLOCK 6: REPORTING PERIODS (CALENDAR DATES) ----------------------------
# What this block does (skipped if year1_start or a period date is NA):
#   1. Gives each project year t >= 1 its calendar dates: from year1_start + (t - 1)
#      years to the day before year1_start + t years.
#   2. For each reporting period (block 1.2, start and end dates included), takes
#      the share of each project year inside the period (days in the period / days
#      in that project year) and adds up the yearly values times that share
#      (prorating by days, as MR1 Table 75 did for 1 January - 18 July 2022: 199/365).
#   3. Saves <Instance ID>_BL_total_periods.csv: one row per reporting period with
#      dTR_BP (forest and HWP), dTE_BS and TBE (tCO2e and per ha).
# Output: the CSV file and the table of project years used by each period.

period_dates_set <- !is.na(year1_start) && nrow(reporting_periods) > 0 &&
                    !any(is.na(reporting_periods$start)) && !any(is.na(reporting_periods$end))

if (!period_dates_set) {
  cat("Block 6 skipped: set year1_start and the reporting period dates in block 1.2\n")
} else {
  if (any(reporting_periods$end < reporting_periods$start)) stop("A reporting period ends before it starts")
  yr <- bl[bl$project_year >= 1, ]
  yr$from <- seq(year1_start, by = "year", length.out = last_year + 1)[yr$project_year]       # first day
  yr$to   <- seq(year1_start, by = "year", length.out = last_year + 1)[yr$project_year + 1] - 1 # last day
  yr$days <- as.numeric(yr$to - yr$from) + 1

  vars <- c("d_pools_tco2e", "d_hwp_tco2e", "d_tr_bp_tco2e", "d_te_bs_tco2e", "tbe_tco2e")
  per  <- lapply(seq_len(nrow(reporting_periods)), function(i) {
    p   <- reporting_periods[i, ]
    ov  <- pmax(0, as.numeric(pmin(yr$to, p$end) - pmax(yr$from, p$start)) + 1)               # days of overlap
    sh  <- ov / yr$days
    if (p$start < min(yr$from) || p$end > max(yr$to))
      warning("Period ", p$period, " goes beyond project years 1 - ", last_year, " (", format(min(yr$from)), " to ", format(max(yr$to)), ")")
    used <- yr[sh > 0, c("project_year", "from", "to")]
    used$share <- round(sh[sh > 0], 4)
    cat("\nPeriod", p$period, format(p$start), "-", format(p$end), ": project years used\n"); print(used, row.names = FALSE)
    data.frame(period = p$period, start = p$start, end = p$end, days = as.numeric(p$end - p$start) + 1,
               t(colSums(yr[, vars] * sh)), area_ha = yr$area_ha[1])
  })
  per <- do.call(rbind, per)
  per$tbe_tco2e_ha <- per$tbe_tco2e / per$area_ha
  write.csv(data.frame(instance_id = instance_id, stratum = stratum, emission_mode = emission_mode, per),
            file.path(output_dir, paste0(instance_id, "_BL_total_periods.csv")), row.names = FALSE)
  print(per, digits = 7)
}


# ---- BLOCK 7: PLOT ----------------------------------------------------------
# What this block does:
#   Baseline carbon of the instance by project year (tCO2e):
#   - forest pools BP1-BP5 (script 3)
#   - forest pools + HWP stock BP8-BP9 (script 4)
#   - to-date baseline: forest + HWP minus the emissions counted (script 5), = T0 + cumulative TBE
#   The gap between the last two lines is the cumulative baseline emissions.

plot(bl$project_year, bl$pools_tco2e + bl$hwp_tco2e, type = "l", lwd = 2, col = "steelblue",
     ylim = c(0, max(bl$pools_tco2e + bl$hwp_tco2e)), xlab = "Project year", ylab = "tCO2e",
     main = paste(instance_id, "- total baseline (TBE)"))
lines(bl$project_year, bl$pools_tco2e, lwd = 2, col = "forestgreen")
lines(bl$project_year, bl$to_date_tco2e, lwd = 2, lty = 2, col = "black")
abline(h = bl$to_date_tco2e[1], col = "grey60", lty = 3)
legend("bottomleft", c("Forest pools (BP1-BP5)", "Forest pools + HWP (BP8-BP9)",
                       paste0("To-date baseline (T0 + cumulative TBE, ", emission_mode, ")"), "T0"),
       col = c("forestgreen", "steelblue", "black", "grey60"), lwd = c(2, 2, 2, 1), lty = c(1, 1, 2, 3), bty = "n", cex = 0.85)


# ---- BLOCK 8: CHECK AGAINST MR1 TABLE 75 -------------------------------------
# What this block does:
#   Rebuilds MR1 Table 75 (p. 174) for FHI_2017_ERA_001 (133.6 ha) and
#   FHI_2017_LtPF_001 (664.9 ha) from its own components:
#   - forest pools: MR1 Table 51 (p. 152)
#   - HWP stock: MR1 Table 58 (p. 159); LtPF 2022 = 19.78 tCO2e/ha x 664.9 ha
#     (MR1 Table 57), because Table 58 repeats the 2018 value (15,572) in 2022
#   - emissions of each year implied by MR1: pools + HWP - to-date value
#   Then checks:
#   1. MR1 "emissions or removals" column = change of the to-date value, with the
#      last period (1 January - 18 July 2022) prorated 199/365, and the MR1 total
#   2. the same MR1 period with the "annual" rule (each year's emissions counted
#      once): difference = emissions that cancel out in MR1 Table 75
# Output: printed tables and a summary line for the run log.

mr1 <- data.frame(
  instance = rep(c("FHI_2017_ERA_001", "FHI_2017_LtPF_001"), each = 5),
  year     = rep(2018:2022, 2),
  pools    = c(24931, 23929, 24262, 24592, 24718,       124211, 123022, 123614, 124184, 124369),
  hwp      = c(2478, 2332, 2227, 2157, 2094,            15572, 14652, 13993, 13553, 19.78 * 664.9),
  to_date_mr1 = c(24400, 26260, 26486, 26744, 26805,    119391, 137670, 137588, 137705, 137480),
  change_mr1  = c(24400, 1860, 226, 258, 33,            119391, 18279, -82, 118, -123)
)
mr1_total  <- c(FHI_2017_ERA_001 = 26777, FHI_2017_LtPF_001 = 137583)
share_2022 <- 199 / 365                                            # 1 January - 18 July 2022
mr1$emissions_implied <- mr1$pools + mr1$hwp - mr1$to_date_mr1

chk <- do.call(rbind, lapply(split(mr1, mr1$instance), function(d) {
  stock <- d$pools + d$hwp
  # 1. MR1 rule: change of (stock - emissions of the year), first period = full value
  ch_mr1 <- c(d$to_date_mr1[1], diff(d$to_date_mr1))
  # 2. annual rule: change of stock - emissions of the year (first period as in MR1)
  ch_ann <- c(d$to_date_mr1[1], diff(stock) - d$emissions_implied[-1])
  ch_mr1[5] <- ch_mr1[5] * share_2022; ch_ann[5] <- ch_ann[5] * share_2022
  data.frame(d[, c("instance", "year", "pools", "hwp", "to_date_mr1", "emissions_implied", "change_mr1")],
             change_rebuilt = ch_mr1, change_annual = ch_ann)
}))
print(chk, digits = 6, row.names = FALSE)

tot <- tapply(chk$change_rebuilt, chk$instance, sum)
ann <- tapply(chk$change_annual,  chk$instance, sum)
check_summary <- paste0("MR1 Table 75 rebuilt: max diff change column = ", round(max(abs(chk$change_rebuilt - chk$change_mr1)), 1),
                        " tCO2e | totals ERA ", round(tot[1]), " / LtPF ", round(tot[2]),
                        " (MR1: ", format(mr1_total[1], big.mark = ","), " / ", format(mr1_total[2], big.mark = ","), ")",
                        " | with annual rule: ERA ", round(ann[1]), " / LtPF ", round(ann[2]),
                        " (emissions cancelled in MR1: ", round(tot[1] - ann[1]), " / ", round(tot[2] - ann[2]), ")")
cat("Check MR1:", check_summary, "\n")


# ---- BLOCK 9: RUN LOG -------------------------------------------------------
# Saves <Instance ID>_run_log_total.txt next to the outputs: date, script
# version, input files (name, size, MD5 checksum), R version, parameters,
# totals and the result of the MR1 check, so the VVB can trace and reproduce
# the output.

in_files <- c(carbon_file, hwp_file, emissions_file)
log_file <- file.path(output_dir, paste0(instance_id, "_run_log_total.txt"))
writeLines(c(
  "PIVOT (VCS 1916) - Script 6: Total baseline (TBE)",
  paste("Script version:", script_version),
  paste("Run date:      ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Instance:      ", instance_id, "| Stratum:", stratum, "| Area (ha):", round(bl$area_ha[1], 2),
        "| Project years: 0 -", last_year),
  "Input files:",
  paste0("  ", in_files, " | size (bytes): ", file.size(in_files), " | MD5: ", unname(tools::md5sum(in_files))),
  paste("Outputs:       ", paste0(instance_id, "_BL_total.csv"),
        if (period_dates_set) paste0("| ", instance_id, "_BL_total_periods.csv") else "| periods not calculated (dates not set)"),
  paste("R version:     ", R.version.string),
  "", "Parameters:",
  paste("  emission mode:", emission_mode, "| year 1 starts:", ifelse(is.na(year1_start), "not set", format(year1_start))),
  if (period_dates_set) paste0("  period ", reporting_periods$period, ": ", reporting_periods$start, " to ", reporting_periods$end) else "  reporting periods: not set",
  "", paste("Totals over project years 1 -", last_year),
  paste("  dTR_BP (tCO2e):", round(sum(bl$d_tr_bp_tco2e, na.rm = TRUE), 1),
        "| forest:", round(sum(bl$d_pools_tco2e, na.rm = TRUE), 1), "| HWP:", round(sum(bl$d_hwp_tco2e, na.rm = TRUE), 1)),
  paste("  dTE_BS (tCO2e):", round(sum(bl$d_te_bs_tco2e, na.rm = TRUE), 1), "| TBE (tCO2e):", round(bl$tbe_cum_tco2e[last_year + 1], 1)),
  if (period_dates_set) c("", "Reporting periods:", capture.output(print(per, row.names = FALSE))) else NULL,
  "", paste("Check MR1:", check_summary)
), log_file)

log_file
