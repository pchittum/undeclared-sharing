# Decision log: Org setup for the omitted-sharing demo

## What the run started from

The brief, given on 30 December 2026, describes a whole project. It demonstrates how Apex classes with omitted sharing behave at API 66.0 and earlier compared with API 67.0. It needs a private custom object, a restricted user with a custom profile and permission set, owned and unowned demo records, two sets of Apex classes with tests, a React UI, and distribution as an unlocked package.

speccy suggested splitting this into runs. The user split it into four: org setup, demo Apex and tests, UI, and packaging. **This run covers org setup only.**

The user then gave the setup details:

- the object name, Work Report, and its four fields
- Status as the field with restricted field-level security
- CSV files for source deploys, and an Apex and LWC data generator for package installs
