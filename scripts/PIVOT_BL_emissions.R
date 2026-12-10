# =============================================================================
# PIVOT (VCS 1916) - Baseline emission sources (script 5)
#
# MR1 sections 5.1.4-5.1.11 (pp. 159-173), sources BE1-BE10: GHG emissions
# caused by the baseline harvests of script 2, by project year.
#   BE1, BE2, BE5, BE6, BE7  = 0 (MR1 5.1.4-5.1.6, 5.1.9-5.1.11)
#   BE3/BE8 harvest and transport of the wood (MR1 5.1.7, pp. 160-166)
#   BE4/BE9 processing of the wood in the mills (MR1 5.1.8 and 5.1.11.2, pp. 166-170)
#   BE10    CH4 from HWP in landfills (MR1 5.1.11.3, pp. 170-173)
# VM0034 sections 8.1.2.4-8.1.2.11 (Eq. 12, 16 and 30).
#
# Input : <Instance ID>_BL_hwp.csv - output of script 4 (extracted volume and
#                                     roundwood biomass by project year)
# Version: 1.0 (2026-12-08)
#
# Output: <Instance ID>_BL_emissions.csv     - BE3-BE10 by project year
#         <Instance ID>_run_log_emissions.txt - run log
# =============================================================================


# ---- BLOCK 1: PARAMETERS ----------------------------------------------------
# The only block to edit. Input file, emission factors, energy use per m3 or
# per tonne, product shares and CH4 factors.
# Sources: VM0034 sections 8.1.2.4-8.1.2.11 (pp. 83-95); PDD section 3.1.3
# (pp. 144-153); MR1 sections 5.1.4-5.1.11 (pp. 159-173). The source of each
# value is given next to it. Corrections to MR1 are marked "CORRECTION".

script_version <- "1.0"

hwp_file   <- "C:/Users/FacundoSmufer/OneDrive - ECOTIERRA Inc/Documents/PIVOT/New Optimization Tool _FS/Adjusted_baseline_tool/ACA_ERA_002/Inputdata/ACA_2021_ERA_002_BL_hwp.csv"
output_dir <- dirname(hwp_file)                    # outputs saved next to the input

# -- 1.1 Emission factors (g CO2e per unit of fuel or energy) -------------------
# Source: Quebec government, "Facteurs d'emission et de conversion", column CO2e (g/unite).
# PDD p. 147 and MR1 Table 59 (p. 162) cite the 2017 edition (Bureau de l'efficacite et de
# l'innovation energetiques); values checked against the Transition energetique Quebec (TEQ)
# version of 16 August 2019, the one available online (2026-12-08).
# TEQ CO2e uses the IPCC SAR GWPs (CH4 = 21, N2O = 310), e.g. diesel 2663 + 0.133 x 21 + 0.400 x 310.
ef <- data.frame(
  fuel = c("diesel", "lpg",      "electricity", "natural_gas", "gasoline", "fuel_oil",    "hog_fuel", "steam_hog_fuel"),
  unit = c("L",      "L",        "kWh",         "m3",          "L",        "L",           "kg",       "MJ"),
  ef_g = c(2789.793, 1543.984,   2.040,         1889.320,      2361.200,   2734.736,      35.966,     35.966 / 19.20)
)
# Rows of the TEQ table used:
# - diesel: "Diesel"; lpg: "Propane"; natural_gas: "Gaz naturel"; gasoline: "Essence (automobile)"
#   (the PIVOT calculation tool has 2362.2, transcription slip of 1 g/L);
#   fuel_oil: "Mazout leger no 2" (as in the PIVOT calculation tool)
# - electricity: CORRECTION. TEQ gives "2,040" g/kWh with a French decimal comma = 2.040 g/kWh
#   (same row: CO2 = 2 g, CH4 = N2O = 0, 0.567 kg CO2e/GJ). MR1 Table 59 and the PIVOT
#   calculation tool used 2,040 g/kWh (1,000 times too high). VM0034 p. 91: factors must reflect
#   the carbon intensity of grid electricity in the province (Quebec: hydroelectricity).
# - hog_fuel: CORRECTION. Wood residues burned in the mills: TEQ row "Dechets ligneux (residus de
#   bois) base seche", column "Neutralite" = CH4 and N2O only (biogenic CO2 excluded, VM0034 p. 84:
#   CO2 from biomass combustion is already counted in the carbon pools and HWP).
#   MR1 and the PIVOT calculation tool used "Sous-produits de la biomasse" (3,000 g/kg), a row
#   that excludes wood residues and counts the CO2. NRCan does not state the moisture basis of
#   the hog fuel (kg); the TEQ dry-basis factor is applied as in the PIVOT calculation tool.
# - steam_hog_fuel: steam produced from hog fuel (lumber mills, MJ): hog fuel factor / 19.20 MJ per
#   kg (TEQ energy content of dry wood residues) = 1.873 g CO2e/MJ. CORRECTION: the PIVOT
#   calculation tool used the energy content and factor of "Sous-produits de la biomasse".

