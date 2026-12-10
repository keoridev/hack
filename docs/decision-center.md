# Decision Center v1

Base: upstream c8dbc570 (tree identical to verified 834640f). Isolated Dart-only feature.

- Overview opens a read-only Decision Center. Chronological forecast of the existing HR demo lists or separately selected future XLSX files (maximum 64); rejects blocked, past or duplicate-date lists; never mixes sources. Physical occupancy, usable capacity, vacant reserved beds, shortage, data conflicts, unmatched departures and per-zone risk. Forecast is conditional on provided lists and fixed initial inventory, not a probability model.
- Current import draft can open the same analysis. Alternatives use exact draft occupancy, clone rooms/stays, preserve everyone already placed, preserve HR dates and verify rules before displaying. Repair scenarios only simulate completed repair; alternative profile excludes P4; repacking is deliberately limited to unpinned algorithm-assigned newcomers in the current rotation, with no moves of confirmed residents. Each option gives before/after deficit and exact bed changes. No automatic application, no QR or state writes. Manual execution remains in existing commandant workflow.
- Bounded heuristic alternatives, not proof of globally optimal management decisions or all possible combinations. At most 20 individual repair rooms plus all relevant rooms combined; no costs invented. Does not predict unsupplied arrivals, guest bookings or repair completion.
- Tests: independent fixtures, actual 16-list forecast, external forecast, UI, full regression with 17 verified external XLSX contents, release build.
