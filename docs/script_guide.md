# PIVOT baseline scripts – what each script does

This guide explains, block by block and in plain words, what each R script of the PIVOT (VCS 1916) baseline chain does, what it reads, what it produces and where it sits in the PDD and MR1. It covers scripts 1 and 2 so far; scripts 3–6 will be added.

## Script 1 – From Artemis volumes to adjusted growth curves

Script 1 (`Script1-PIVOT_Artemis_AGB.R`, version 1.1) adjusts the generic biomass growth curve of the stratum to the forest actually measured in one instance, giving one curve per substratum (conifer, mixed, broadleaf).

**Goal.** The PDD gives one Chapman-Richards curve per stratum, built from national inventory plots (PDD Table 47). Each instance is different, so its own inventory is projected with Artemis, the projected volumes are turned into biomass, and the curve's maximum (b0) is fitted to them. The adjusted curve then describes how this instance grows.

**Parts of the Monitoring report covered.** MR1 section 5.1.2, "Baseline adjustment" (pp. 147–148); PDD, "Baseline adjustment of PIVOT's instances" (p. 137); VM0034 section 8.1.1.1 (forest carbon pools).

**Outputs.**

| File | What it holds | Used by |
| --- | --- | --- |
| `<Instance ID>_CR_curves.csv` | Initial and adjusted above-ground biomass (t dry matter/ha) and commercial volume (m3/ha) for each substratum, ages 0–200 | Script 2 (baseline silviculture) |
| `<Instance ID>_CR_models.csv` | Initial and adjusted b0, k and c of each substratum, with standard error, p-value, residual standard error and degrees of freedom | Audit trail; model tables of the monitoring report |
| `<Instance ID>_run_log_CR.txt` | Run date, script version, input file name, size and MD5 checksum, R version and every parameter used | VVB, to trace and reproduce the run |

**Equations.** The growth model is written as a formula in PDD Table 47 (MR1 Table 45), and the conversion between volume and biomass is described in the text (PDD p. 137, MR1 p. 147).

Conversion of Artemis volume to above-ground biomass (AGB in t dry matter/ha, V in m3/ha, WD = wood density, BEF = biomass expansion factor):

$$AGB = V \times WD \times BEF$$

Chapman-Richards growth model (biomass B at a given stand age; b0 = maximum biomass, k = growth rate, c = shape):

$$B(age) = b_0 \left(1 - e^{-k \cdot age}\right)^{c}$$

Commercial volume of the curve, used by script 2:

$$V(age) = \frac{B(age)}{WD \times BEF}$$

Only b0 is adjusted to the instance; k and c stay as in PDD Table 47.

### Script 1 – Input data and references

Script 1 reads one file, the Artemis output of the instance, and five parameter tables set at the top of the script; all but the starting ages come from the PDD. There is a template for this.

**Input file.** `PIVOT_Artemis_output_template.xlsx`, filled for one instance. It holds the Instance ID, the stratum, and one block per substratum (Broadleaf, Mixed, Conifer). In each block, every Artemis population code (e.g. F30, F50, FJIN, FVIN) has two columns: the projection year and the commercial volume (m3/ha) that Artemis projects for that year.

| Parameter | Values | Source |
| --- | --- | --- |
| Wood density (t dry matter/m3), by stratum | Boreal 0.43, Mixed 0.45, Deciduous 0.47 | PDD Table 48 (p. 133) and Table 56 (p. 140); MR1 Table 22 (p. 123) |
| Biomass expansion factor (BEF), by stratum and substratum | Deciduous and Mixed: conifer 1.30, mixed 1.35, broadleaf 1.40; Boreal: 1.35, 1.33, 1.30 | PDD Table 49 (p. 134), from IPCC 2006 Table 3A.1.10; MR1 Table 23 (p. 123) |
| Initial Chapman-Richards model, by stratum (b0 / k / c) | Boreal 135.653 / 0.061 / 4.291; Mixed 144.916 / 0.063 / 4.291; Deciduous 160.754 / 0.065 / 4.291 | PDD Table 47 (p. 132); MR1 Table 45 (p. 144) |
| Stand age at the first Artemis year, by age class | 30, 50, 70, 90 for the even-aged codes; JIN 50; VIN 80 | PIVOT assumption, not in the PDD or MR1 (age classes defined in PDD p. 131); to be written in the baseline SOP |
| Last age of the curves | 200 years | Same range as the ACA curves workbook |