# -- 1.2 Product shares of the harvested volume ---------------------------------
# Share of the extracted volume that goes to each first processing facility.
# Source: VM0034 Table 30 (p. 163, "Net for QC") and Table 31 (p. 164); values of the
# PIVOT calculation tool, sheet "HWP Data Tables" C123-C126.
# paper = chips 53.7% x share of pulpwood that becomes paper (27.8% x 93% + 72.2% x 45%) = 0.313
# The remaining 35% (fuel, landfill, effluent) has no transport or processing emissions in MR1
# (PIVOT decision 2026-12-08: keep the MR1 approach).
product_share <- c(lumber = 0.26003002528445, paper = 0.313, plywood = 0.0023142044428390825,
                   panel  = 0.0740382878815243)

# -- 1.3 Harvest and transport energy per m3 of wood (BE3/BE8) -------------------
# Source: Natural Resources Canada (2010), Status of Energy Use in the Canadian Wood Products
# Sector, tables "Gross cradle-to-gate energy use" (MR1 Tables 61-63, pp. 164-165; PDD
# Tables 59-61). Paper (chip mills) uses the lumber values, as in MR1 Table 61.
# panel = average of OSB, particle board and MDF (MR1 Table 63 prints the rounded values).
transport_energy <- data.frame(
  product = rep(c("lumber", "paper", "plywood", "panel"), each = 4),
  item    = rep(c("diesel (harvesting)", "LPG", "electricity", "diesel (hauling)"), times = 4),
  fuel    = rep(c("diesel", "lpg", "electricity", "diesel"), times = 4),
  amount_per_m3 = c(6.98, 0.001, 0.073, 7.64,                       # lumber - NRCan Table 3-2
                    6.98, 0.001, 0.073, 7.64,                       # paper  - lumber values
                    3.69, 0.002, 0.049, 5.59,                       # plywood - NRCan Table 4-2
                    (3.52 + 0.39 + 0) / 3, (0.001 + 0 + 0) / 3,     # panel - NRCan Tables 5-2, 6-2, 6-6
                    (0.037 + 0.004 + 0) / 3, (4.76 + 7.73 + 16.49) / 3)
)

# -- 1.4 Processing energy per m3 of product (BE4/BE9: lumber, plywood, panels) --
# Source: NRCan (2010), same tables (MR1 Tables 65-67, pp. 167-168; PDD Tables 62-64).
# panel = average of OSB, particle board and MDF (hog fuel internal + purchased); fuel oil is
# the OSB value only (0.1266 L, not averaged, as in MR1 Table 67 and the PIVOT calculation tool).
processing_energy <- data.frame(
  product = c(rep("lumber", 7), rep("plywood", 6), rep("panel", 7)),
  fuel    = c("electricity", "lpg", "diesel", "natural_gas", "gasoline", "hog_fuel", "steam_hog_fuel",
              "electricity", "lpg", "diesel", "natural_gas", "gasoline", "hog_fuel",
              "electricity", "lpg", "diesel", "natural_gas", "gasoline", "hog_fuel", "fuel_oil"),
  amount_per_m3 = c(70.83, 0.19, 2.57, 6.09, 0.06, 40.96, 127.29,           # lumber  - MR1 Table 65
                    103.21, 0.27, 1.23, 15.77, 0.03, 72.42,                 # plywood - MR1 Table 66
                    (104.41 + 149.51 + 432.76) / 3, (0.14 + 0.58 + 0.31) / 3,
                    (1.19 + 4.35 + 1.36) / 3, (2.08 + 1.92 + 42.65) / 3,
                    (0 + 0.0022 + 0.02) / 3,
                    (96.64 + 67.01 + 53.74 + 84.48 + 52.49) / 3, 0.1266)   # panel   - MR1 Table 67
)

