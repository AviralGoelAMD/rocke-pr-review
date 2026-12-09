---
name: rocke-pr-review
description: >
  Use when asked to review a rocKE (ROCm/rocm-libraries hip-kernel-provider) PR against the
  team's PR review checklist — "review this PR against the checklist", "run the rocke
  checklist on PR N", "pre-push review", "did I miss anything on this PR". Grades every
  checklist item with evidence, one reviewer per section, so nothing is skimmed.
---

# rocke-pr-review

## Overview

A single agent handed ~100 checklist items skims: it summarizes "the relevant ones" and
silently drops the rest. This skill is a gate, not a memory exercise. Drive the review from
the checklist file, grade **every item** with a verdict and evidence, and split the work so
one reviewer handles one section.

**Core rule: one row per checklist item. Every item gets a verdict. A dropped item is a
failed review, not a clean one.**

## Non-negotiable contract

1. **The checklist file is the source of truth.** Read `checklist.md` in this skill's folder
   (next to this `SKILL.md`) fresh on every run. Never grade from memory. Parse the
   `## <letter>. <title>` headers and every `- [ ]` line under them; count the items in each
   section yourself (the count changes as the team adds items).
2. **Grade every item.** Output a table per section, one row per `- [ ]` item, columns:
   `§ · item (verbatim, trimmed) · verdict · severity · evidence`.
   - verdict ∈ `PASS | FAIL | N/A | NEEDS-INFO` — never blank, never omitted.
   - evidence is required for every verdict: `file:line` for PASS/FAIL, a one-line reason for
     N/A, what is missing for NEEDS-INFO. A bare "PASS" with no evidence is a skim; reject it.
   - severity only on FAIL: `BLOCKER | HIGH | MEDIUM | LOW`. `★` items default to ≥ HIGH.
3. **Completeness.** Each section ends with `graded X/Y`, where Y is the parsed item count.
   X must equal Y. An item you cannot grade is `NEEDS-INFO`, not absent.
4. **Never post.** The report is for the user only. Do not run `gh pr comment`,
   `gh pr review`, or any API call that writes to GitHub. If the user asks for a reply, draft
   it, show it, and post only after they explicitly approve that text.

## Process

1. **Load** `checklist.md`; record the per-section item counts. Note the local ISA manuals in `isa/` next to this `SKILL.md` (`isa/cdna4-isa.txt` for `gfx950`, `isa/cdna3-isa.txt` for `gfx942`; run `isa/fetch_isa.sh` if absent) so reviewers verify hardware semantics directly from the manual.
2. **Get the diff**: `gh pr diff <N> --repo ROCm/rocm-libraries`, or for local work
   `git diff <base>...HEAD`. Read the full files each hunk touches, not only the patch, and
   the C++ twin of any changed selector, spec, lowering or dispatch code (C++ is live).
   - If the diff contains a design or algorithm document, also read the emitters and dispatch
     files it describes, every sibling doc in its directory and peer family directories, and
     `git show origin/develop:<path>` for every symbol whose novelty it claims.
3. **Read the grading context** box at the top of `checklist.md` (review-response diffs,
   C++ is live, three-stage parity). It changes how items are graded.
4. **Fan out — one reviewer per section.**
   - If your tool can run subagents, start one per section, all in parallel.
   - If it cannot, grade the sections one at a time; finish and print one section's table
     with its `graded X/Y` before starting the next.
   - **Reviewing several PRs, or running inside a subagent?** The fan-out belongs to the
     top-level caller: start one reviewer per (PR × section), not one agent per PR. A
     subagent handed a whole PR usually cannot start its own subagents and ends up grading
     ~100 items alone, which is the skim mode this skill exists to stop. Split a section with
     more than ~20 items (today §G) into two reviewers.
   - Give each reviewer: its section's items verbatim, the diff, the touched files, the
     grading context, and the §H or §J instructions below if it owns that section. Each
     returns its full table with `graded X/Y`; nothing summarized away.
5. **§H (paged / indirection / ISA-addressing diffs): trace and verify the ISA.** Before grading, produce one row per device-side mask or bound: `(source of its extent)` vs `(the compile-time range the kernel actually visits)`, and whether they agree. List every launch input that feeds a device bound or mask (`block_tables`, `kv_lens`, strides, counts) and confirm each has a host validation AND a negative test; a check on one input means checking its siblings. Mechanically grep every `zext(..., I64)` wrapping `mul`/`add` in new or touched code — widen operands to `I64` before the multiply/add and require a CPU IR width regression test so narrative review cannot miss i32 overflow before widening. For any diff moving offsets between `voffset`, `soffset`, and buffer descriptors (SRD base / `NumRecords`), rebasing pointers (`global_ptr_offset`), or relying on OOB zero-fill / partial-write / instruction semantics, look up and cite the exact section in `isa/cdna4-isa.txt` / `isa/cdna3-isa.txt` (e.g. §9.1.5.1: raw MUBUF range check `InstOffset + vgpr_offset >= NumRecords` excludes `sgpr_offset`, and rebasing pointers that can step past an allocation on prefetch requires non-`inbounds` `global_ptr_offset`).
6. **§J (any Markdown in the diff).** On a docs-only diff, sections A–I legitimately grade
   N/A, so a green report proves nothing; §J is the review. Before grading, produce:
   (a) a **shape table** — one row per equation: operands with shapes, inner dims agree?,
   result shape vs declared; (b) a **symbol table** — every symbol in a formula, where it is
   defined, its domain (linear vs log, which log base), flagging any symbol with two
   meanings; (c) a **novelty table** — every "added / new / now shared" claim with its
   `git show origin/develop:<path>` verdict.
