# Official AMD ISA Reference Cache (`gfx942` / `gfx950`)

Review agents use the local plain-text extracts in this folder to verify hardware semantics directly instead of guessing from memory.

## Populate or refresh

```bash
./fetch_isa.sh
```

This downloads the official AMD public Reference Guides and extracts searchable text with `pdftotext`:

- `cdna4-isa.pdf` / `cdna4-isa.txt` — CDNA4 (`gfx950`) ISA Reference Guide
  <https://www.amd.com/content/dam/amd/en/documents/instinct-tech-docs/instruction-set-architectures/amd-instinct-cdna4-instruction-set-architecture.pdf>
- `cdna3-isa.pdf` / `cdna3-isa.txt` — CDNA3 (`gfx942`) ISA Reference Guide
  <https://www.amd.com/content/dam/amd/en/documents/instinct-tech-docs/instruction-set-architectures/amd-instinct-mi300-cdna3-instruction-set-architecture.pdf>

The PDFs and extracted `.txt` files are gitignored so each user fetches directly from `amd.com` under AMD's Specification Agreement rather than redistributing them through git.

## High-value sections for PR reviews

- **§9.1.5 & §9.1.5.1 (Vector Memory Buffer Instructions — Range Checking):**
  - Raw Buffer (`AddTID==0 && SWizzleEn==0 && IdxEn==0`): out of range iff `(InstOffset + (OffEN ? vgpr_offset : 0)) >= NumRecords`.
  - `sgpr_offset` is added to the final address (`const_base + sgpr_offset + buffer_offset`) and is **excluded** from the raw-buffer `NumRecords` range check.
  - Out-of-range reads return `0`; out-of-range writes/atomics are dropped; `Load/store-Dword-x{2,3,4}` range-check per component.
