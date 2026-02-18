# Conductor Workflow

## The Evaluate-Loop

Every track follows this automated cycle:

```
PLAN → EVALUATE PLAN → EXECUTE → EVALUATE EXECUTION
                                       │
                                  PASS → 5.5 BUSINESS DOC SYNC → COMPLETE
                                  FAIL → FIX → re-EXECUTE → re-EVALUATE (loop)
```

## Steps in Detail

### Step 1: Plan (`loop-planner`)
- Read `spec.md` for requirements
- Check `tracks.md` for overlap with existing tracks
- Produce `plan.md` with phased tasks using `[ ]` checkboxes
- Identify dependencies and risks

### Step 2: Evaluate Plan (`loop-plan-evaluator`)
- Verify scope matches spec
- Check for overlap with other tracks
- Validate dependencies are correct
- For technical tracks: CTO review via `cto-advisor`
- Produces: **Plan Evaluation: PASS** or **Plan Evaluation: FAIL**

### Step 3: Execute (`loop-executor`)
- Implement tasks from `plan.md` one by one
- Mark each task `[x]` when complete
- Commit at logical checkpoints
- Update plan.md with progress

### Step 4: Evaluate Execution (`loop-execution-evaluator`)
- Run `flutter analyze` on affected apps
- Verify all tasks are marked `[x]`
- Check output matches spec requirements
- Produces: **Execution Evaluation: PASS** or **Execution Evaluation: FAIL** with fix list

### Step 4.5 (on FAIL): Fix (`loop-fixer`)
- Address each item in the fix list
- Re-run analysis/checks
- Return to Step 4

### Step 5.5 (on PASS): Business Doc Sync
- Update relevant docs in `docs/`
- Log decisions in `conductor/decision-log.md`
- Commit: `docs: sync business docs — [description]`

### Step 6: Complete
- Mark track complete in `tracks.md`
- Update `conductor/index.md`
- Commit: `docs: complete [TRACK-NAME] - evaluation passed`

## Fix Cycle Limit

If FIX → EVALUATE loops more than **3 times** without PASS, the conductor pauses and requests user intervention.

## Quality Gates

All tracks must pass:
1. `flutter analyze` — 0 issues on affected apps/packages
2. All plan tasks `[x]` completed
3. Implementation matches spec
4. No regressions in existing functionality

## Project-Specific Rules (Delivery Platform)

- RTL-first: `EdgeInsetsDirectional`, `AlignmentDirectional`
- No `mounted` — use `context.mounted` after async gaps
- Always `{}` for if-body (curly_braces lint)
- `DropdownButtonFormField`: `initialValue` not `value`
- Supabase: verify column exists before `.select()`
- Migrations: always `IF NOT EXISTS` / `CREATE OR REPLACE`
- Never skip order status machine states
- InkWell with Row>Expanded must be wrapped in Expanded