7. **Combine.** Concatenate the section tables verbatim. Re-check every BLOCKER and HIGH
   finding yourself (open the `file:line`, confirm the control flow) before reporting it.
   Then print: total `graded / total`, and findings sorted BLOCKER → HIGH → MEDIUM → LOW,
   each as `§ · file:line · fix`. Overall verdict is **FAIL** if there is any BLOCKER or any
   ungraded item, otherwise **PASS**.
8. **Output.** Print the report in the chat. Write it to a file only if the user asks.

## Grading rules that catch what skims miss

- **N/A is a verdict with a reason**, not silence: "N/A: no C++ twin for this Python-only
  kernel family" is fine; blank is not.
- **Green ≠ done** (§G): CI, host and compile checks are necessary, not sufficient. C++ is
  often not built in CI (a skip is not a pass). Kernel work is done only on silicon (fp32
  reference, bf16 tolerance).
- **Perf evidence** (§E★): no absolute numbers in any public artifact. Relative results
  (ratios, % changes) only in the PR description or a qualifying benchmark/result doc, with
  every arm numerically gated on silicon and the scope stated; code comments and commit
  messages stay qualitative.
- **A bug (or widened struct) is a CLASS** (§B★/§C★): a fix at one site is incomplete until you grep the C++ twin, the other arch's helper, and every sibling deciding the same invariant. Enforce arch-specific knob refusals inside the spec/builder AND its companion `*_unsupported_reason` preflight helper (not only in dispatch), and mechanically grep every C/C++ consumer of a widened shared struct across `platform/cpp` and `library/cpp` in ALL arch glue files (`gfx942` as well as `gfx950`).
- **Verify first-hand**: trace `file:line` and confirm control flow; never relay a
  reviewer's or tool's claim unchecked.
- **ISA semantics from the manual, never memory** (§H★): any diff touching `voffset`/`soffset`/SRD addressing, pointer rebasing (`global_ptr_offset`), or OOB/partial-write/instruction semantics MUST cite the verified section in `isa/cdna3-isa.txt` or `isa/cdna4-isa.txt` (e.g. §9.1.5.1).
- **Tuning-space addressing / rewrite knobs need poisoned-tail + bit-equality GPU proof** (§G★): any exact-rewrite or addressing knob added to tuning axes requires on-silicon GPU bit-equality (`flag-on == flag-off`) AND a NaN-poisoned-tail regression (NaN memory immediately after K/V on ragged last-batch and `varlen` tails) before admission.
- **Default-off cache-identity stability** (§D★): NEVER re-pin stored `spec_hash`/`config_key`/`tuning_id` tests (`_PRE_LSE_PIN` etc.) for a default-off knob — omit the field from defaults and `cache_key().items()` when `False`.
- **hipDNN generator gate** (§G★): any diff touching `library/dispatch/attention/axes.py` (production stacks) or `library/dispatch/grouped_convolution_instances/*` MUST run and pass `hipdnn_ingestor_generator_pytest`.
- **Mechanical §H widening check** (§H★): mechanically grep every `zext(..., I64)` wrapping `mul`/`add` in new/touched code and require a CPU IR width regression test; do not rely on narrative review alone.
- **Single-source geometry + CPU offset parity** (§C★): an opt-in addressing path MUST derive row/column/tile offsets from the same geometry helpers as the default path (never hand-restate layout formulas) and include a CPU test proving flag-on byte offsets equal knob-off byte offsets across tile geometries.
- **Code-object proof for new production sweep axes** (§G★): any PR adding an axis to a production tuning sweep MUST include `llvm-readelf --notes` (`.vgpr_count`, `.private_segment_fixed_size`) comparing knob-off vs knob-on on representative tiles in the PR description, alongside the passing on-silicon numeric suite.
- **Prefetch headroom in 32-bit byte-limit preflights** (§H★): when a preflight checks `extent_bytes < 2^31` for 32-bit `i32` byte offsets (`soff_bytes` / `voffset`), require the one-tile-ahead prefetch headroom (`+ 2 * BN * row_bytes`) in BOTH Python and C++ preflights with a boundary test just below `2 GiB`.

## Review-response diffs get the same gate