### Script 1 – Block by block

The script runs in nine blocks; only block 1 is edited by the user, and blocks 7–9 write the three output files.

| Block | What it does, in plain words | Result |
| --- | --- | --- |
| 1. Parameters | Sets the input file, the output folder and the factor tables listed above. This is the only block the user edits. | Values ready for the next blocks; nothing is calculated yet |
| 2. Read the template | Reads the Artemis sheet exactly as it appears in Excel and takes the Instance ID and the stratum from the cells next to their labels. Stops if the stratum is not Boreal, Mixed or Deciduous. | Instance ID and stratum |
| 3. One table with all volumes | Goes through each substratum block and each population code, skipping codes without data. Turns each Artemis year into a stand age: starting age of the class + years since its first Artemis year. Stops if a year has no volume. | One table: substratum, code, stand age, volume (m3/ha) |
| 4. Biomass | Adds the wood density of the stratum and the BEF of the substratum to each row and computes AGB = V × WD × BEF. Stops if a substratum has no BEF. | Above-ground biomass (t dry matter/ha) of every Artemis point |
| 5. Initial model | Draws the PDD curve of the stratum (Table 47) for ages 0–200. Biomass is the same for all substrata; volume differs because each substratum has its own BEF. | Initial biomass and volume curves |
| 6. Fit the model | For each substratum, fits the Chapman-Richards model to its Artemis biomass points, with the growth rate k fixed at the stratum value. Keeps only the fitted b0 and records the fit statistics. A substratum without Artemis data gets no adjusted curve. | Adjusted b0 of each substratum, with standard error, p-value and residual standard error |
| 7. Adjusted model | Redraws the curve with the adjusted b0 (k and c from PDD Table 47) and converts it to commercial volume with WD and BEF. Prints the values at ages 50, 100 and 200 for a quick check. | `<Instance ID>_CR_curves.csv`, the input of script 2 |
| 8. Model values | Puts the initial and adjusted b0, k and c of each substratum next to the fit statistics. | `<Instance ID>_CR_models.csv`, for the audit trail |
| 9. Run log | Records the run date, script version, input file (name, size, MD5 checksum), R and package versions and every parameter used. | `<Instance ID>_run_log_CR.txt`, for the VVB |

## Script 2 – Baseline silviculture and instance volumes

Script 2 (`Script2-PIVOT_BL_silviculture.R`, version 1.4) applies the business-as-usual harvesting of the PDD to the adjusted curves of script 1 and adds up the result over the real areas of the instance, giving the standing, harvested and extracted wood volume of the baseline, year by year.

**Goal.** The adjusted curves of script 1 say how one hectare grows if nobody touches it. In the baseline the forest is managed as is common practice in Quebec: precommercial thinning, commercial thinning, selection cuts or clear-cuts at fixed ages (PDD Table 51). Script 2 applies these treatments to one hectare of each substratum and age class, then multiplies each hectare by its area in the instance. The result is the baseline volume of the whole instance: what stays standing, what is cut, what leaves the forest as wood and what is left on site.

**Parts of the Monitoring report covered.** MR1 section 5.1.2, "Baseline adjustment", second half (pp. 147–148), with MR1 Table 47 (common practice) and Tables 48–49 (instance composition); PDD Table 51 (p. 136) and "Baseline adjustment of PIVOT's instances" (p. 137); VM0034 section 8.1.1.1 (forest carbon pools) and the harvested volumes used for harvested wood products (section 8.1.1.2).

**Outputs.**

