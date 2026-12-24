# AGENTS.md

A Salesforce DX project (`force-app/`, API version 68.0).

## Orgs

- **Default org:** the `undeclared-sharing` scratch org. Every `sf` command below targets it unless `--target-org` says otherwise.
- **Default Dev Hub:** `blixtar`. You need it only to create, list or delete scratch orgs.

Org logins live in the local `sf` config, which git ignores. If `sf org list` doesn't show both aliases, stop and ask the user to log in. Don't create a new scratch org yourself to get around a missing login.

## Setup

```bash
npm install          # also turns on the husky pre-commit hook
npx skills install   # restores .agents/skills and .claude/skills from skills-lock.json
```

## Verification

Run these after every change. All of them must pass before work counts as done.

| Check           | Command                                                                                       | Covers                                           | Typical time           |
| --------------- | --------------------------------------------------------------------------------------------- | ------------------------------------------------ | ---------------------- |
| Formatting      | `npm run prettier:verify`                                                                     | Apex, LWC, Aura, XML metadata, JSON, Markdown    | ~1s                    |
| Linting         | `npm run lint -- --no-error-on-unmatched-pattern`                                             | LWC and Aura JavaScript                          | a few seconds          |
| LWC unit tests  | `npx sfdx-lwc-jest -- --passWithNoTests`                                                      | Jest tests in `**/lwc/**/__tests__/`             | a few seconds          |
| Static analysis | `sf code-analyzer run --rule-selector pmd:Recommended --target force-app --view table`        | Apex and metadata, including Apex sharing rules  | ~30s                   |
| Apex deploy     | `sf project deploy start --wait 10`                                                           | Compiles and saves the source in the scratch org | depends on change size |
| Apex tests      | `sf apex run test --test-level RunLocalTests --code-coverage --result-format human --wait 10` | Every local Apex test, run in the scratch org    | depends on test count  |

Notes:

- **Fixing formatting:** `npm run prettier` rewrites files in place. Run it, then run `prettier:verify` again.
- **The lint and Jest flags are needed** because `force-app` has no JavaScript or Jest tests yet. Without the flags, both commands exit with an error when there's nothing to check. The table calls `sfdx-lwc-jest` directly because `npm test` doesn't pass the flag through to Jest.
- **Apex tests run against the org, not your files.** Deploy first, then run the tests, so they test what you just wrote.
- **Until the first Apex test class exists**, the Apex test command fails with `No tests found for category: Apex`. That's expected and doesn't count as a failure.
- **Coverage:** each Apex class and trigger needs at least 75% test coverage. Production deploys require that.
- **The pre-commit hook** (husky plus lint-staged) formats staged files with Prettier, lints staged JavaScript and runs related LWC tests. Don't bypass it with `--no-verify`.

## Worktree init

Parallel tasks run in git worktrees, which don't have the files git ignores. These commands link them back to the main checkout.

**Gather** (run in the main checkout):

- `MAIN_DIR` — `pwd`
- `TARGET_ORG` — `sf config get target-org --json | node -pe "JSON.parse(require('fs').readFileSync(0)).result[0].value"`
- `DEV_HUB` — `sf config get target-dev-hub --json | node -pe "JSON.parse(require('fs').readFileSync(0)).result[0].value"`

**Apply** (run in the worktree):

```bash
ln -s ${MAIN_DIR}/node_modules node_modules
mkdir -p .agents .claude
ln -s ${MAIN_DIR}/.agents/skills .agents/skills
ln -s ${MAIN_DIR}/.claude/skills .claude/skills
sf config set target-org=${TARGET_ORG}
sf config set target-dev-hub=${DEV_HUB}
```

All worktrees share the one scratch org. Two parallel tasks deploying to it at the same time can overwrite each other's metadata. Parallel tasks may run local checks freely (formatting, linting, Jest, Code Analyzer), but org deploys and Apex test runs belong in a sequential task or the integration step.