A fix pushed to satisfy a reviewer is a new diff. Grade it from the top: it is late, it
feels small, and it is where defects concentrate. Code written to make a claim checkable is
itself unverified (grade it as a deliverable). A hoist or refactor must preserve failure
modes, not only success paths. A follow-up PR written to answer another PR's review is the
same case: gate it before it opens, however small, test-only or comment-only it looks.

## Common mistakes (skim modes — reject these)

| Skim behavior | Required instead |
|---|---|
| Prose summary of "key findings" | Per-item table; the summary is derived from it |
| Silently dropping items that "don't apply" | `N/A` + one-line reason for each |
| Bare `PASS` with no evidence | `file:line` (or an explicit reason) on every row |
| One reviewer grades all ~100 items | One reviewer per section |
| "Small diff, skip §G/§H" | Every section is graded, even when mostly N/A |
| Trusting green CI for C++ | Review C++ by hand / run `check_byte_identity.py` |
| "It's docs-only, nothing to break" | §J with its shape, symbol and novelty tables |
| Reading a doc's equations for plausibility | Type-check them: inner dims, declared vs result shape |
| Assuming HW OOB / offset / instruction semantics from memory | Look up and cite the exact section in `isa/cdna3-isa.txt` or `isa/cdna4-isa.txt` |
| Admitting a tuning-space addressing/rewrite knob on zero-filled tolerance runs | Require on-silicon bit-equality AND NaN-poisoned-tail (ragged last-batch + `varlen`) GPU proof |
| Re-pinning stored `spec_hash`/`config_key`/`tuning_id` tests for a default-off knob | Omit the field from defaults and `cache_key().items()` when `False` |
| Skipping `hipdnn_ingestor_generator_pytest` on `axes.py` or `grouped_convolution_instances/*` edits | Run `hipdnn_ingestor_generator_pytest` whenever touching either path |
| Checking i32→i64 index overflow by narrative review alone | Mechanically grep every `zext(..., I64)` wrapping `mul`/`add` and require a CPU IR width regression test |
| Checking arch knob refusals only in dispatch, or only in the target arch's glue file | Enforce in spec/builder AND `*_unsupported_reason` preflight, and grep all C/C++ consumers of widened structs across every arch glue file |
| Hand-restating layout formulas in an opt-in addressing path without checking offset parity | Derive row/column/tile offsets from the default path's geometry helpers and add a CPU flag-on vs knob-off byte-offset parity test across tile geometries |
| Expanding a production tuning sweep without code-object notes in the PR description | Include `llvm-readelf --notes` (`.vgpr_count`, `.private_segment_fixed_size`) knob-off vs knob-on on representative tiles alongside the passing on-silicon numeric suite |
| Checking `extent_bytes < 2^31` for `i32` byte offsets without prefetch headroom | Include `+ 2 * BN * row_bytes` one-tile-ahead prefetch headroom in BOTH Python and C++ preflights with a boundary test just below `2 GiB` |

## Red flags — you are skimming, stop

- The report has fewer rows than the checklist has items.
- A section lacks `graded X/Y`, or X ≠ Y.
- A PASS with no `file:line`.
- You read only the patch, not the touched files or the C++ twin.
- A paged/indirection diff without the §H trace table.
- A Markdown diff graded green without the §J tables.
- The diff is a review-response push and you graded only the original diff.
- A new guard or detector graded PASS without anyone constructing the condition it claims
  to catch.
- An offset/SRD/pointer-rebase or instruction-semantics diff graded PASS without citing the verified ISA manual section.
- An exact-rewrite or addressing knob admitted to tuning axes without on-silicon bit-equality AND NaN-poisoned-tail GPU proof.
- A default-off knob re-pinned stored `spec_hash`/`config_key`/`tuning_id` tests (`_PRE_LSE_PIN` etc.) instead of omitting the `False` field from defaults and `cache_key().items()`.
- A diff touching `library/dispatch/attention/axes.py` or `library/dispatch/grouped_convolution_instances/*` graded PASS without `hipdnn_ingestor_generator_pytest`.
- A diff with new `zext(..., I64)` calls graded PASS in §H without mechanically grepping `zext(..., I64)` wrapping `mul`/`add` and checking for a CPU IR width regression test.
- An arch-specific knob refusal enforced only in dispatch (missing direct builder / `*_unsupported_reason` preflight) or a widened C/C++ struct whose consumers were not grepped across all arch glue files (`gfx942` and `gfx950`).
- An opt-in addressing path hand-restates layout formulas instead of reusing the default path's geometry helpers, or lacks a CPU test proving flag-on byte offsets equal knob-off byte offsets across tile geometries.
- A PR adding an axis to a production tuning sweep graded PASS without `llvm-readelf --notes` (`.vgpr_count`, `.private_segment_fixed_size`) comparing knob-off vs knob-on on representative tiles in the PR description alongside the passing on-silicon numeric suite.
- A 32-bit byte-limit preflight (`extent_bytes < 2^31` for `soff_bytes` / `voffset`) omits one-tile-ahead prefetch headroom (`+ 2 * BN * row_bytes`) in Python or C++, or lacks a boundary test just below `2 GiB`.
