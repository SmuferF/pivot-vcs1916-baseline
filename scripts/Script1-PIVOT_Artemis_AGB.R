# =============================================================================
# PIVOT (VCS 1916) - Artemis merchantable volume to above-ground biomass
#
# Biomass (t.d.m/ha) = Volume (m3/ha, Artemis) * Wood density * BEF
#
# Input : PIVOT_Artemis_output_template.xlsx, filled for one instance
# Version: 1.1 (2026-12-02)
#
# Output: <Instance ID>_CR_curves.csv   - initial and adjusted biomass and volume, ages 0 to max_age
#         <Instance ID>_CR_models.csv   - initial and adjusted model values (b0, k, c) and fit statistics
# =============================================================================


# ---- BLOCK 1: PARAMETERS ----------------------------------------------------
# The only block to edit. Set the input file and output folder, and keep the
# factor tables in line with the PDD. Wood density depends on the stratum;
# the BEF depends on the stratum and the substratum (forest population).
# start_age gives the stand age at the first Artemis date for each age class.

script_version <- "1.1"

input_file <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Ex-ante baseline/PIVOT_Artemis_output_template.xlsx"
output_dir <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Ex-ante baseline"

# Wood density (t.d.m/m3) by stratum - PDD Table 56, p. 140 (also PDD Table 48, p. 133; MR1 Table 22, p. 123)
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

# Starting age (years) by age class: code suffix -> age at first Artemis date
# PIVOT assumption (not in PDD/MR1): even-aged codes = code value; JIN = 50, VIN = 80 (to document in SOP)
start_age <- c("30" = 30, "50" = 50, "70" = 70, "90" = 90, "JIN" = 50, "VIN" = 80)

# Initial Chapman-Richards model by stratum - PDD Table 47, p. 132 (MR1 Table 45, p. 144)
# Biomass = B0 * (1 - exp(-k * age))^c
initial_model <- data.frame(
  stratum = c("Boreal",  "Mixed",   "Deciduous"),
  B0      = c(135.653,   144.916,   160.754),
  k       = c(0.061,     0.063,     0.065),
  c       = c(4.291,     4.291,     4.291)
)

max_age <- 200   # last age of the projected curves (same range as the ACA Excel curves, 0-200)

library(readxl)


# ---- BLOCK 2: READ THE TEMPLATE ---------------------------------------------
# Reads the whole sheet as a grid of text, exactly as it appears in Excel, and
# takes the Instance ID and stratum from the cells next to their labels.
# (Close the file in Excel and make sure OneDrive keeps it on this device.)

sheet <- unname(as.matrix(read_excel(input_file, col_names = FALSE, col_types = "text")))

instance_id <- sheet[which(sheet[, 1] == "Instance ID"), 2]
stratum     <- sheet[which(sheet[, 1] == "Strate"), 2]

cat(instance_id, stratum, "\n")

if (!stratum %in% initial_model$stratum) stop("Stratum not in the parameter tables: ", stratum)


# ---- BLOCK 3: ONE TABLE WITH ALL VOLUMES ------------------------------------
# Goes through each substratum block (Broadleaf, Mixed, Conifer) and each code
# in it (F30, F50, ... VIN). Each code uses 3 columns: date, volume, blank.
# Codes without data are skipped. The Artemis date is converted to stand age:
# starting age of the code + years elapsed since its first date.

block_start <- which(sheet[, 1] == "Substrata")       # first row of each block
block_end   <- c(block_start[-1] - 1, nrow(sheet))    # last row of each block

volumes <- NULL
for (b in seq_along(block_start)) {
  if (block_start[b] + 3 > block_end[b]) next         # substratum block without data
  rows <- (block_start[b] + 3):block_end[b]           # rows below 'temps' / 'V (m3) (ha)'
  for (col in seq(1, ncol(sheet), by = 3)) {
    year <- as.numeric(sheet[rows, col])
    keep <- !is.na(year)
    if (!any(keep)) next                              # code without data
    code   <- sheet[block_start[b] + 1, col]
    volume <- as.numeric(sheet[rows, col + 1])[keep]
    if (any(is.na(volume))) stop("Year without volume in code ", code)
    volumes <- rbind(volumes, data.frame(
      substratum   = sheet[block_start[b], 2],
      code         = code,
      age          = start_age[[substring(code, 2)]] + year[keep] - year[keep][1],
      volume_m3_ha = volume))
  }
}

table(volumes$substratum, volumes$code)               # number of ages per code


# ---- BLOCK 4: BIOMASS --------------------------------------------------------
# Adds the instance and stratum, attaches the wood density (by stratum) and the
# BEF (by stratum and substratum) and computes biomass.

biomass <- data.frame(instance_id = instance_id, stratum = stratum, volumes)
biomass <- merge(biomass, wood_density, by = "stratum")               # Table 56
biomass <- merge(biomass, bef, by = c("stratum", "substratum"))       # Table 49

if (nrow(biomass) != nrow(volumes)) stop("Substratum not found in the BEF table")

biomass$agb_tdm_ha <- biomass$volume_m3_ha * biomass$wood_density * biomass$bef

biomass <- biomass[order(biomass$substratum, biomass$code, biomass$age),
                   c("instance_id", "stratum", "substratum", "code", "age",
                     "volume_m3_ha", "wood_density", "bef", "agb_tdm_ha")]

head(biomass)


