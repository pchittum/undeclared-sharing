# Specification: Org setup for the omitted-sharing demo

**Status**: Draft

## Goal

This spec produces the org that the later omitted-sharing demo runs against: a private Work Report object, a restricted user, and demo records split between that user and an admin. It is the first of four runs. The others are the demo Apex and its tests, the UI, and packaging.

A class with omitted sharing is an Apex class that declares none of `with sharing`, `without sharing` or `inherited sharing`. Salesforce changed how those classes behave in API 67.0. The demo can only show that change if a limited user can see some records and not others.

Two decisions shape the rest:

- **Two ways to set up, one data file.** In a scratch org, a script creates the restricted user and a CSV file loads the demo records. In any other org, including one with the package installed, an admin runs a generator that creates the user and loads the same CSV, which ships in the org as a static resource. Both leave the same records with the same owners.
- **Everything that can be packaged must be.** Part 4 builds an unlocked package from `force-app`. The custom profile and the org security setting can't go in a package, so they live in a separate directory that is deployed but never packaged.

## Deliverables

- **Work Report**, a custom object whose org-wide default (the baseline record access for users who don't own a record) is Private, for both internal and external users. Its fields:
  - Report Date (date)
  - Status (picklist: Draft, Revision, Approved; defaults to Draft)
  - Description (text)
  - Notes (long text)
  - Customer Feedback (picklist: Positive, Neutral, Negative; no default)
- **A permission set** that lets the restricted user read, create and edit Work Reports. They can read Customer Feedback but can't edit it. It also gives them the Work Report tab.
- **An admin permission set** that gives the Work Report tab and edit access on every Work Report field. The scratch org script and the generator assign it to the admin.
- **A custom profile** for the restricted user, on the Salesforce Platform licence, granting no access to Work Report itself. It's deployed from a directory that `sfdx-project.json` deploys but never packages.
- **A restricted user**, created in a scratch org by a script that assigns the custom profile and the permission set.
- **Demo records**, some owned by the restricted user and some owned by an admin. With no other sharing, the restricted user sees only their own.
- **A CSV file** holding the demo records, with no owner column. It's in version control and in the org as a static resource (a file stored in Salesforce and deployed as metadata). On the scratch org path, a documented step loads it as the admin after the user script, then makes the restricted user the owner of three records.
- **A data generator**, made of an Apex class and a Lightning Web Component. An admin runs it from the Salesforce UI. It:
  - assigns the admin permission set to that admin;
  - creates the restricted user if they don't exist and assigns the permission set;
  - creates the demo records from the CSV static resource as the admin, giving each a random Status and Customer Feedback;
  - makes the restricted user the owner of three records.
- **Log in as for admins**, switched on by the scratch org definition for new scratch orgs, and by a deployable security setting for existing orgs. The setting is deployed from the unpackaged directory.
- **A setup guide** in the README covering both paths, from an empty org to a restricted user who sees only their own records. It warns that rerunning setup deletes every Work Report in the org. On the package path it includes the manual steps a package can't do.

## Scope boundaries

- No Apex that demonstrates the sharing change, and no tests of it. That's run 2.
- No demo UI beyond the generator. That's run 3.
- No package creation, versioning or install testing. That's run 4. This run only keeps `force-app` packageable.
- No sharing rules, role hierarchy, teams or manual shares. Record ownership is the only thing that grants access.
- No permission set groups, Experience Cloud users or external sharing beyond setting the external default to Private.
- The CSV path works in scratch orgs only. The command that creates its user runs only against scratch orgs.

## Constraints

- **Profiles:** all Work Report access comes from permission sets, never from a profile.
- **Security setting:** the deployable setting changes only "Administrators Can Log in as Any User". It doesn't carry the scratch org's other security settings.
- **License limits:** Developer Edition and scratch orgs come with only a few user licences. Setup creates exactly one restricted user, on a Salesforce Platform seat, which leaves the last free Salesforce seat untouched.
- **Setup order:** on every data path, the admin has the admin permission set before any record is created, and the restricted user has their permission set before any record becomes theirs.
- **No hardcoded IDs:** the step that makes the restricted user the owner of records finds that user by a fixed value on their user record, never by record ID or by a username tied to one org.
- **Path parity:** the generator and the CSV load produce the same records and owners. Only the Status and Customer Feedback values differ.
- **Reruns:** a rerun deletes every Work Report in the org, including any that setup didn't create.

## Completion criteria

- [ ] After a source deploy and the documented scratch org steps, the Work Report org-wide default is Private for internal and external access.
- [ ] Logged in as the restricted user, a list of Work Reports shows exactly the records they own.
- [ ] Logged in as the restricted user, Customer Feedback is visible on their own records and can't be edited.
- [ ] Logged in as the restricted user, Status can be edited, and a record they create gets Status Draft.
- [ ] Logged in as an admin, all demo records are visible, and Customer Feedback can be edited.
- [ ] An admin can Log in as the restricted user without that user granting access first.
- [ ] Running the generator in an org with the metadata deployed and no demo data produces the restricted user with the permission set, and the same records and owners as the CSV path.
- [ ] After a second run of the generator or the CSV load, the org holds exactly the demo records.
- [ ] A second run of the generator or the user script leaves exactly one restricted user.
- [ ] The generator draws each Status and Customer Feedback value at random from the field's picklist values, and every picklist value can occur.
- [ ] The generator can't be run by the restricted user.
- [ ] Every component in `force-app` is a metadata type that unlocked packages support, and the custom profile and security setting are outside it.

## Decisions & rationale

- **Decision:** Everything that an unlocked package supports goes in `force-app`. The custom profile and the security setting go in a separate directory that is deployed but never packaged.
  - **Alternatives:** keep this run's metadata unpackaged and sort out packaging in run 4.
  - **Why:** the input specified distribution as an unlocked package. Keeping `force-app` packageable now means run 4 doesn't have to move or rework what this run builds.
  - **Origin:** User
- **Decision:** One custom object, Work Report, with Report Date, Status, Description, Notes and Customer Feedback.
  - **Alternatives:** a standard object such as Account.
  - **Why:** the input specified it.
  - **Origin:** User
- **Decision:** Customer Feedback is the field with restricted field-level security. The restricted user can read it but not edit it; admins can edit it. Status stays editable by both.
  - **Alternatives:** make Status read-only for the restricted user; hide a field from them entirely.
  - **Why:** the input specified it. Feedback comes from someone other than the report's author, so the author seeing but not changing it fits the story.
  - **Origin:** User
- **Decision:** Scratch orgs load data from a CSV file. Other orgs, including package installs, use an Apex class and an LWC that an admin runs. The generator reads the same CSV from a static resource.
  - **Alternatives:** one mechanism for both paths; or demo records written into the generator's code.
  - **Why:** the input specified it. An unlocked package can't carry records, but it can carry a static resource, so one file defines the demo data on both paths.
  - **Origin:** User
- **Decision:** The generator gives each record a random Status and Customer Feedback. The CSV load on the scratch org path uses the fixed values in the file.
  - **Alternatives:** fixed values on both paths; random values on both paths.
  - **Why:** the input specified it.
  - **Origin:** User
- **Decision:** When the generator creates the restricted user, it gives them the custom profile if it's in the org, and Standard Platform User if it isn't.
  - **Alternatives:** always use Standard Platform User; or make the admin clone a profile by hand before running the generator.
  - **Why:** a package install can't bring the custom profile, but an org with a source deploy has it. Falling back to Standard Platform User keeps the same licence. Since all access comes from the permission set, the user sees the same records either way. Standard profiles have no field access to custom fields by default.
  - **Origin:** speccy, user-agreed
- **Decision:** A rerun of the generator or the CSV load deletes every Work Report in the org, then loads the demo set again.
  - **Alternatives:** an upsert keyed on an extra external ID field, which updates the demo records and leaves any others alone.
  - **Why:** it's simpler and needs no fifth field. It also returns the org to exactly the demo set, which is what a reset of a demo object should do.
  - **Origin:** User
- **Decision:** Every data path creates all demo records as the admin, then changes the owner of three of them to the restricted user. The CSV carries no owner.
  - **Alternatives:** an owner column in the CSV, keyed on a field of the user record.
  - **Why:** the creator owns a record by default, so no record needs an owner value at creation.
  - **Origin:** User
- **Decision:** Ownership is the only source of access. There are no sharing rules, roles or manual shares.
  - **Alternatives:** add a manually shared record so the demo shows a third case: visible but not owned.
  - **Why:** owned versus not owned is enough to show the sharing change. Each extra access path is something runs 2 and 3 would also have to explain.
  - **Origin:** speccy, user-agreed

## Assumptions

- The setup creates six demo records: three owned by the restricted user and three owned by the admin who runs setup.
- The admin who runs setup owns the admin records. No second admin user is created.
- The demo is explored by an admin using Log in as on the restricted user, so that user needs no password.
- On the package path, turning on Log in as is a manual Setup step in the README.
- A new Developer Edition has a free Salesforce Platform seat. This scratch org has three, but no official source gives the count for a signed-up Developer Edition.
- The generator lives on a page that only admins can reach. The page type is a plan choice.

## Open questions

Run 4 settles both of these by installing the package. They can't be tested here without creating a package version.

- **Does installing the package set the Work Report org-wide default to Private?** The docs confirm the object is packageable but don't say which default it gets on install. If it doesn't, the package path needs a manual Setup step.
- **Does the Status picklist keep its Draft default after a package install?** Nothing suggests the default is lost, but no source confirms it's kept.