# -- 1.5 Paper: electricity per tonne and paper types (BE4/BE9) ------------------
# Electricity (kWh per t) - NRCan (2006), Benchmarking energy use in Canadian pulp and paper
# mills (MR1 Tables 69-72, pp. 168-169; PDD Tables 66-69). Applied to the tonnes of wood
# going to paper (roundwood biomass x paper share), as printed in the PDD and MR1.
# Note: MR1 Tables 71 and 72 have their titles swapped (printing and writing = 3346.3 kWh/t).
paper_kwh_per_t <- c(kraft = 1295.5, newsprint = 619.2, printing_writing = 3346.3, recycled = 1006.5)

# Share of each paper type - Quebec paper and paperboard production (thousand t), MFFP (2016)
# (MR1 Table 68, p. 168; PDD Table 65). Mapping as in the PIVOT calculation tool:
# paperboard -> kraft; printing and writing + sanitary tissue -> printing_writing; other -> recycled.
# CORRECTION: shares computed over the total of the five types (100%). The PIVOT calculation
# tool divides by a total without paperboard (shares add up to 123%).
paper_production <- c(kraft = 1446, newsprint = 3036, printing_writing = 2558 + 334, recycled = 266)
paper_type_share <- paper_production / sum(paper_production)

# -- 1.6 CH4 from HWP in landfills (BE10) ---------------------------------------
# CH4 emitted (as CO2e) in a given year, in % of the roundwood biomass delivered, by years
# since harvest. Source: VM0034 Table 14, columns QC (p. 94) = MR1 Table 73 (pp. 171-172).
ch4_factor <- data.frame(
  years         = c(0:20, seq(25, 100, by = 5)),
  north_america = c(0.001, 0.015, 0.080, 0.136, 0.182, 0.221, 0.254, 0.281, 0.302, 0.320, 0.334,
                    0.345, 0.354, 0.361, 0.364, 0.367, 0.369, 0.369, 0.368, 0.366, 0.364,
                    0.346, 0.321, 0.296, 0.272, 0.250, 0.230, 0.212, 0.197, 0.183, 0.171,
                    0.160, 0.150, 0.141, 0.134, 0.127, 0.121),
  offshore      = c(0.001, 0.000, 0.100, 0.096, 0.092, 0.118, 0.140, 0.159, 0.175, 0.189, 0.200,
                    0.210, 0.218, 0.225, 0.230, 0.234, 0.237, 0.239, 0.240, 0.240, 0.240,
                    0.232, 0.216, 0.198, 0.179, 0.161, 0.145, 0.130, 0.116, 0.105, 0.094,
                    0.085, 0.076, 0.069, 0.062, 0.057, 0.051)
)                                                  # values in %, divided by 100 in block 5
# PIVOT decisions (not covered by Table 14, the PDD or MR1):
# - years between tabulated values: linear interpolation (same as the HWP factors, script 4)
# - more than 100 years after harvest: no CH4 (VM0034 assesses HWP emissions over a 100-year
#   period, p. 52; consistent with script 4, where the HWP stock stops decaying after 100 years)
ch4_after_100_years <- 0


# ---- Quick check of block 1 (prints only) -------------------------------------
stopifnot(abs(sum(paper_type_share) - 1) < 1e-12)
stopifnot(all(c(transport_energy$fuel, processing_energy$fuel) %in% ef$fuel))
stopifnot(nrow(ch4_factor) == 37)
cat("Paper type shares:", paste(names(paper_type_share), round(paper_type_share, 4), collapse = " | "), "\n")
cat("Product shares: total", round(sum(product_share), 4), "of the harvested volume\n")
cat("Weighted paper electricity (kWh per t of wood):", round(sum(paper_type_share * paper_kwh_per_t), 1), "\n")