| File | What it holds | Used by |
| --- | --- | --- |
| `<Instance ID>_BL_composition.csv` | Area of the instance and its composition by substratum and by age class, in ha and %, in the format of MR1 Tables 48–49 | Monitoring report tables; check of the area file |
| `<Instance ID>_BL_volumes.csv` | Standing, harvested, extracted and lost volume (m3 and m3/ha) by project year, for each substratum and for the instance total | Script 4 (harvested wood products) |
| `<Instance ID>_BL_populations_yearly.csv` | The same volumes, one row per population (substratum × starting age) and project year, with its area | Script 3 (carbon pools) |
| `<Instance ID>_run_log_BL.txt` | Run date, script version, input files with size and MD5 checksum, R version and every parameter used | VVB, to trace and reproduce the run |

The script also draws one plot per substratum comparing the baseline volume with the adjusted curve without treatments; it is a visual check and is not saved.

**Equations.** The PDD and MR1 describe these steps in the text and in Table 51. For one hectare, followed as patches of forest of different ages (each patch covers a share s of the hectare and has age a):

Standing volume in a year (V(a) = volume of the adjusted curve at age a, from script 1):

$$V_{standing} = \sum_i s_i \times V(a_i)$$

Volume cut by a treatment of intensity p (e.g. 30 %):

$$V_{harvested} = p \times V_{standing}$$

Volume that leaves the forest (L = harvest loss, the share left on site; zero extracted for precommercial thinning):

$$V_{extracted} = V_{harvested} \times (1 - L)$$

$$V_{loss} = V_{harvested} - V_{extracted}$$

Volume of the instance (A = area in ha of each substratum and age class):

$$V_{instance} = \sum_{substratum,\ age\ class} V_{ha} \times A$$

**How the forest regrows after a cut.** Each year, the standing volume of one hectare is the sum of two parts, "Remaining standing volume" and "Regeneration standing volume":

- **Remaining volume**: the trees that were not cut. They keep the age of the stand and follow the adjusted curve.
- **Regeneration volume**: the area that was cut. It starts again from zero and follows the same curve, counting the years since the cut.

Example with the ACA broadleaf curve: one hectare, 50 years old at project start, selection cuts of 30 % at 50 and 65 (volumes in m3/ha).

| Stand age | Remaining (trees not cut) | Regeneration (area cut) | Standing volume |
| --- | --- | --- | --- |
| 50, before the cut | 100 % × curve at 50 = 215.2 | none | 215.2 |
| 50, after the cut (64.6 cut) | 70 % × curve at 50 = 150.7 | 30 % × curve at 0 = 0 | 150.7 |
| 64 | 70 % × curve at 64 = 166.9 | 30 % × curve at 14 = 8.4 | 175.3 |
| 65, before the cut | 70 % × curve at 65 = 167.6 | 30 % × curve at 15 = 10.0 | 177.6 |
| 65, after the cut (53.3 cut) | 49 % × curve at 65 = 117.3 | 21 % × curve at 15 = 7.0, plus a new 30 % × curve at 0 = 0 | 124.3 |

The second cut takes 30 % of both parts. What is left of the first regeneration (21 % of the hectare) keeps growing (age 16, 17 … up to 200); it is not limited to ages 0–15. Every cut opens a new regeneration part.

### Script 2 – Input data and references

Script 2 reads two files, the adjusted curves of script 1 and the area file of the instance, and uses the parameters set at the top of the script.

**Input files.** `<Instance ID>_CR_curves.csv`, the output of script 1; the instance ID and the stratum are taken from it. The instance area file (`.xlsx`), with one line per substratum and age class and its area in ha (for example "Broadleaf_Age 21-40" = 52.9 ha).

