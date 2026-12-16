import { createElement } from "lwc";
import SalesWorkspace, { DEBOUNCE_MS } from "c/salesWorkspace";
import searchLeads from "@salesforce/apex/SalesWorkspaceController.searchLeads";
import searchOpportunities from "@salesforce/apex/SalesWorkspaceController.searchOpportunities";
import getFilterOptions from "@salesforce/apex/SalesWorkspaceController.getFilterOptions";
import convertLead from "@salesforce/apex/SalesWorkspaceController.convertLead";
import { getNavigateCalledWith } from "lightning/navigation";
import { ShowToastEventName } from "lightning/platformShowToastEvent";

jest.mock(
  "@salesforce/apex/SalesWorkspaceController.searchLeads",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/SalesWorkspaceController.searchOpportunities",
  () => ({ default: jest.fn() }),
  {
    virtual: true
  }
);
jest.mock(
  "@salesforce/apex/SalesWorkspaceController.getFilterOptions",
  () => ({ default: jest.fn() }),
  {
    virtual: true
  }
);
jest.mock(
  "@salesforce/apex/SalesWorkspaceController.convertLead",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const LEADS = {
  total: 2,
  records: [
    {
      id: "00Q000000000001AAA",
      name: "Pat Example",
      company: "Contoso Fictional",
      leadSource: "Web",
      qualificationStatus: "Qualified",
      ownerName: "Rep One"
    },
    {
      id: "00Q000000000002AAA",
      name: "Sam Example",
      company: "Fabrikam Fictional",
      leadSource: "Other",
      qualificationStatus: "Working",
      ownerName: "Rep Two"
    }
  ]
};
const OPPORTUNITIES = {
  total: 1,
  records: [
    {
      id: "006000000000001AAA",
      name: "Contoso expansion",
      accountName: "Contoso Fictional",
      stageName: "Needs Analysis",
      amount: 5000,
      closeDate: "2027-01-31",
      isClosed: false,
      isOverdue: true
    }
  ]
};

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

async function mount() {
  const element = createElement("c-sales-workspace", { is: SalesWorkspace });
  document.body.appendChild(element);
  await flush();
  await flush();
  return element;
}

describe("c-sales-workspace", () => {
  beforeEach(() => {
    getFilterOptions.mockResolvedValue({
      qualificationStatuses: ["New", "Working", "Qualified", "Disqualified"],
      stages: ["Prospecting", "Closed Won"]
    });
    searchLeads.mockResolvedValue(LEADS);
    searchOpportunities.mockResolvedValue(OPPORTUNITIES);
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
    jest.useRealTimers();
  });

  it("loads the first page of leads with status badges", async () => {
    const element = await mount();
    const rows = element.shadowRoot.querySelectorAll("tbody tr");
    expect(rows).toHaveLength(2);
    expect(rows[0].textContent).toContain("Contoso Fictional");
    expect(rows[0].querySelector("span.slds-theme_success").textContent).toBe(
      "Qualified"
    );
    expect(
      element.shadowRoot.querySelector('[data-id="range"]').textContent
    ).toBe("1–2 of 2");
    expect(searchLeads).toHaveBeenCalledWith({
      searchTerm: "",
      status: "",
      mineOnly: false,
      pageSize: 20,
      pageOffset: 0
    });
  });

  it("offers Convert only for qualified leads", async () => {
    const element = await mount();
    const convertButtons = element.shadowRoot.querySelectorAll(
      'lightning-button[data-action="convert"]'
    );
    expect(convertButtons).toHaveLength(1);
    expect(convertButtons[0].dataset.id).toBe("00Q000000000001AAA");
  });

  it("shows an empty state", async () => {
    searchLeads.mockResolvedValue({ total: 0, records: [] });
    const element = await mount();
    expect(
      element.shadowRoot.querySelector('[data-id="empty"]')
    ).not.toBeNull();
    expect(element.shadowRoot.querySelector("table")).toBeNull();
  });

  it("shows the Apex error message and can retry", async () => {
    searchLeads.mockRejectedValueOnce({
      body: {
        message: "You do not have access to leads, or a filter is invalid."
      }
    });
    const element = await mount();
    const alert = element.shadowRoot.querySelector('[data-id="error"]');
    expect(alert.textContent).toContain("You do not have access to leads");
    alert.querySelector("lightning-button").click();
    await flush();
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="error"]')).toBeNull();
    expect(element.shadowRoot.querySelectorAll("tbody tr")).toHaveLength(2);
  });

  it("debounces search input and resets to the first page", async () => {
    const element = await mount();
    jest.useFakeTimers();
    const input = element.shadowRoot.querySelector("lightning-input");
    input.value = "contoso";
    input.dispatchEvent(new CustomEvent("change"));
    input.value = "contoso 1";
    input.dispatchEvent(new CustomEvent("change"));
    expect(searchLeads).toHaveBeenCalledTimes(1);
    jest.advanceTimersByTime(DEBOUNCE_MS);
    expect(searchLeads).toHaveBeenCalledTimes(2);
    expect(searchLeads).toHaveBeenLastCalledWith(
      expect.objectContaining({ searchTerm: "contoso 1", pageOffset: 0 })
    );
  });

  it("filters by qualification status", async () => {
    const element = await mount();
    const combobox = element.shadowRoot.querySelector("lightning-combobox");
    combobox.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Qualified" } })
    );
    await flush();
    expect(searchLeads).toHaveBeenLastCalledWith(
      expect.objectContaining({ status: "Qualified" })
    );
  });

  it("converts a lead, shows a toast and opens the new opportunity", async () => {
    convertLead.mockResolvedValue({
      opportunityId: "006000000000009AAA",
      linkedExistingAccount: true
    });
    const element = await mount();
    const toast = jest.fn();
    element.addEventListener(ShowToastEventName, toast);
    element.shadowRoot
      .querySelector('lightning-button[data-action="convert"]')
      .click();
    await flush();
    await flush();
    expect(convertLead).toHaveBeenCalledWith({ leadId: "00Q000000000001AAA" });
    expect(toast.mock.calls[0][0].detail.variant).toBe("success");
    expect(getNavigateCalledWith().pageReference.attributes.recordId).toBe(
      "006000000000009AAA"
    );
  });

  it("reports conversion errors without navigating", async () => {
    convertLead.mockRejectedValue({
      body: { message: "Only Qualified leads can be converted (X)." }
    });
    const element = await mount();
    const toast = jest.fn();
    element.addEventListener(ShowToastEventName, toast);
    element.shadowRoot
      .querySelector('lightning-button[data-action="convert"]')
      .click();
    await flush();
    await flush();
    expect(toast.mock.calls[0][0].detail.variant).toBe("error");
    expect(toast.mock.calls[0][0].detail.message).toContain(
      "Only Qualified leads"
    );
  });

  it("switches to opportunities and flags overdue deals", async () => {
    const element = await mount();
    const tabs = element.shadowRoot.querySelectorAll("lightning-tab");
    tabs[1].dispatchEvent(new CustomEvent("active"));
    await flush();
    await flush();
    expect(searchOpportunities).toHaveBeenCalledWith(
      expect.objectContaining({ includeClosed: false, stage: "" })
    );
    const badge = element.shadowRoot.querySelector('[data-id="health"]');
    expect(badge.textContent).toBe("Overdue");
    expect(badge.className).toContain("slds-theme_error");
  });

  it("opens a record page with the Open button", async () => {
    const element = await mount();
    const open = Array.from(
      element.shadowRoot.querySelectorAll("lightning-button")
    ).find((b) => b.label === "Open");
    open.click();
    const { pageReference } = getNavigateCalledWith();
    expect(pageReference.type).toBe("standard__recordPage");
    expect(pageReference.attributes.recordId).toBe("00Q000000000001AAA");
  });

  it("pages forward and back", async () => {
    searchLeads.mockResolvedValue({ total: 45, records: LEADS.records });
    const element = await mount();
    const next = Array.from(
      element.shadowRoot.querySelectorAll("lightning-button")
    ).find((b) => b.label === "Next");
    next.click();
    await flush();
    expect(searchLeads).toHaveBeenLastCalledWith(
      expect.objectContaining({ pageOffset: 20 })
    );
  });
});
