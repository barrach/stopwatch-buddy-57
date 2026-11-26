# Productivity loading regression

Rule: saved productivity data must load on every authorized screen without being replaced by an empty dashboard because queries time out.

## Cause and fix

The selected security update evaluated account and contract authorization separately for each observation row. Parallel late-page requests timed out with error 57014; the dashboard rendered its default empty array. No records were deleted.

Read policies now evaluate administrator status and the approved assigned contract once per statement. The same contract restriction remains in force. Observations, routes, contracts, contract names, and saved reports use this optimization.

## Checked paths

- Dashboard, records, reports, AI report input, and audit: read their shared fetchAllObservacoes calls and pagination implementation; all inherit the optimized observation read rule. Ran each signed-in screen.
- Saved reports and comparisons: read the saved-report query; inherits the optimized report rule. Ran the saved-reports screen.
- Daily reprocessing: read dynamicObservationSync and live recalculation/trigger definitions; daily observation reads inherit the optimization. Existing calculation and write behavior was left unchanged.
- Background offline synchronization: read useOfflineSync and offlineQueue; these send queued writes, not bulk productivity reads, and were left unchanged.

## Tests

- Before: signed-in dashboard showed zero and fourteen timed-out data requests.
- After: dashboard displayed 50,107 weighted samples and populated charts in 4.53 seconds, with no failed data requests.
- Shared loader returned all 9,849 unique active observations and 181 audit observations in 1.10 seconds.
- Records displayed 50 rows on its first page; audit displayed 181 rows.
- Live verification migration checked every affected policy's scalar-subquery structure, observer/viewer contract isolation, complete administrator visibility, and the offset-9,000 page under a three-second statement limit.
- Regression assertion retained in supabase/tests/selected_access.sql; equivalent live check executed through the privileged migration connection.

No existing records, formulas, roles, approval states, or contract assignments changed.