# Decision log: Org setup for the omitted-sharing demo

## What the run started from

The brief, given on 30 December 2026, describes a whole project. It demonstrates how Apex classes with omitted sharing behave at API 66.0 and earlier compared with API 67.0. It needs a private custom object, a restricted user with a custom profile and permission set, owned and unowned demo records, two sets of Apex classes with tests, a React UI, and distribution as an unlocked package.

speccy suggested splitting this into runs. The user split it into four: org setup, demo Apex and tests, UI, and packaging. **This run covers org setup only.**

The user then gave the setup details:

- the object name, Work Report, and its four fields
- Status as the field with restricted field-level security
- CSV files for source deploys, and an Apex and LWC data generator for package installs

## Spikes before the first read

Two spikes answered the draft's open questions and changed the spec:

- **An unlocked package can't create a profile.** The first draft gave the restricted user a custom profile on both paths. Now the custom profile lives outside the package directory. The generator falls back to Standard Platform User when the custom profile isn't in the org.
- **`sf org create user` runs only against scratch orgs.** The first draft had the CSV path work in any org. Now it's scratch orgs only, and the generator also creates the restricted user.
- **Log in as is off by default.** The first draft turned it on "wherever an org setting allows it". Now it's set in the scratch org definition and a deployable security setting, with a manual step for package installs.
- **The CSV files need a stable key to rerun without duplicates.** That added a fifth field, Demo Key.

## Reruns: upsert replaced by delete and reload

- **Proposed:** a fifth field, Demo Key, as an external ID. Reruns would upsert on it, updating the demo records and leaving any others alone.
- **Decided:** a rerun deletes every Work Report in the org, then loads the demo set again. Work Report keeps its four fields.
- **Why:** the user asked why a demo object can't simply be wiped and repopulated. That's simpler, needs no extra field, and returns the org to exactly the demo set. The restricted user still needs a fixed value on their user record, so the CSV files can name the owner without an org-specific ID.
- **Origin:** User

## Restricted field: Status replaced by Customer Feedback

- **Proposed:** Status, read-only for the restricted user. This was the user's own first choice.
- **Decided:** Status is editable by both users. A new picklist, Customer Feedback (Positive, Neutral, Negative), is read-only for the restricted user and editable by admins. The generator picks random Status and Customer Feedback values. The CSV file also ships as a static resource, which the generator reads.
- **Why:** the user changed the design. No reason was given for swapping the field.
- **Origin:** User

## Spec critique, round 1

- **Fallback profile (finding 2), rejected.** The critic worried Standard Platform User might grant edit access to Customer Feedback. The user ruled it out: standard profiles have no field access to custom fields by default. Origin: User.
- **Record ownership (findings 3 and 4), reshaped.** The critic flagged that a record's new owner probably needs read access first, and that an empty owner cell in the CSV was untested. The user agreed with the first point and made it explicit: in every data path the admin's permission set is assigned before any records are created. For ownership, every path now creates all demo records as the admin, the default owner, then hands three of them to the restricted user. The CSV carries no owner column. Origin: User.
- **Admin permission set (finding 1), adopted.** Asked what convinced them, the user said: "Item 1 reminded me that an admin won't get field access without it being explicitly granted, thus requiring a permission set." Origin: speccy, user-agreed.

## Custom profile dropped for Standard Platform User

- **Proposed:** the brief asked for the restricted user to have their own custom profile. After the packaging spike, the spec kept a custom profile outside the package directory, and the generator fell back to Standard Platform User when the profile wasn't in the org.
- **Decided:** the restricted user always has Standard Platform User, on both paths. There's no custom profile.
- **Why:** round 3's finding 1 pointed out that no criterion tested the fallback, which every package install takes. The user asked whether a scratch org without the profile could test it, judged that too complicated, and removed the cause instead. The licence stays the same, and the permission set already grants all Work Report access.
- **Origin:** User

## Plan review: one Apex class creates the user on both paths

- **Proposed:** the planner replaced `sf org create user` on the scratch path with anonymous Apex that calls the same class as the generator. The user had pictured the CLI command on the scratch path and Apex only on the package path.
- **Decided:** keep the shared Apex class on both paths.
- **Why:** each rule (the restricted user, the permission set assignments, the three handed-over rows) is written once, so the two paths can't drift. It also avoids shell code to make `sf org create user` rerunnable.
- **Origin:** speccy, user-agreed
- **What convinced the user:** "I thought it a waste of time at this point rewriting the spec, when either way of solving it works. It is also reduced project complexity."

## Build: the generator stops randomising picklist values

- **Proposed:** the generator gives each record a random Status and Customer Feedback; the CSV load keeps the file's fixed values.
- **Decided:** both paths use the CSV's values. The random choice and its test seam are removed.
- **Why:** raised mid-build. The user said: "The CSV Status and Customer Feedback values were meant to be randomized once. You can simply use the CSV values. They don't need to be randomized every time."
- **Origin:** User

## Packaging everything that can be packaged

- **Decided:** every component in `force-app` is a metadata type unlocked packages support. The Log in as setting, which can't be packaged, lives in `unpackaged`.
- **Why:** run 4 packages this work. The readability pass noticed the spec states this as a lead decision but never gave it an entry. It comes from the brief, which asks for distribution as an unlocked package.
- **Origin:** User

## Review: setup stops on an inactive restricted user

- **Proposed:** the code reviewer found that if someone deactivated the demo user, a rerun of setup reported success and the record load then failed. speccy's fix made setup reactivate the user automatically.
- **Decided:** setup doesn't reactivate. It stops with a message naming the user and asks the admin to reactivate them in Setup > Users, then rerun. The README, the generator's banner and the user script say so.
- **Why:** the user, at wrap-up: "If there's a good reason for the user to be deactivated it would be impossible for the setup process to know that and activating a user without the knowledge of the admin seems against good governance."
- **Origin:** User (overrode speccy's autonomous call)

## Review: smaller calls made without a gate

- **Manage Users check counts only active assignments.** An inactive session-based permission set no longer passes. Origin: speccy, alone.
- **CSV files are forced to LF line endings** (`.gitattributes`), so a Windows checkout doesn't break the CLI load. Origin: speccy, alone.
- **The Low ApexDoc warning on `DemoSetupException` is accepted.** Round 1 removed a comment that only restated the class name, and that brought the warning back. Two lenses disagreed. Low findings don't fail the gate, and a comment that lists every failure condition would drift. Origin: speccy, alone.
- **Deferred to the user:** tests that need a free Platform seat, and the profile lookup by its English name. Both are design choices. See `.speccy/org-setup-20261230-1127/deferred.md`. Origin: speccy, alone.

## Wrap-up: test try/catch blocks share two capture helpers

- **Proposed:** round 3's codebase-fit lens wanted one helper for the four copy-pasted reject blocks in `restrictedUserCannotRunSetup`. It was left unaddressed at the round cap, because no later round would check the extraction.
- **Decided:** the user's inactive-user change pushed the test class to a Moderate cyclomatic complexity finding. Two capture helpers (`captureSetUpUsersMessage`, `captureHandOverMessage`) now replace five inline try/catch blocks. That clears the Moderate finding, and every assertion is unchanged. An assertion helper, the original suggestion, was tried and dropped because it raised complexity. speccy read the diff in place of a review round.
- **Origin:** speccy, alone
