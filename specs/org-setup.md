# Specification: Org setup for the omitted-sharing demo

**Status**: Draft

## Goal

This spec sets up the org that the later omitted-sharing demo runs against. A class with omitted sharing is an Apex class that declares none of `with sharing`, `without sharing` or `inherited sharing`. Salesforce changed how those classes behave in API 67.0. The demo can only show that change if the org has records that a limited user can see and records they can't. This spec produces that org: a private Work Report object, a restricted user, and demo records split between that user and an admin. It's the first of four runs. The others are the demo Apex and its tests, the UI, and packaging.

Two decisions shape the rest:

- **Two ways to set up, one result.** A source deploy loads the demo records from CSV files. A package install creates them from a generator that an admin runs in the org. Both must produce the same records with the same owners.
- **Everything that can be packaged must be.** Part 4 builds an unlocked package from this metadata. Anything a package can't carry needs another way to get into the org.

## Deliverables

- **Work Report**, a custom object whose org-wide default (the baseline record access for users who don't own a record) is Private, for both internal and external users. Its fields:
  - Report Date (date)
  - Status (picklist: Draft, Revision, Approved; defaults to Draft)
  - Description (text)
  - Notes (long text)
- **A restricted user** with their own custom profile and a permission set. The permission set lets them read, create and edit Work Reports. They can read Status but can't edit it.
- **Demo records**, some owned by the restricted user and some owned by an admin. With no other sharing, the restricted user sees only their own.
- **CSV files** in version control holding the demo records, loaded into a scratch org by a documented step after a source deploy.
- **A data generator**, made of an Apex class and a Lightning Web Component. An admin runs it from the Salesforce UI after installing the package, and it creates the same demo records as the CSV files.
- **A setup guide** in the README covering both paths, from an empty org to a restricted user who sees only their own records.

## Scope boundaries

- No Apex that demonstrates the sharing change, and no tests of it. That's run 2.
- No demo UI beyond the generator. That's run 3.
- No package creation, versioning or install testing. That's run 4. This run only keeps the metadata packageable.
- No sharing rules, role hierarchy, teams or manual shares. Record ownership is the only thing that grants access.
- No permission set groups, Experience Cloud users or external sharing beyond setting the external default to Private.

## Constraints

- **Package directory:** everything in `force-app` must be a metadata type that unlocked packages support. Anything else lives in a separate directory that is never packaged.
- **License limits:** Developer Edition and scratch orgs come with only a few user licenses. Setup creates exactly one restricted user, and that user needs a license that allows custom objects.
- **No hardcoded IDs:** the CSV files, scripts and generator refer to the restricted user and the admin by something that holds in any org, not by record ID or by a username tied to one org.
- **Rerunning setup:** running the generator or the CSV load a second time leaves the same set of demo records. It doesn't create duplicates.

## Completion criteria

- [ ] In a fresh scratch org, the deploy and the documented data steps leave the Work Report org-wide default at Private for internal and external access.
- [ ] Logged in as the restricted user, a list of Work Reports shows exactly the records they own.
- [ ] Logged in as the restricted user, Status is visible on their own records and can't be edited. A record they create gets Status Draft.
- [ ] Logged in as an admin, all demo records are visible, and Status can be edited.
- [ ] Running the generator in an org with the metadata deployed and no demo records produces the same records, owners and field values as the CSV load.
- [ ] Running the generator or the CSV load a second time leaves the record count unchanged.
- [ ] The generator can't be run by the restricted user.
- [ ] Every component in `force-app` is a metadata type that unlocked packages support.
- [ ] Every check in `AGENTS.md` passes, including coverage of at least 75% for the generator's Apex.

## Decisions & rationale

- **Decision:** One custom object, Work Report, with four fields: Report Date, Status, Description and Notes.
  - **Alternatives:** a standard object such as Account.
  - **Why:** the input specified it. A custom object's org-wide default also ships with its definition, while a standard object's sharing settings are org configuration.
  - **Origin:** User
- **Decision:** Status is the field with restricted field-level security. It defaults to Draft, and the restricted user can read it but not edit it.
  - **Alternatives:** hide a field from the restricted user entirely.
  - **Why:** the input specified it. It also matches the story: the author drafts the report, and someone else changes its status.
  - **Origin:** User
- **Decision:** Source deploys load data from CSV files. Package installs create it with an Apex class and an LWC that an admin runs.
  - **Alternatives:** one mechanism for both paths.
  - **Why:** the input specified it. An unlocked package can't carry records, and CSV files can't be loaded by a package install.
  - **Origin:** User
- **Decision:** Ownership is the only source of access. There are no sharing rules, roles or manual shares.
  - **Alternatives:** add a manually shared record so the demo shows a third case: visible but not owned.
  - **Why:** owned versus not owned is enough to show the sharing change. Each extra access path is something runs 2 and 3 would also have to explain.
  - **Origin:** speccy, proposed

## Assumptions

- The setup creates six demo records: three owned by the restricted user and three owned by the admin who runs setup. They cover all three Status values.
- The admin who runs setup owns the admin records. No second admin user is created.
- The demo is explored by an admin using Log in as on the restricted user, so that user needs no password. Setup turns on Log in as wherever an org setting allows it.
- The permission set grants object and field access. The custom profile grants as little as its license allows.
- A custom tab for Work Report is part of the metadata, so both users can reach the records in the UI.
- The generator lives on a page that only admins can reach. The page type is a plan choice.

## Open questions

- **Can an unlocked package create a custom profile?** If not, the package path needs another way to give the restricted user a profile, or it gives that user a standard profile. This changes Deliverables.
- **Who creates the restricted user on each path?** A package can't contain users. On the source path a script could create the user. On the package path the generator may have to, which affects which profile that user can get.
- **Which licenses are free** in this scratch org and in a new Developer Edition, and does one of them allow custom objects?
