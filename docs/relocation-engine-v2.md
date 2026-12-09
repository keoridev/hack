# Relocation engine v2

Based on upstream f4c901ee55514b404cb470c573a95f617784f08a plus fork acceptance 45ee57cc421040cd381f733c78c122ec7d36bab2. Preserve editable held rows and QR workflow. All logic remains Dart, in process.

- Strict calendar and explicit unknown values; duplicate IDs across sheets; retain held rows for operator correction.
- Shared rules for automated candidates, manual picks and moves. Vacant fixed beds remain reserved; overlapping partners are unresolved instead of silently split. Invalid room/profile, unknown employee attributes, invalid stay intervals cannot enter confirmed occupancy. An unavailable own bed may fall back to unreserved lawful space, as in upstream tests.
- Exact bounded subset-sum optimization for empty rooms in an independent camp/corpus/sex zone, with occupied shifts fixed. Not a proof of globally optimal assignment across corps or changing existing residents. Day wins equal-cardinality ties. Existing room packing remains a soft objective.
- External Excel does not execute bundled demo lists. Explicit demo browsing retains simulation behavior. Draft invalidation on occupancy/repair changes; replay and past-date guard. Manual exception uses HR planned end date. No all-invalid no-op confirmation.
- CI must verify both original and new acceptance tests. Some strict policies go beyond explicit case wording; no deployment/merge is authorized by this branch.
