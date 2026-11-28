# Data
Raw and processed data are not stored in this repository.
- Raw: run `src/download_merra2.m` (requires a free NASA Earthdata account and token)
  -> downloads 8 daily MERRA-2 M2I3NVASM files (~32 MB) into data/raw/
- Processed: run `src/run_import.m` -> creates data/processed/merra2_SW_2026-07-08_to_14.mat