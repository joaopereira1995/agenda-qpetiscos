# Build 973 | AVA-001 audit and partial candidate
Baseline 972: 3af2cb3756a6a146960099955cb1d156393c255f. PROD main 2475e33f95ed8fc16cf2a37978a7cc10d0471a46.
Read-only TEST audit: 206 events, 6 orders, 10 revisions; 3 active orders in past-cutoff services without live occupancy. Do not repair them by deletion or silent closure.
## Observed database contract
- save_layout already validates nine units, collision, rectangular contiguous groups, numbering, Mesa 1 component rules and retained historical groups; it rejects changes of composition/position for occupied or reserved groups. Never remove this protection globally.
- b6_close_due releases occupancy and closes layout at service cutoff. b6_read hides occupancy at cutoff, submit_locked requires live occupancy and open layout; directory can_edit likewise. PED-033 requires coordinated changes across cron, read, editor, manual release and widgets, not merely skipping cron.
- event reassignment trigger requires release before changing a completed reservation group. Keep event identity and historical snapshots.
- active order unique per group, active occupancy unique per group and event. Use existing owner advisory lock, explicit expected revisions, request UUID, actor validation and immutable revision records.
- Drafts currently local to device/owner/group. Server edit lock does not prove a disconnected device has no unsent draft. Do not silently discard or merge stale drafts. Need reconciliation before advanced actions.
## Candidate
sql/orders-beta3-operations.sql prepares transfer and reopen on the same eligible open service, with actor, revision checks, free target, no active lease, explicit request deduplication and before/after group metadata. No SQL applied; no QA results claimed. Reopening past/retired services requires PED-033 reconciliation. Reopen now matches the exact close revision to the release history using owner, layout, group, device and transaction timestamp. Read-only audit found 3/3 single matches for existing close revisions; the operation still needs transactional QA. The transfer selector and confirmation are drafted in the existing Web/Android shared UI. No claim of successful execution.
## Remaining gates
AVA-003/014: selector + existing four-theme dialog and integration.
AVA-004–009: transactional geometry adapter using the full existing validator, reserve/occupancy association, stable order IDs, source order lineage, preserve quantities/price/notes, exact conservation tests, no partial commits.
AVA-010/011: kitchen move and merge messages, no false NEW lines or reset timer; historic group names at operation time; source revisions preserved; merged orders not independently reopened or counted twice.
AVA-012/013: reopening and draft reconciliation, stale client, competing devices, idempotency, PED-033 lifecycle.
AVA-015/016: fresh TEST backup, rollback tests, real authenticated role, cross-owner denied, CI and manual QA. No build bump or integration until remaining gates addressed.
Existing baseline and 106 PASS scenarios retained. No Beta 4.

## Candidate implementation and validation, 13 December 2026

The preceding sections record the initial audit. The candidate code is a3462d5a59c5f0514629c568ac992df80578d9e2; the eight frozen prototypes, 94 references and 106 historical Build 972 PASS results remain unchanged. Backup TEST #14: run 49013034450, artifact 16633716080. No restore was executed. Seven SQL files must be applied atomically, in this order:

1. `orders-beta3-reservation-links.sql`
2. `orders-beta3-draft-claims.sql`
3. `orders-beta3-operations.sql`
4. `orders-beta3-ped033.sql`
5. `orders-beta3-geometry.sql`
6. `orders-beta3-kitchen.sql`
7. `orders-beta3-final-guards.sql`

Confirmed in TEST transactions with rollback: full move, eligible destination, exact order conservation, joined source order history, separation choice, both arrived reservations retained, chained kitchen acknowledgement and unchanged arrival timestamp, reopening, stale revision/request/actor rejection, persisted draft claim, invalid geometry rollback, ordinary renumber notice, manual release protection and draft recovery after cutoff. Geometry uses the original G2 validator. The closed-service repair only reinstates uniquely attributable prior occupancies, never deletes orders. The validation SQL files cover operations, geometry, reservations, cutoff, PED-033 and authenticated role. Additional rollback trials covered ordinary renumber, direct release, first-order draft cutoff and joining an occupied table without an order.

Isolated run 49132287683: 8 transfer/confirmation scenarios, 12 actual browser pointer interactions (four themes, three viewports), 6 static groups and 60 integrated kitchen checks confirmed. Build 972 regression run 49131729439: 33 browser checks confirmed, including one selection smoke check plus 32 editor/floor/kitchen checks. Final regression gate of run 49132287683 must also succeed before deployment. UI fixtures mock RPC responses; database transactions independently exercise real TEST SQL, including actual authenticated role. Physical Android widgets and cross-device live acceptance remain unverified. These counts do not constitute a 28/28 manual acceptance.

AVA trace: 001 audit; 002–003 transfer and targets; 004–009 join, merge, split, destination, renumber, reservations; 010–011 kitchen and history; 012 reopen; 013 concurrency, drafts, request idempotency; 014 Web/Android shared UI and widget routing; 015 SQL/security/regression; 016 publication gate. QA-973-01–04 transfer; 05–08 join/merge; 09–12 split/geometry; 13–16 reservation/occupancy/renumber; 17–20 kitchen/history; 21–24 concurrency/recovery; 25–28 reopen/security/regression. Retain individual acceptance as a separate exercise, no automatic PASS for unexecuted tests.

Compatibility: local drafts created before a server claim existed cannot be discovered retroactively. Update all TEST devices to Build 973 and review any outstanding legacy local draft. An old v2 client can register a conservative claim but cannot clear it with the v3 clean confirmation; use the updated origin device. A draft held by a disconnected device is not silently discarded. Reopen is restricted to the same eligible open service with the original free group. No Beta 4 work or production access.

## TEST reconciliation, 15 December 2026

Build 973 application baseline remains d4f7a22. TEST migration 20261215150017 records the existing installation of the seven modules above. It checks 23 function definitions, private tables, reservation trigger and history protections. It is a checkpoint for an existing TEST database, not an installer. Do not replay the seven scripts or apply this checkpoint to PROD. No application data rollback is required.

The isolated orders-session-recovery test covers simultaneous acquisition, offline draft recovery, stale revision isolation, a lost reply, unavailable storage and a late acquisition after closing. It uses simulated RPC and independent client storage. Physical Android widget and live cross-device acceptance remain open. No Beta 4.