# ---- BLOCK 2: READ AND CHECK THE INPUT ---------------------------------------
# What this block does:
#   1. Reads the output of script 4 and takes the instance ID and stratum.
#   2. Checks the file: required columns, one instance and one stratum, no
#      missing or negative values, one row per project year from 0 to the
#      last year, and the same wood density (biomass / volume) in every
#      harvest year.
#   3. Splits the roundwood biomass between North America and offshore with
#      the CO2 split of script 4 (98.6% / 1.4%, MR1 Table 54), so the
#      destination shares are defined only once (script 4).
# Output: table "em" (one row per project year): area, extracted volume (m3),
#         roundwood biomass (t.d.m) total, North America and offshore, and a summary.

hwp <- read.csv(hwp_file)

needed <- c("instance_id", "stratum", "project_year", "area_ha", "extracted_m3", "rw_biomass_tdm",
            "co2_delivered_na", "co2_delivered_offshore")
if (!all(needed %in% names(hwp))) stop("Missing columns: ", paste(setdiff(needed, names(hwp)), collapse = ", "))
if (any(is.na(hwp[, needed])))    stop("Missing values in the input file")
num <- setdiff(needed, c("instance_id", "stratum"))
if (any(hwp[, num] < 0))          stop("Negative values in the input file")

instance_id <- unique(hwp$instance_id)
stratum     <- unique(hwp$stratum)
if (length(instance_id) != 1 || length(stratum) != 1) stop("The file must contain one instance and one stratum")

hwp       <- hwp[order(hwp$project_year), ]
last_year <- max(hwp$project_year)
if (!identical(as.integer(hwp$project_year), 0:as.integer(last_year))) stop("Project years must be 0 to ", last_year, ", one row each")

harv <- hwp$extracted_m3 > 0
if (any(hwp$rw_biomass_tdm[!harv] > 0)) stop("Roundwood biomass in a year without extracted volume")
dens <- hwp$rw_biomass_tdm[harv] / hwp$extracted_m3[harv]
if (diff(range(dens)) > 1e-9) stop("Wood density (biomass / volume) is not the same in all harvest years")

co2_total <- hwp$co2_delivered_na + hwp$co2_delivered_offshore
share_na  <- ifelse(co2_total > 0, hwp$co2_delivered_na / co2_total, 0)

em <- data.frame(project_year        = hwp$project_year,
                 area_ha             = hwp$area_ha,
                 extracted_m3        = hwp$extracted_m3,
                 rw_biomass_tdm      = hwp$rw_biomass_tdm,
                 rw_biomass_na       = hwp$rw_biomass_tdm * share_na,
                 rw_biomass_offshore = hwp$rw_biomass_tdm * (1 - share_na) * (co2_total > 0))

cat(instance_id, stratum, "| area (ha):", round(em$area_ha[1], 2), "| project years: 0 -", last_year,
    "| harvest years:", sum(harv), "\n")
cat("Total extracted (m3):", round(sum(em$extracted_m3)), "| roundwood biomass (t.d.m):", round(sum(em$rw_biomass_tdm)),
    "| wood density:", round(dens[1], 4), "| share North America:", round(sum(em$rw_biomass_na) / sum(em$rw_biomass_tdm), 4), "\n")
head(em[harv, ], 6)


# ---- BLOCK 3: HARVEST AND TRANSPORT (BE3/BE8) -------------------------------
# What this block does:
#   1. Emission factor per product (kg CO2e per m3 of wood going to that
#      product) = sum over fuels of energy per m3 (1.3) x emission factor (1.1).
#      Diesel for harvesting and hauling, LPG and electricity, as in MR1 Tables 61-63.
#   2. For each project year and product: wood volume (m3) = extracted volume x
#      product share (1.2); emissions (tCO2e) = volume x factor / 1000
#      (VM0034 Eq. 12 and 16; MR1 Equation 12, pp. 160-161).
#   3. BE3 (vehicles and equipment) and BE8 (harvested wood transport) are
#      calculated together, as in MR1 (5.1.7 and 5.1.11.1): NRCan does not
#      split harvesting and hauling energy by SSR.
# Output: columns be3_be8_<product>_tco2e, be3_be8_tco2e and be3_be8_tco2e_ha
#         in table "em", and the factors per product.

