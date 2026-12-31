# Undeclared Sharing Demo Org

## What this is

An org for demonstrating how Apex classes that omit a sharing declaration behave from API 67.0. It contains:

- A Private `Work_Report__c` object ("Work Report").
- A restricted user, "Demo Restricted", on the Standard Platform User profile with the Work Report User permission set.
- Six demo records. WR-001 to WR-003 are owned by the restricted user. WR-004 to WR-006 are owned by the admin who runs setup.

## Warning: setup deletes every Work Report

Rerunning setup on either path **deletes every Work Report in the org**, then reloads the demo set. Don't run it in an org that holds Work Reports you want to keep.

## Scratch org path

Run these commands in order.

1. Optional, for a new org. The definition file turns on "Administrators Can Log in as Any User".

   ```bash
   sf org create scratch --definition-file config/project-scratch-def.json --alias undeclared-sharing --set-default --target-dev-hub blixtar
   ```

2. Deploy `force-app` and the `unpackaged` Log in as setting.

   ```bash
   sf project deploy start --wait 10
   ```

3. Assign the permission sets and create the restricted user. If the user is inactive, setup stops and asks the admin to reactivate them. This is a separate transaction from the records.

   ```bash
   sf apex run --file scripts/apex/setup-users.apex
   ```

4. Delete any existing Work Reports.

   ```bash
   sf apex run --file scripts/apex/delete-work-reports.apex
   ```

5. Load the six demo records. They use the fixed Status and Customer Feedback values in the CSV, and you (the admin) own them.

   ```bash
   sf data import bulk --sobject Work_Report__c --file force-app/main/default/staticresources/WorkReportDemoData.csv --wait 10
   ```

6. Give WR-001 to WR-003 to the restricted user.

   ```bash
   sf apex run --file scripts/apex/hand-over-work-reports.apex
   ```

Then open the org with `sf org open`, go to Setup > Users, find "Demo Restricted" and click Login. Open the Work Reports tab with the All list view. The restricted user sees only their three records.

The order matters. The permission sets must be assigned before any record is created or handed over. Setup-object DML (users, permission set assignments) and record DML can't share a transaction, so they run as separate steps.

## Package or other org path

Use this path in a Developer Edition org or any org where the package is installed. A package can't do these steps, so do them by hand.

1. Go to Setup > Login Access Policies and turn on "Administrators Can Log in as Any User". Alternatively, deploy the `unpackaged` folder with `sf project deploy start --source-dir unpackaged`.
2. Assign the **Work Report Admin** permission set to yourself (Setup > Permission Sets). It makes the Work Report Demo Setup tab and its Apex class visible.
3. Go to Setup > Sharing Settings and check that Work Report's default internal and external access is Private. Set it if it isn't.
4. Open the **Work Report Demo Setup** tab from the App Launcher and click **Set up demo data**. It does the following:
   - Assigns the admin permission set (already done in step 2).
   - Creates the restricted user if missing, with Work Report User. If the user is inactive, setup stops and asks the admin to reactivate them.
   - Deletes every Work Report.
   - Loads the six records from the `WorkReportDemoData` static resource.
   - Hands WR-001 to WR-003 to the restricted user.

The org needs a free Salesforce Platform user licence for the restricted user that setup creates. If there isn't one, the generator shows a licence error. If the restricted user is inactive, setup stops and an admin must reactivate them in Setup > Users first.

Then go to Setup > Users, find "Demo Restricted" and click Login.

## What the restricted user can do

- Sees only the Work Reports they own.
- Can edit Status.
- Can read, but not edit, Customer Feedback.
- Gets a default Status of Draft on new records.

The admin sees and edits every Work Report.

## Development

See [AGENTS.md](AGENTS.md) for setup (`npm install`, `npx skills install`) and the verification commands.
