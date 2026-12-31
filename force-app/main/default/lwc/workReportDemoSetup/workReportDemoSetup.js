import { LightningElement } from "lwc";
import setUpUsers from "@salesforce/apex/WorkReportDemoSetup.setUpUsers";
import loadDemoRecords from "@salesforce/apex/WorkReportDemoSetup.loadDemoRecords";

export default class WorkReportDemoSetup extends LightningElement {
  isRunning = false;
  successMessage;
  errorMessage;

  async handleRun() {
    this.successMessage = undefined;
    this.errorMessage = undefined;
    this.isRunning = true;
    try {
      // Two separate transactions: user/permission set DML cannot share one
      // with record DML, and the records need the permission sets assigned.
      await setUpUsers();
      const count = await loadDemoRecords();
      this.successMessage = `Demo setup complete: ${count} Work Reports created.`;
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isRunning = false;
    }
  }

  reduceError(error) {
    return (
      error?.body?.message ||
      error?.message ||
      "An unknown error occurred during demo setup."
    );
  }
}
