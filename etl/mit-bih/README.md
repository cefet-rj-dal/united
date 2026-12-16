ETL: Standardized MIT-BIH Motif Benchmarks

Overview
- Origin: MIT‑BIH Arrhythmia Database (downloaded RData bundle).
- Goal: publish the first standardized, motif-labeled real-signal benchmark in three experimental scales while retaining V2 as the original historical example.
- Benchmark schema: `idx`, `value`, `event`, `seq`, `seqlen`, `sample`, `raw_event`, `raw_seq`, `annotation_type`, and `subject`.

Source Data
- Bundle origin (manual download): https://canopus.eic.cefet-rj.br/data/MIT-BIH/MIT-BIH-Dataset.RData
- Split into per-record files stored in `ETL/mit-bih/source/` as `MIT-BIH-<name>.RData`.

Final Data (published in package)
- `harbinger/mit_bih_V2.RData`
- `harbinger/mit_bih_50k.RData`: frozen samples 50,001--100,000 from both
  leads of 39 independent subjects (78 series).
- `harbinger/mit_bih_350k.RData`: samples 1--350,000 from the same cohort.
- `harbinger/mit_bih_650k.RData`: samples 1--650,000 from the same cohort.

ETL Code
- `1-extract-split-bundle.R`: splits the original bundle into per-record RData files.
- `3-load-mit-bih.R`: retains the original V2 example dataset.
- `4-load-mit-bih-benchmarks.R`: builds the standardized 50k, 350k, and 650k
  motif benchmarks, corrects the historical zero-/one-based annotation offset
  before slicing, and preserves raw annotations for auditing.
- `5-validate-mit-bih-50k.R`: validates structure and exact content equality
  between the full R and Python artifacts.

Notes
- Events are set to TRUE where `seq` is non‑NA (i.e., annotated beats); `type` is not used for MIT‑BIH.
- In `mit_bih_50k`, `event` includes corrected beat annotations only;
  `raw_event`, `raw_seq`, and `annotation_type` preserve the source labels.

