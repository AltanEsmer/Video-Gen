# GitHub Issues

Use `gh` from this checkout for AltanEsmer/Video-Gen.

- Publish issues and specs with `gh issue create --title "..." --body-file -`.
- Fetch a ticket with `gh issue view <n> --json number,title,body,labels,comments`.
- List open tickets with `gh issue list --state open`, adding `--label` as needed.
- Use `gh issue comment`, `gh issue edit --add-label` or `--remove-label`, and `gh issue close` for updates.

**PRs as a request surface: no.**

## Wayfinding operations

Use one `wayfinder:map` issue. Link child issues as GitHub sub-issues and label each `wayfinder:research`, `wayfinder:prototype`, `wayfinder:grilling`, or `wayfinder:task`. If sub-issues are unavailable, use a task list on the map and put `Part of #<map>` in each child.

Use `gh api` with GitHub database IDs for sub-issues and blocking dependencies. If dependencies are unavailable, record `Blocked by: #<n>` in the child body.

Choose the first open, unassigned child in map order whose blockers are closed. Claim it with `gh issue edit <n> --add-assignee @me`. Comment with the resolution, close the ticket, and add a summary and link to the map’s Decisions-so-far.
