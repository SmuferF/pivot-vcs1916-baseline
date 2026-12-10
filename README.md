# PIVOT (VCS 1916) – Baseline calculation scripts

R scripts that rebuild the baseline of the Quebec Forestry Sector Carbon Sequestration Grouped Project (PIVOT, VCS 1916, methodology VM0034 v2.0) for one instance at a time. They replace the PIVOT Excel tools with a reproducible chain whose every step can be traced by the VVB. By default the scripts follow the PDD and the first monitoring report (MR1, VCS v4.2); any departure is marked in the code as a PIVOT decision.

## The chain

Each script reads the output of the one before it. Run them in this order, one instance at a time.

| # | Script | Version | What it does | Main output | MR1 / VM0034 |
| --- | --- | --- | --- | --- | --- |
| 1 | `PIVOT_Artemis_AGB.R` | 1.1 | Converts Artemis volumes to biomass and fits the Chapman-Richards curve (b0) per substratum | `_CR_curves.csv`, `_CR_models.csv` | MR1 5.1.2; PDD Tables 47–49 |
| 2 | `PIVOT_BL_silviculture.R` | 1.4 | Applies the common-practice treatment schedule and weights by the instance composition | `_BL_volumes.csv`, `_BL_populations_yearly.csv`, `_BL_composition.csv` | MR1 5.1.2, Tables 47–49; PDD Table 51 |
| 3 | `PIVOT_BL_carbon.R` | 1.1 | Forest carbon pools: above-ground, below-ground and dead wood | `_BL_carbon.csv` | MR1 Table 50; VM0034 BP1–BP5 |
| 4 | `PIVOT_BL_hwp.R` | 1.0 | Carbon stored in harvested wood products | `_BL_hwp.csv` | VM0034 BP8–BP9, Table 9 |
| 5 | `PIVOT_BL_emissions.R` | 1.0 | Emissions from transport, processing and landfill methane | `_BL_emissions.csv` | VM0034 BE3–BE10, Eq. 30 |
| 6 | `PIVOT_BL_total.R` | 1.0 | Total baseline emissions by project year and by reporting period | `_BL_total.csv`, `_BL_total_periods.csv` | VM0034 Eq. 31–33; MR1 Table 75 |

Every script also writes a `_run_log_*.txt` with the run date, script version, the input files with their MD5 checksums, the R and package versions and every parameter used.

## How to run

1. Install R (4.x) and the `readxl` package (scripts 1–2). The other scripts use base R only.
2. Open a script and edit **block 1 only**: the input file paths, the output folder and, if needed, the instance ID and options. Each parameter cites the PDD or MR1 table it comes from.
3. Run the script block by block (or source it). Each block prints a short check; the last block writes the run log.
4. Use the output of one script as the input of the next.

## Inputs (not in this repository)

- **Script 1:** `PIVOT_Artemis_output_template.xlsx`, filled for the instance with the Artemis projections.
- **Script 2:** the instance area file (`.xlsx`): area in ha by substratum × age class.
- **Script 3 (optional):** `MR1_Table50.csv`, used only to check the script against MR1 Table 50.

Instance data stay outside the repository (see `.gitignore`).

## Documentation

- [`docs/script_guide.md`](docs/script_guide.md): plain-language explanation of each script, block by block, with its inputs, outputs, equations and PDD / MR1 references (script 1 so far).

## References

- VCS Project Description, PIVOT (PDD), final version registered with Verra.
- Monitoring report 1, PIVOT, VCS version 4.2 (MR1).
- VM0034 Canadian Forest Carbon Offset Methodology, v2.0.
