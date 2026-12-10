# PIVOT baseline scripts – what each script does

This guide explains, block by block and in plain words, what each R script of the PIVOT (VCS 1916) baseline chain does, what it reads, what it produces and where it sits in the PDD and MR1. It starts with script 1; scripts 2–6 will be added.

## Script 1 – From Artemis volumes to adjusted growth curves

Script 1 (`PIVOT_Artemis_AGB.R`, version 1.1) adjusts the generic biomass growth curve of the stratum to the forest actually measured in one instance, giving one curve per substratum (conifer, mixed, broadleaf).

**Goal.** The PDD gives one Chapman-Richards curve per stratum, built from national inventory plots (PDD Table 47). Each instance is different, so its own inventory is projected with Artemis, the projected volumes are turned into biomass, and the curve's maximum (b0) is fitted to them. The adjusted curve then describes how this instance grows.

**Parts of the Monitoring report covered.** MR1 section 5.1.2, "Baseline adjustment" (pp. 147–148); PDD, "Baseline adjustment of PIVOT's instances" (p. 137); VM0034 section 8.1.1.1 (forest carbon pools).

**Outputs.**

| File | What it holds | Used by |
| --- | --- | --- |
| `<Instance ID>_CR_curves.csv` | Initial and adjusted above-ground biomass (t dry matter/ha) and commercial volume (m3/ha) for each substratum, ages 0–200 | Script 2 (baseline silviculture) |
| `<Instance ID>_CR_models.csv` | Initial and adjusted b0, k and c of each substratum, with standard error, p-value, residual standard error and degrees of freedom | Audit trail; model tables of the monitoring report |
| `<Instance ID>_run_log_CR.txt` | Run date, script version, input file name, size and MD5 checksum, R version and every parameter used | VVB, to trace and reproduce the run |

**Equations.** Neither the PDD nor MR1 numbers these equations: the growth model is written as a formula in PDD Table 47 (MR1 Table 45), and the conversion between volume and biomass is described in the text (PDD p. 137, MR1 p. 147).

Conversion of Artemis volume to above-ground biomass (AGB in t dry matter/ha, V in m3/ha, WD = wood density, BEF = biomass expansion factor):

$$AGB = V \times WD \times BEF$$

Chapman-Richards growth model (biomass B at a given stand age; b0 = maximum biomass, k = growth rate, c = shape):

$$B(age) = b_0 \left(1 - e^{-k \cdot age}\right)^{c}$$

Commercial volume of the curve, used by script 2:

$$V(age) = \frac{B(age)}{WD \times BEF}$$

Only b0 is adjusted to the instance; k and c stay as in PDD Table 47.

### Script 1 – Input data and references

Script 1 reads one file, the Artemis output of the instance, and five parameter tables set at the top of the script; all but the starting ages come from the PDD.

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
