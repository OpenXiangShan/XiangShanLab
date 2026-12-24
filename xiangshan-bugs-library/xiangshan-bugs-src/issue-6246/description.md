fix(Rename): fix vl free-list leak that permanently stalls rename

Hello, here is a pull request for a bug I found.

## Problem

The vl rename free list leaks one physical register every time a control-flow
redirect fires while a vl-writing instruction is in flight and survives the
redirect (so it is not flushed and commits normally). After about 17 such
redirects the 31-entry vl free list is empty, rename can no longer allocate a
vl destination, and the core stops committing. There is no trap, no exception,
and no architectural exit: the program hangs (or trips `rob_commit_stuck` on
builds that assert it).

Root cause: the vl free list takes its walk requests from `io.vlCommits`
(RegNext of the VTypeBuffer commits) but its walk state from
`io.rabCommits.isWalk`, one cycle out of phase, so a vl walk-request that
outlives the RAB walk is dropped and the vl free-list head rolls back past a
surviving vl uop.

## Fix

Two commits, both feeding the same leak:
- `fix(Rename)`: drive the vl free-list walk state, its allocate gate, and the
  rename accept/specWen gates from `io.vlCommits.isWalk`, the same stream as its
  walk requests. The int/fp/vec/v0 free lists are untouched.
- `fix(VTypeBuffer)`: widen the `commitSizeNext`/`walkSizeNext`/`spclWalkSizeNext`
  wires from `RabCommitWidth` (4 bits) to the buffer size, so the walk accounting
  no longer truncates past 15 in-flight vtype entries (a second latent path to
  the same leak).

Assisted-by: Claude:claude-opus-4-8 [Claude Code]