transport_energy$kg_co2e <- transport_energy$amount_per_m3 * ef$ef_g[match(transport_energy$fuel, ef$fuel)] / 1000
transport_factor <- tapply(transport_energy$kg_co2e, transport_energy$product, sum)[names(product_share)]  # kg CO2e per m3 of product

for (p in names(product_share)) {
  em[[paste0("be3_be8_", p, "_tco2e")]] <- em$extracted_m3 * product_share[[p]] * transport_factor[[p]] / 1000
}
em$be3_be8_tco2e    <- rowSums(em[, paste0("be3_be8_", names(product_share), "_tco2e")])
em$be3_be8_tco2e_ha <- em$be3_be8_tco2e / em$area_ha

print(data.frame(product            = names(product_share),
                 share              = round(product_share, 4),
                 kg_co2e_per_m3_product   = round(transport_factor, 3),
                 kg_co2e_per_m3_harvested = round(product_share * transport_factor, 3)), row.names = FALSE)
cat("Harvest and transport (kg CO2e per m3 harvested):", round(sum(product_share * transport_factor), 2),
    "| total BE3/BE8 (tCO2e):", round(sum(em$be3_be8_tco2e), 1), "\n")
head(em[harv, c("project_year", "extracted_m3", paste0("be3_be8_", names(product_share), "_tco2e"),
                "be3_be8_tco2e", "be3_be8_tco2e_ha")], 6)


# ---- BLOCK 4: PROCESSING IN THE MILLS (BE4/BE9) ------------------------------
# What this block does:
#   1. Lumber, plywood and panels: factor per product (kg CO2e per m3 of wood
#      going to that product) = sum over fuels of energy per m3 (1.4) x
#      emission factor (1.1). Emissions = extracted volume x product share x
#      factor (MR1 Equation 13, Tables 65-67, pp. 166-168).
#   2. Paper: tonnes of wood going to paper = roundwood biomass (t.d.m, script 4,
#      stratum wood density) x paper share (1.2); electricity (kWh) = tonnes x
#      weighted kWh per t of the four paper types (1.5); emissions = kWh x
#      electricity factor (MR1 Tables 68-72, pp. 168-169).
#   3. BE4 (fossil fuel combustion) and BE9 (harvested wood processing) are
#      calculated together, as in MR1 (5.1.8 and 5.1.11.2).
# Output: columns be4_be9_<product>_tco2e, be4_be9_tco2e and be4_be9_tco2e_ha
#         in table "em", and the factors per product and per fuel.

processing_energy$kg_co2e <- processing_energy$amount_per_m3 * ef$ef_g[match(processing_energy$fuel, ef$fuel)] / 1000
solid <- c("lumber", "plywood", "panel")
processing_factor <- tapply(processing_energy$kg_co2e, processing_energy$product, sum)[solid]   # kg CO2e per m3 of product

for (p in solid) {
  em[[paste0("be4_be9_", p, "_tco2e")]] <- em$extracted_m3 * product_share[[p]] * processing_factor[[p]] / 1000
}

paper_kwh_per_t_wood  <- sum(paper_type_share * paper_kwh_per_t)                     # kWh per t of wood
paper_kg_co2e_per_t   <- paper_kwh_per_t_wood * ef$ef_g[ef$fuel == "electricity"] / 1000
em$paper_wood_t       <- em$rw_biomass_tdm * product_share[["paper"]]
em$be4_be9_paper_tco2e <- em$paper_wood_t * paper_kg_co2e_per_t / 1000

em$be4_be9_tco2e    <- rowSums(em[, paste0("be4_be9_", c("lumber", "paper", "plywood", "panel"), "_tco2e")])
em$be4_be9_tco2e_ha <- em$be4_be9_tco2e / em$area_ha

# Factors per fuel (kg CO2e per m3 of product), to see which fuel drives the result
print(round(xtabs(kg_co2e ~ fuel + product, data = processing_energy)[, solid], 3))
wd_rw <- sum(em$rw_biomass_tdm) / sum(em$extracted_m3)                                # t.d.m per m3
per_m3_harvested <- c(product_share[solid] * processing_factor,
                      paper = product_share[["paper"]] * wd_rw * paper_kg_co2e_per_t)
