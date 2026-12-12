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
