# Domino — an autonomous, fresh-context execution chain for Claude Code

Domino turns a long development plan into a chain of **small, isolated Claude sessions**
that execute it unattended: an hourly heartbeat wakes a fresh **orchestrator** that only
delegates; every atomic task gets a brand-new **worker** with a complete, minimal brief;
every milestone is audited by an independent **evaluator** that re-runs the proofs
itself; anything requiring a human lands in a **blockers file** instead of a question.

Born in a real production project (a packaging-prepress CAD workstation) where the owner
needed weeks of development to proceed with zero interruptions.

## Why fresh contexts, why dominoes

Long agent sessions rot: context fills with stale detail, and quality decays exactly when
the work gets hard. Domino's answer is structural, not prompt-engineering:

- **One task = one worker = one context.** A worker is born, receives a complete brief,
  executes, proves it with command output, commits, and dies.
- **Managers rotate.** The orchestrator ends its session at every phase boundary; the
  next heartbeat brings a fresh one. Nobody accumulates drift.
- **Token discipline is a protocol, not a hope.** A tiny `state.json` points to the one
  phase file that matters. Orchestrators read that. Workers read *nothing* but their
  brief. Evaluators read one milestone section. Nobody re-reads the whole plan.
- **Verification is adversarial.** Milestone evaluators are instructed to trust nothing
  any prior agent reported and re-run every proof command themselves.
- **Failure is bounded.** A failed task gets exactly one fresh retry; a second failure is
  recorded and routed around. Failed milestones become new front-of-queue tasks. Nothing
  ever spins in place.
- **Quota exhaustion is a pause, not a crash.** The hourly heartbeat *is* the retry.

## How it works

```
launchd (hourly + at login)
  └─ scripts/domino-heartbeat.sh        kill-switch + single-flight lock
       └─ claude -p "execute the domino skill"        ← fresh ORCHESTRATOR
            ├─ reads state.json → queue/<phase>.json  (nothing else)
            ├─ splits any non-atomic task into .1/.2 sub-tasks first
            ├─ spawns ONE fresh WORKER per task (complete brief, zero plan access)
            ├─ phase end → checkpoint → session ends (manager rotation)
            └─ milestone end → fresh EVALUATOR re-runs every proof itself
```

## Install

1. Copy `skill/SKILL.md` to `.claude/skills/domino/SKILL.md` in your repo and edit its
   CONFIG block (branch, paths, proof commands).
2. Copy `scripts/domino-heartbeat.sh` into your repo; edit the CONFIG lines at the top.
3. Create your plan as `docs/expansion/`-style files: `state.json` (pointer),
   `queue/<phase>.json` (tasks), `BLOCKERS.md` — see `templates/queue/`.
4. Copy `templates/settings.example.json` ideas into your repo's `.claude/settings.json`
   — an explicit allow/deny list is what makes unattended runs safe.
5. Create the kill switch: `touch ops/domino/ENABLED`.
6. **Ignite** (the one deliberately human step — see below):

```bash
cp templates/com.example.domino.plist ~/Library/LaunchAgents/com.yourname.domino.plist
# edit the paths inside it, then:
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.yourname.domino.plist
```

Linux: use a cron entry or a systemd user timer targeting the same script.

## The human ignition is a feature

Claude Code's safety layer will refuse to let an agent run `launchctl` — and it should:
an AI installing its own always-on, self-restarting execution loop is exactly what ought
to require one deliberate human action. Domino embraces that: the agent builds
everything, and a human performs the single 10-second ignition. Stopping is even easier:
delete `ops/domino/ENABLED` (soft stop at next heartbeat) or `launchctl bootout` the
agent (hard stop).

## The safety model

- **Kill switch file** — checked before every launch.
- **Single-flight lock** — `RUNNING.json` with a live-PID check; stale locks are cleared,
  a second orchestrator is never started over a living one.
- **Explicit permission allow/deny** — deny `sudo`, `launchctl`, force-push, and writes
  outside the working tree; deny fetching competitors' assets if your project has
  legal boundaries. Unattended autonomy without an explicit deny-list is negligence.
- **Bounded retries** — one fresh retry per task, then route around and record.
- **Blockers, not questions** — external needs accumulate in a file the human reads at
  milestone boundaries.
- **Evidence or it didn't happen** — a worker claiming success without pasted command
  output is treated as failed.

## Task schema (see templates/queue/)

```jsonc
{ "id": "E0-01", "phase": "E0", "milestone": "M0",
  "tier": "sonnet",            // sonnet = mechanical, opus = design/debug-heavy
  "state": "ready",            // ready | in_progress | done | failed | blocked
  "blockedBy": [],
  "title": "...",
  "spec": "complete, self-contained instructions",
  "acceptance": ["npm test", "..."],   // the worker runs these ITSELF
  "notes": "" }
```

## Credits

Built by **Pini Ben Meir** (Parash Ltd) with Claude (Anthropic), extracted and
generalized from the autonomous development workflow of a production packaging-prepress
CAD project. MIT licensed — use it, break it, improve it.