cat("Paper: kWh per t of wood:", round(paper_kwh_per_t_wood, 1), "| kg CO2e per t of wood:", round(paper_kg_co2e_per_t, 3), "\n")
cat("Processing (kg CO2e per m3 harvested):", paste(names(per_m3_harvested), round(per_m3_harvested, 3), collapse = " | "),
    "| total:", round(sum(per_m3_harvested), 2), "| total BE4/BE9 (tCO2e):", round(sum(em$be4_be9_tco2e), 1), "\n")
head(em[harv, c("project_year", "extracted_m3", "paper_wood_t", paste0("be4_be9_", c("lumber", "paper", "plywood", "panel"), "_tco2e"),
                "be4_be9_tco2e", "be4_be9_tco2e_ha")], 6)


# ---- BLOCK 5: CH4 FROM HWP IN LANDFILLS (BE10) -------------------------------
# What this block does:
#   For each project year t, the CH4 (as CO2e) emitted in that year by the
#   wood of all harvests up to t (VM0034 Eq. 30; MR1 Equation 14, pp. 170-172):
#   BE10(t) = sum over harvest years y <= t of
#             biomass NA(y) x factor NA(t - y) + biomass offshore(y) x factor offshore(t - y)
#   - factors of block 1.6 in % of the roundwood biomass delivered, divided by 100
#     (= tCO2e per t of biomass); factor(0) applies in the harvest year itself
#   - linear interpolation between tabulated years; no CH4 after 100 years (block 1.6)
#   - the annual values are summed over each reporting period in the monitoring report
# Output: columns be10_na_tco2e, be10_offshore_tco2e, be10_tco2e and be10_tco2e_ha
#         in table "em".

ch4_of <- function(years, column) {
  f <- approx(ch4_factor$years, ch4_factor[[column]], xout = pmin(years, 100), rule = 2)$y / 100
  f[years > 100] <- ch4_after_100_years
  f
}

harvest <- em[em$rw_biomass_tdm > 0, ]                                       # harvest years only
em$be10_na_tco2e <- sapply(em$project_year, function(t) {
  h <- harvest[harvest$project_year <= t, ]
  sum(h$rw_biomass_na * ch4_of(t - h$project_year, "north_america"))
})
em$be10_offshore_tco2e <- sapply(em$project_year, function(t) {
  h <- harvest[harvest$project_year <= t, ]
  sum(h$rw_biomass_offshore * ch4_of(t - h$project_year, "offshore"))
})
em$be10_tco2e    <- em$be10_na_tco2e + em$be10_offshore_tco2e
em$be10_tco2e_ha <- em$be10_tco2e / em$area_ha

cat("CH4 over 100 years per t of biomass delivered (tCO2e/t): North America",
    round(sum(ch4_of(0:100, "north_america")), 4), "| offshore", round(sum(ch4_of(0:100, "offshore")), 4), "\n")
cat("Total BE10 (tCO2e):", round(sum(em$be10_tco2e), 1), "| peak year:", em$project_year[which.max(em$be10_tco2e)],
    "(", round(max(em$be10_tco2e), 1), "tCO2e )\n")
em[em$project_year %in% c(0, 1, 2, 5, 10, 11, 16, 31, 61, 101, last_year),
   c("project_year", "rw_biomass_tdm", "be10_na_tco2e", "be10_offshore_tco2e", "be10_tco2e", "be10_tco2e_ha")]


# ---- BLOCK 6: TOTALS AND OUTPUT ----------------------------------------------
# What this block does:
#   1. Adds the sources set to zero in MR1 (BE1, BE2, BE5, BE6, BE7; MR1 5.1.4-5.1.6,
#      5.1.9-5.1.11) as explicit zero columns, so every source BE1-BE10 is in the file.
#   2. Total baseline emissions by project year = BE3/BE8 + BE4/BE9 + BE10
#      (instance and per ha). Emissions are positive values (tCO2e emitted).
#   3. Saves <Instance ID>_BL_emissions.csv, one row per project year.
# Output: the CSV file and a summary by source.

