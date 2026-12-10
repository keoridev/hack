# Rule 7: guest / worker room separation

A room may contain guests only or rotation workers only, never both. Empty rooms can be used by either group subject to camp, sex, shift (workers), repair, bed reservation and other existing hard rules. Classification uses Person.isGuest, not the occupation name. Existing mixed occupancy is flagged for manual resolution, not automatically evicted. Expired guest stays are removed before allocation; a room is not released while another guest remains. Candidate lookup, own beds, manual moves, draft choices, alternative corpora, decision scenarios and forecasts share the rule. Guest-only rooms do not contribute to shift partition capacity. The rule is not a permanent reservation of entire buildings.

Test: flutter test test/admin/guest_separation_test.dart --reporter expanded.
