import { createElement } from "lwc";
import WorkReportDemoSetup from "c/workReportDemoSetup";
import setUpUsers from "@salesforce/apex/WorkReportDemoSetup.setUpUsers";
import loadDemoRecords from "@salesforce/apex/WorkReportDemoSetup.loadDemoRecords";

jest.mock(
  "@salesforce/apex/WorkReportDemoSetup.setUpUsers",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/WorkReportDemoSetup.loadDemoRecords",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const flushPromises = () =>
  new Promise(jest.requireActual("timers").setImmediate);

describe("c-work-report-demo-setup", () => {
  let element;

  beforeEach(() => {
    element = createElement("c-work-report-demo-setup", {
      is: WorkReportDemoSetup
    });
    document.body.appendChild(element);
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.resetAllMocks();
  });

  const query = (id) => element.shadowRoot.querySelector(`[data-id="${id}"]`);
  const clickRun = () => query("run").click();

  it("does not call loadDemoRecords until setUpUsers has resolved", async () => {
    let resolveUsers;
    setUpUsers.mockReturnValue(
      new Promise((resolve) => {
        resolveUsers = resolve;
      })
    );
    loadDemoRecords.mockResolvedValue(6);

    clickRun();
    await flushPromises();
    expect(setUpUsers).toHaveBeenCalledTimes(1);
    expect(loadDemoRecords).not.toHaveBeenCalled();

    resolveUsers();
    await flushPromises();
    expect(loadDemoRecords).toHaveBeenCalledTimes(1);
  });

  it("shows the returned count on success", async () => {
    setUpUsers.mockResolvedValue();
    loadDemoRecords.mockResolvedValue(6);

    clickRun();
    await flushPromises();

    expect(query("success").textContent).toContain("6");
    expect(query("error")).toBeNull();
  });

  it("shows the error and skips loadDemoRecords when setUpUsers rejects", async () => {
    setUpUsers.mockRejectedValue({ body: { message: "boom" } });

    clickRun();
    await flushPromises();

    expect(query("error").textContent).toContain("boom");
    expect(query("success")).toBeNull();
    expect(loadDemoRecords).not.toHaveBeenCalled();
  });

  it("shows the error when loadDemoRecords rejects", async () => {
    setUpUsers.mockResolvedValue();
    loadDemoRecords.mockRejectedValue({ body: { message: "load failed" } });

    clickRun();
    await flushPromises();

    expect(query("error").textContent).toContain("load failed");
    expect(query("success")).toBeNull();
  });
});