# ---- BLOCK 5: INITIAL MODEL -------------------------------------------------
# Projects the initial model of the stratum for ages 0 to max_age. Biomass is
# the same for all substrata; volume differs because each substratum has its
# own BEF. Volume = Biomass / Wood density / BEF.

im <- initial_model[initial_model$stratum == stratum, ]     # initial model of this stratum

initial <- expand.grid(age = 0:max_age, substratum = c("Conifer", "Mixed", "Broadleaf"))
initial$stratum <- stratum
initial <- merge(initial, wood_density, by = "stratum")
initial <- merge(initial, bef, by = c("stratum", "substratum"))

initial$biomass_tdm_ha          <- im$B0 * (1 - exp(-im$k * initial$age))^im$c                      # t.d.m/ha
initial$commercial_volume_m3_ha <- initial$biomass_tdm_ha / initial$wood_density / initial$bef       # m3/ha

initial <- initial[order(initial$substratum, initial$age),
                   c("stratum", "substratum", "age", "wood_density", "bef",
                     "biomass_tdm_ha", "commercial_volume_m3_ha")]



# ---- BLOCK 6: FIT THE CHAPMAN-RICHARDS MODEL --------------------------------
# Fits b0 * (1 - exp(-k * age))^b1 to the Artemis points of each substratum.
# k (rate) and the start values of b0 and b1 come from the initial model of
# the stratum (block 1). Only b0 is used afterwards to build the adjusted curve.

k_fix <- im$k
fit_stats <- NULL
for (s in unique(biomass$substratum)) {
  fit <- nls(agb_tdm_ha ~ b0 * (1 - exp(-k_fix * age))^b1,
             data  = biomass[biomass$substratum == s, ],
             start = list(b0 = im$B0, b1 = im$c))
  cf <- summary(fit)$coefficients
  fit_stats <- rbind(fit_stats, data.frame(
    substratum   = s,
    b0           = cf["b0", 1],
    b0_std_error = cf["b0", 2],
    b0_t_value   = cf["b0", 3],
    b0_p_value   = cf["b0", 4],
    b1           = cf["b1", 1],
    b1_p_value   = cf["b1", 4],
    rse          = summary(fit)$sigma,
    df           = summary(fit)$df[2]))
}
fit_stats

# ---- BLOCK 7: ADJUSTED MODEL ------------------------------------------------
# Same table as block 5, plus the adjusted biomass and commercial standing
# volume. The adjusted model uses the fitted b0 of each substratum; k and c
# stay the same as in the initial model.

curves <- merge(initial, fit_stats[, c("substratum", "b0")], by = "substratum", all.x = TRUE)   # NA if no Artemis data

curves$adjusted_biomass_tdm_ha          <- curves$b0 * (1 - exp(-im$k * curves$age))^im$c                         # t.d.m/ha
curves$adjusted_commercial_volume_m3_ha <- curves$adjusted_biomass_tdm_ha / curves$wood_density / curves$bef     # m3/ha

curves <- curves[order(curves$substratum, curves$age),
                 c("stratum", "substratum", "age", "wood_density", "bef",
                   "biomass_tdm_ha", "commercial_volume_m3_ha",
                   "adjusted_biomass_tdm_ha", "adjusted_commercial_volume_m3_ha")]

write.csv(curves, file.path(output_dir, paste0(instance_id, "_CR_curves.csv")), row.names = FALSE)

print(curves[curves$age %in% c(50, 100, 200), ], digits = 5)


# ---- BLOCK 8: MODEL VALUES --------------------------------------------------
# Initial and adjusted model of each substratum (b0, k, c), with the fit
# statistics of block 6. Saved for the audit trail.

models <- data.frame(
  substratum   = fit_stats$substratum,
  b0_initial   = im$B0,
  b0_adjusted  = fit_stats$b0,
  k            = im$k,
  c            = im$c,
  b0_std_error = fit_stats$b0_std_error,
  b0_p_value   = fit_stats$b0_p_value,
  rse          = fit_stats$rse,
  df           = fit_stats$df
)

write.csv(models, file.path(output_dir, paste0(instance_id, "_CR_models.csv")), row.names = FALSE)

models


# ---- BLOCK 9: RUN LOG -------------------------------------------------------
# Saves <Instance ID>_run_log_CR.txt next to the outputs: date, script version,
# input file (name, size, MD5 checksum), R and package versions, and the
# parameter values used, so the VVB can trace and reproduce each output.

log_file <- file.path(output_dir, paste0(instance_id, "_run_log_CR.txt"))
writeLines(c(
  "PIVOT (VCS 1916) - Script 1: Artemis to Chapman-Richards curves",
  paste("Script version:", script_version),
  paste("Run date:      ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Instance:      ", instance_id, "| Stratum:", stratum),
  paste("Input file:    ", input_file),
  paste("  size (bytes):", file.size(input_file), "| MD5:", unname(tools::md5sum(input_file))),
  paste("Outputs:       ", paste0(instance_id, c("_CR_curves.csv", "_CR_models.csv"), collapse = ", ")),
  paste("R version:     ", R.version.string),
  paste("readxl:        ", as.character(packageVersion("readxl"))),
  "", "Parameters:",
  capture.output(print(wood_density)), "", capture.output(print(bef)), "",
  capture.output(print(start_age)), "", capture.output(print(initial_model)), "",
  paste("max_age:", max_age)
), log_file)

log_file
