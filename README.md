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

## Human Commentary

One of my goals in 2027 is to catch up on agentic SW development. It has become the norm. I need to have the first hand experience to be able to discuss it with a personal POV. These notes are my first take. -PC

### Notes After First Task on 31 December

This is my first concerted effort to create a project from start to finish primarily letting an AI coding agent do the work. I'm using Claude Code, but with the `speccy` skill from Aidan Haring via Aquiva Labs.

On a purely emotional level, it's just not as fun to dictate requirements/thoughts/ideas to a capable AI agent and have it do the work. So on that count, I'd call this a less than inspiring experience.

On the other hand, using a skill like `speccy` which is well constructed and creates opportunities to reflect on what's being proposed, understand what the consequences of that _may be_ (more on that later) allowed me to consider aspects of the build that I might not have on my own in isolation. For instance, the org setting that enables the scratch org to set the `enableAdminLoginAsAnyUser` setting. I'm not sure I would have thought of that straight away, but it is a helpful addition in a case where I want to demo how different users with different permissions and sharing will experience the features being built. So well done, and that is a very positive mark for the process. Probably more a positive that using the spec-based skill influenced than purely Claude Code. But still, it demonstrates how agent-based development can be successful and improve the outcome above the developer alone...or at least this developer.

But there are some things I found that still give me pause.

1. Effective communication. There were terminology and phrases that the process adopted that assumed I knew what it was talking about, which, in the end, it turns out I didn't.
1. Missing very basic feature choices that impacted the build.
1. An affinity for complexity and overengineering.

On _Effective Communication_ there is a part of the data setup where records are created and then assigned to a permission-restricted user. The agent came to call this the "hand-off" process. That was a phrase it came up with and then adopted, but I was puzzled and took a while to understand which "hand-off" it was talking about when we were just talking about creating some data. There were other instances like this as well. I'm not sure if the agent didn't bother to take the time to introduce me to the terminology it was adopting or if I just missed it in the wall of text that the output and spec plans end up being. But cognitive fatigue was very real for me, especially being someone for whom taking in information through _reading_ is not the most efficient channel. Pictures, hands on, listening, verbal discussion are all much better mechanisms for my brain. But reading? Ugh. I can do it. It's just I read slowly, and often need to re-read things several times for it to sink in.

On _Basic Feature Choices_ just one instance of this that I've noticed so far, but wonder where else I will find this. This was partly me not thinking, but I asked for a `Description` text field and a `Comments` long text field. And then there's the standard `Name` field. In my (contrived) use case, the standard `Name` field would have sufficed for a description. Alternatively, having stipulated a `Description` field, the agent made the choice to auto-populate the `Name` with the values "WR-001", "WR-002", etc. But it did this hard coded in the demo data CSV file. I don't recall reading the in the spec (again, see above about Peter taking in information through reading) but had I seen this was the intent, I would have made it clear that in this instance `Name` should have been set to use _auto number_ instead of having it just be a plain editable text `Name` field. This was _so obvious to me in an instant_. But missed by the agent context. Like I say, I raise my hand in not thinking this through, but if I'd been building it, I would have known immediatly and made adjustments. There's probably something I can do to provid Claude with this very basic Salesforce implementation context. I'll have to look into that. One further item I noticed in the loading of data is the complexity of parsing the CSV. I think using DataWeave here might improve the readability/comlexity of the code. Does that even matter? And finally, no App metadata was created, so getting to the functionality is a bit roundabout for now.

On _Overengineering_, this may be my own sensibility and being out of sync with what most coding models thing "good" looks like. My task is most often to build _good_ code that is _easy to explain_. This is always a compromise. Being in developer relations often requires building something that is just off from fully production deployable. When the goal is to be able to look at the code and explain to your audience what it is doing and why, sometimes the most well crafted DRY code is less useful. So it needs to be clean code, but there are times in demos where you might have chosen to break out a code block into a new method, but you don't because it makes the code more difficult to explain. Same goes for the level and detail in error and exception handling. This is a bit of a judgement call, but gauging the finished result of step 1 of my project where it is just generating sample data, it's pretty complex. Maybe that's a good thing, though. I'm going to go with it for now.
