# Architecture rules

- Route productivity groups observations by route ID and consumes the dashboard's existing HH weights; this preserves contract isolation and avoids a second weighting model.
- Enforce approved account, role, and contract access in database policies using fixed-search-path helpers; this protects every client query without trusting frontend filters.