em$be1_be2_be5_be6_be7_tco2e <- 0
em$be_total_tco2e    <- em$be3_be8_tco2e + em$be4_be9_tco2e + em$be10_tco2e
em$be_total_tco2e_ha <- em$be_total_tco2e / em$area_ha

out <- data.frame(instance_id = instance_id, stratum = stratum,
                  em[, c("project_year", "area_ha", "extracted_m3", "rw_biomass_tdm", "paper_wood_t",
                         "be1_be2_be5_be6_be7_tco2e",
                         paste0("be3_be8_", names(product_share), "_tco2e"), "be3_be8_tco2e",
                         paste0("be4_be9_", c("lumber", "paper", "plywood", "panel"), "_tco2e"), "be4_be9_tco2e",
                         "be10_na_tco2e", "be10_offshore_tco2e", "be10_tco2e",
                         "be_total_tco2e",
                         "be3_be8_tco2e_ha", "be4_be9_tco2e_ha", "be10_tco2e_ha", "be_total_tco2e_ha")])
write.csv(out, file.path(output_dir, paste0(instance_id, "_BL_emissions.csv")), row.names = FALSE)

totals <- c(BE3_BE8 = sum(em$be3_be8_tco2e), BE4_BE9 = sum(em$be4_be9_tco2e), BE10 = sum(em$be10_tco2e))
print(data.frame(source = c(names(totals), "Total"),
                 tco2e  = round(c(totals, sum(totals)), 1),
                 share  = round(c(totals, sum(totals)) / sum(totals), 3),
                 kg_co2e_per_m3_harvested = round(c(totals, sum(totals)) / sum(em$extracted_m3) * 1000, 2)), row.names = FALSE)
out[out$project_year %in% c(0, 1, 2, 10, 11, 16, 31, 61, 101, last_year),
    c("project_year", "extracted_m3", "be3_be8_tco2e", "be4_be9_tco2e", "be10_tco2e", "be_total_tco2e", "be_total_tco2e_ha")]


# ---- BLOCK 7: PLOT ----------------------------------------------------------
# What this block does:
#   Baseline emissions of the instance by project year (tCO2e):
#   - bars: emissions in harvest years, BE3/BE8 harvest and transport (light)
#     plus BE4/BE9 processing (dark)
#   - line: BE10, CH4 from HWP in landfills (every year)

hy <- em[harv, ]                                                              # harvest years only
plot(hy$project_year, hy$be3_be8_tco2e + hy$be4_be9_tco2e, type = "h", lwd = 4, col = "grey70",
     xlim = range(em$project_year), ylim = c(0, max(em$be3_be8_tco2e + em$be4_be9_tco2e, em$be10_tco2e)),
     xlab = "Project year", ylab = "tCO2e", main = paste(instance_id, "- baseline emission sources (BE3-BE10)"))
lines(hy$project_year, hy$be4_be9_tco2e, type = "h", lwd = 4, col = "grey30")
lines(em$project_year, em$be10_tco2e, lwd = 2, col = "darkorange")
legend("topright", c("BE3/BE8 harvest and transport", "BE4/BE9 processing", "BE10 CH4 from landfills"),
       col = c("grey70", "grey30", "darkorange"), lwd = c(4, 4, 2), bty = "n", cex = 0.85)


# ---- BLOCK 8: CHECK AGAINST MR1 TABLE 74 (BE10) ------------------------------
# What this block does:
#   Recalculates MR1 Table 74 (p. 172-173, FHI_2017_ERA_001, Deciduous, one harvest
#   in 2018 of 32.9 m3/ha, MR1 Table 53) with block 5, per ha, for 2018-2022
#   (years 0-4 after harvest), and compares with the published values:
#   - biomass North America = 32.9 x 0.47 (MR1 Table 22) x 0.986 (MR1 Table 54) t/ha
#   - MR1 "total" column is negative (= -(North America + offshore), formula
#     "=SUM(N:O)*-1" in sheet "Sources BE" of the PIVOT calculation tool)
#   - second test: the same factors applied to the CO2 delivered (tCO2/ha) instead of
#     the dry biomass (t/ha), to test whether MR1 used CO2 as activity data
#   BE3/BE8 and BE4/BE9 (MR1 Table 64) are not checked: they cannot be reproduced
#   with the available version of the PIVOT calculation tool (error report).
# Output: printed table and a summary line for the run log.