| Parameter | Values | Source |
| --- | --- | --- |
| Treatment schedule, by stratum and substratum (treatment, age, intensity) | Boreal: conifer clear-cut at 50 (100 %); broadleaf and mixed commercial thinning at 50 (50 %) and clear-cut at 70 (100 %). Mixed and Deciduous: conifer selection cuts of 35 %; broadleaf and mixed precommercial thinning at 30 (30 %) and selection cuts of 30 %. | PDD Table 51 (p. 136) |
| Ages of the selection cuts | Every 15 years from age 50 (50, 65, 80 … 185) | PDD Table 51 gives 50, 65, 80, 95; the 15-year cycle is in PDD pp. 20 and 85 |
| Treatments of the mixed substratum | Same as broadleaf in every stratum | PDD pp. 20, 81 and 85; for the Boreal stratum, PIVOT decision (PDD Table 51 has no mixed row) |
| Commercial or not | Precommercial thinning extracts nothing: all the volume it removes stays on site | PIVOT reading of PDD Table 51 |
| Harvest loss (share of the cut volume left on site) | Conifer 8 %, broadleaf 10 %, mixed 10 % | IPCC 2006, Vol. 4, Ch. 4, p. 4.14; mixed = broadleaf (PIVOT decision) |
| Stand age at project start, by age class | Middle of the class: 1–20 → 10, 21–40 → 30, 41–60 → 50, 61–80 → 70, 81+ → 90; JIN/JIR 50; VIN/VIR 80 | MR1 (age classes defined in PDD p. 131) |
| Regrowth after a cut | The cut share starts again at age 0 the next year, on the same adjusted curve | PIVOT decision |
| Starting point | The stand starts at the curve value for its age today; past treatments are not replayed (option `past_treatments = FALSE`) | PIVOT decision; `TRUE` reproduces the old Excel approach, for comparison only |
| Last age simulated | 200 years, as in script 1 | Same range as the ACA curves workbook |

### Script 2 – Block by block

The script runs in six blocks; only block 1 is edited by the user, blocks 2 and 4 write the CSV files and block 6 writes the run log.

| Block | What it does, in plain words | Result |
| --- | --- | --- |
| 1. Parameters | Sets everything the script needs. This is the only block the user edits. `curves_file`: `<Instance ID>_CR_curves.csv`, the output of script 1 (`Script1-PIVOT_Artemis_AGB.R`). `composition_file`: the instance area file (`.xlsx`, e.g. `ACA_2021_ERA_002_area_values_winrock.xlsx`), area in ha by substratum and age class; it does not come from a script (data from Winrock). `output_dir`: where the outputs are saved; by default the folder of `curves_file`. `substratum_names`: how the area file names the substrata (Coniferous, Mixedwood, Broadleaf). `class_start_age`, `treatments`, `harvest_loss`, `past_treatments`, `max_age`: the parameters in the table above. | Values ready for the next blocks; nothing is calculated yet |
| 2. Instance composition | Reads the curves of script 1 (stratum and instance ID) and the area file. Splits each line into substratum and age class, translates the names (Coniferous → Conifer, Mixedwood → Mixed) and adds the starting age of the class. Stops if a substratum or an age class is unknown. Saves the composition in the MR1 Tables 48–49 format and drops classes with 0 ha. | `<Instance ID>_BL_composition.csv` and the table of areas by substratum and age class |
| 3. One hectare, year by year | For each substratum and starting age of the instance, follows one hectare from its starting age to age 200. Each year it computes the standing volume; in a treatment year it cuts the scheduled share, splits it into extracted wood and loss, and lets the cut share regrow from age 0. Project year 0 is the stock at project start, before any treatment; project year 1 is the first year, after the treatments due at the starting age. | Standing, harvested, extracted and lost volume per hectare (m3/ha), by project year |
| 4. Instance baseline | Adds up the areas of classes that start at the same age (e.g. Age 41–60 and JIN/JIR, both 50). Multiplies each hectare of block 3 by its area. Keeps only the project years covered by every class (121 years when the oldest class starts at 80). Sums by substratum and for the instance and adds the values per hectare. | `<Instance ID>_BL_volumes.csv` (input of script 4) and `<Instance ID>_BL_populations_yearly.csv` (input of script 3) |
| 5. Plot | Draws, for each substratum and for the instance, the baseline standing volume next to the adjusted curve without treatments, on the same areas and starting ages. | Visual check (not saved) |
| 6. Run log | Records the run date, script version, input files (name, size, MD5 checksum), R and package versions and every parameter used, including the treatment schedule of the stratum. | `<Instance ID>_run_log_BL.txt`, for the VVB |
