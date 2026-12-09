# QA acceptance v1

Scope: customer archive rotations and actual Flutter widgets, in an isolated
fork branch. Expected counts and first-rotation personnel IDs were extracted
independently from the original customer XLSX files with Python ZIP/XML parsing.
All data is the case's synthetic data.

Run:
    flutter test test/admin/qa_acceptance_test.dart --reporter expanded
    flutter test --reporter expanded

Checks:
- 16 original rotations: input counts/date, first exact ID lists, accounting,
  independent constraints on raw records, resident conservation, preview
  isolation and confirmation.
- 32 seeds x 200 synthetic arrivals, random repair rooms, both camps and shifts;
  independent state checks and deterministic replay.
- Real overview and import widgets: KPI values, actual button interactions,
  draft/confirm/navigation and updated overview.
- Duplicate ID workbook: blocked import, disabled calculate, unchanged state.

Not yet covered: physical Chrome file-picker integration, pixel screenshots,
real multi-device sync, persisted state after restart, concurrency, sports
capacity across devices, full per-field oracle for every workbook, optimality,
ZIP resource bounds, or the complete external 17-workbook pack. No production
changes in this branch at this stage. A failure is evidence to investigate, not
permission to weaken the assertion.
