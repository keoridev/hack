# Rule engine acceptance

Pinned baseline 9f3eade (previous CI green). New tests first; no production code changes.

Independent fixtures cover all six case rules, audit, manual operations, repeat imports and stale drafts. The exact oracle covers 301 empty same-profile small-zone instances only, not global optimization. Strict vacant pair reservation, overlapping partners, L1/L2 manual restriction, rejecting an all-invalid no-op confirmation and not auto-applying bundled demo rotations for external imports are conservative proposed policies, not verbatim extra requirements. Review separately from explicit case rules. No private customer data added.

Run: flutter test test/admin/rule_engine_acceptance_test.dart --reporter expanded
