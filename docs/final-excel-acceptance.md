# Final Excel acceptance hardening

Baseline: cedd94d5047ecbf6a74d03a8eed1cd8e7ce1a578, already green at 97 passing tests, 1 optional external pack skipped. No server migration. New branch only.

- XLSX: domain limits (5 MB packed, 32 MiB unpacked metadata, 100 sheets, 10000 rows/sheet, 256 columns, 250000 populated cells); reject formulas (even cached), Excel error cells, invalid shared string indexes, duplicate coordinates, impossible date serials; support 1904 workbook epoch and out-of-order column references. These are domain limits, not a complete hostile-archive sandbox.
- Explicit invalid fields remain blocked until the operator corrects the exact field. Stale editing dialogs cannot modify a different import. Invalid nonempty field is never silently replaced by a roster value. Conservative exact camp aliases; extend only after operator verifies new names.
- Already housed employee with conflicting HR sex/camp/shift retains existing bed and dates; mark review, forbid manual override and confirmation until clarified. No accidental access issuance. Unknown departure releases no bed; departure KPI counts actual releases. Separate missing-data count from capacity shortage.
- External file never reuses demo forecast by matching date. Demo mode retains explicit simulation behavior.
- Tests include independently constructed OOXML and real store/widget regressions. Original 17-file archive is optional local input, not embedded in repository. Run flutter test test/admin/jury_excel_acceptance_test.dart --dart-define="QA_XLSX_DIR=W:\\excel-tests" --reporter expanded to verify exact pack locally.
- No claim of support for arbitrary formulas or arbitrary infrastructure data. Policies about HR conflict confirmation and formulas are conservative engineering choices, not verbatim case requirements.

## Original external pack
The checked-in compact recipe is derived from the 17 original synthetic attachments. CI rebuilds ZIP containers, verifies all uncompressed OOXML entries (plus exact corrupt bytes) against independently derived aggregate SHA-256 `a0aa777b6decada9d7f335aba03afd74b269ef67ff6ae3b9b0e2f2f090aea644`, then runs the previously optional acceptance test. ZIP compression/header bytes are not identical to the original archives; use the raw attachment locally for byte-exact testing. No Python runtime dependency is added to the application.