mr1 <- data.frame(year      = 0:4,
                  period    = 2018:2022,
                  na_mr1    = c(0.0, 0.0, 0.0, 0.0, 0.1),
                  total_mr1 = c(0.00, 0.00, -0.02, -0.04, -0.05))
mr1_biomass_na  <- 32.9 * 0.47 * 0.986                                   # t.d.m/ha
mr1_biomass_off <- 32.9 * 0.47 * 0.014
mr1$na_calc     <- mr1_biomass_na  * ch4_of(mr1$year, "north_america")
mr1$off_calc    <- mr1_biomass_off * ch4_of(mr1$year, "offshore")
mr1$total_calc  <- -(mr1$na_calc + mr1$off_calc)
mr1$total_if_co2 <- mr1$total_calc * 0.5 * 44 / 12                       # activity data = CO2 instead of biomass
print(mr1, digits = 3)

check_summary <- paste0("MR1 Table 74 (FHI_2017_ERA_001, tCO2e/ha, 2018-2022): max diff total column = ",
                        round(max(abs(mr1$total_calc - mr1$total_mr1)), 3),
                        " | with CO2 delivered as activity data = ", round(max(abs(mr1$total_if_co2 - mr1$total_mr1)), 3),
                        " (MR1 rounding 0.005)")
cat("Check MR1:", check_summary, "\n")


# ---- BLOCK 9: RUN LOG -------------------------------------------------------
# Saves <Instance ID>_run_log_emissions.txt next to the outputs: date, script
# version, input file (name, size, MD5 checksum), R version, parameters,
# totals by source and the result of the MR1 check, so the VVB can trace and
# reproduce the output.

log_file <- file.path(output_dir, paste0(instance_id, "_run_log_emissions.txt"))
writeLines(c(
  "PIVOT (VCS 1916) - Script 5: Baseline emission sources (BE1-BE10)",
  paste("Script version:", script_version),
  paste("Run date:      ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Instance:      ", instance_id, "| Stratum:", stratum, "| Area (ha):", round(em$area_ha[1], 2),
        "| Project years: 0 -", last_year),
  "Input file:",
  paste0("  ", hwp_file, " | size (bytes): ", file.size(hwp_file), " | MD5: ", unname(tools::md5sum(hwp_file))),
  paste("Output:        ", paste0(instance_id, "_BL_emissions.csv")),
  paste("R version:     ", R.version.string),
  "", "Emission factors (g CO2e per unit; TEQ 2019; electricity and hog fuel corrected vs MR1 Table 59):",
  capture.output(print(ef, row.names = FALSE)),
  "", "Product shares of the extracted volume:",
  paste(" ", paste(names(product_share), round(product_share, 6), collapse = " | ")),
  "Paper type shares (MR1 Table 68, 100%):",
  paste(" ", paste(names(paper_type_share), round(paper_type_share, 6), collapse = " | ")),
  paste("Paper electricity (kWh per t of wood, MR1 Tables 69-72):", round(paper_kwh_per_t_wood, 2)),
  "Factors (kg CO2e per m3 of product):",
  paste("  harvest and transport:", paste(names(transport_factor), round(transport_factor, 4), collapse = " | ")),
  paste("  processing:           ", paste(names(processing_factor), round(processing_factor, 4), collapse = " | "),
        "| paper (kg CO2e per t of wood):", round(paper_kg_co2e_per_t, 4)),
  "CH4 factors (VM0034 Table 14, QC = MR1 Table 73): linear interpolation between tabulated years; no CH4 after 100 years",
  "", "Totals (tCO2e):",
  paste("  BE1, BE2, BE5, BE6, BE7: 0 | BE3/BE8:", round(sum(em$be3_be8_tco2e), 1), "| BE4/BE9:", round(sum(em$be4_be9_tco2e), 1),
        "| BE10:", round(sum(em$be10_tco2e), 1), "| total:", round(sum(em$be_total_tco2e), 1)),
  paste("  kg CO2e per m3 extracted:", round(sum(em$be_total_tco2e) / sum(em$extracted_m3) * 1000, 2)),
  "", paste("Check MR1:", check_summary)
), log_file)

log_file
