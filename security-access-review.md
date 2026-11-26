# Selected access findings review

Rule: users may access only authorized contracts and actions; administrators retain management access.

## Checked access paths

- Login and signup: read the contract picker query; active names and identifiers remain public, private contract fields are not granted.
- Dashboard, records, reports, AI report input, saved reports and comparisons: read their table queries and the shared pagination helper; database policies now limit contract-owned rows.
- Observation entry, including interval and retained photo code: read insert queries; database checks require observation permission and a route belonging to the observation contract.
- Records editing, imports, deletion, restoration and audit: read queries; database policies limit observation changes to authorized contracts and reject viewer changes.
- Contract, route, specialty, category and function management: read management queries; changes now require an approved administrator.
- Account status, sidebar approvals, user management and approvals: read profile/role queries and the admin-users function; profile and role reads are owner/admin scoped and changes require administrators. The function checks the authenticated caller's stored administrator role.
- Shared observation reprocessing: read dynamicObservationSync and the live database trigger/function definitions. Client reads are contract scoped. Existing privileged recalculation functions are a separate function-security concern, outside the ten selected table-policy findings; they were not changed.
- Signup and audit triggers: read live definitions; existing automatic profile creation and audit attribution were preserved.

## Verification

- Applied live role checks in the verification migration: anonymous private-table access denied; signup audit fields denied; observers cannot read another contract or change configuration, approvals or roles; viewers cannot update observations; unapproved identities cannot read application tables; administrators retain access.
- Standalone SQL regression test is retained for privileged test environments. The sandbox's direct connection cannot assume database roles, so equivalent checks were executed successfully through the privileged migration connection instead.
- Signed-in administrator browser checks: records, observation entry, approvals and settings open; protected reads return 10,030 observations, four contracts, 14 profiles, ten roles, eight routes and 18 saved reports without access errors.
- Recheck scan: all ten selected table-policy findings absent; statuses marked fixed. One unrelated password-protection finding remains unchanged.
- No existing observations, saved reports, roles, approval states or contract assignments were modified.