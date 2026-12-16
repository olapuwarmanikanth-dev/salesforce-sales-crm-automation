import { LightningElement } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import searchLeads from "@salesforce/apex/SalesWorkspaceController.searchLeads";
import searchOpportunities from "@salesforce/apex/SalesWorkspaceController.searchOpportunities";
import getFilterOptions from "@salesforce/apex/SalesWorkspaceController.getFilterOptions";
import convertLead from "@salesforce/apex/SalesWorkspaceController.convertLead";
import { reduceErrors } from "c/ldsUtils";

export const PAGE_SIZE = 20;
export const DEBOUNCE_MS = 300;

const STATUS_CLASS = {
  New: "slds-badge",
  Working: "slds-badge slds-theme_info",
  Qualified: "slds-badge slds-theme_success",
  Disqualified: "slds-badge slds-theme_error"
};

export default class SalesWorkspace extends NavigationMixin(LightningElement) {
  activeTab = "leads";
  searchTerm = "";
  leadStatus = "";
  stage = "";
  mineOnly = false;
  includeClosed = false;
  offset = 0;
  total = 0;
  records = [];
  isLoading = false;
  error;
  selectedId;
  statusOptions = [{ label: "All statuses", value: "" }];
  stageOptions = [{ label: "All stages", value: "" }];
  convertingId;

  requestSeq = 0;
  searchTimer;

  connectedCallback() {
    this.loadOptions();
    this.load();
  }

  disconnectedCallback() {
    clearTimeout(this.searchTimer);
  }

  get isLeads() {
    return this.activeTab === "leads";
  }

  get isOpportunities() {
    return !this.isLeads;
  }

  get searchPlaceholder() {
    return this.isLeads
      ? "Name, company or email"
      : "Opportunity or account name";
  }

  get hasRecords() {
    return this.records.length > 0;
  }

  get isEmpty() {
    return !this.isLoading && !this.error && this.records.length === 0;
  }

  get rangeLabel() {
    if (this.total === 0) {
      return "No records";
    }
    return `${this.offset + 1}–${this.offset + this.records.length} of ${this.total}`;
  }

  get previousDisabled() {
    return this.isLoading || this.offset === 0;
  }

  get nextDisabled() {
    return this.isLoading || this.offset + PAGE_SIZE >= this.total;
  }

  get selectedObjectApiName() {
    return this.isLeads ? "Lead" : "Opportunity";
  }

  get detailFields() {
    return this.isLeads
      ? [
          "Company",
          "Email",
          "LeadSource",
          "Industry",
          "Budget_Range__c",
          "Need__c",
          "Routing_Rule__c"
        ]
      : [
          "AccountId",
          "StageName",
          "Amount",
          "CloseDate",
          "NextStep",
          "Next_Step_Due__c",
          "Customer_Need__c"
        ];
  }

  async loadOptions() {
    try {
      const options = await getFilterOptions();
      this.statusOptions = [
        { label: "All statuses", value: "" },
        ...options.qualificationStatuses.map((v) => ({ label: v, value: v }))
      ];
      this.stageOptions = [
        { label: "All stages", value: "" },
        ...options.stages.map((v) => ({ label: v, value: v }))
      ];
    } catch (e) {
      this.error = reduceErrors(e).join(", ");
    }
  }

  async load() {
    const seq = ++this.requestSeq;
    this.isLoading = true;
    this.error = undefined;
    try {
      const page = this.isLeads
        ? await searchLeads({
            searchTerm: this.searchTerm,
            status: this.leadStatus,
            mineOnly: this.mineOnly,
            pageSize: PAGE_SIZE,
            pageOffset: this.offset
          })
        : await searchOpportunities({
            searchTerm: this.searchTerm,
            stage: this.stage,
            mineOnly: this.mineOnly,
            includeClosed: this.includeClosed,
            pageSize: PAGE_SIZE,
            pageOffset: this.offset
          });
      if (seq !== this.requestSeq) {
        return; // a newer search has started; drop this stale result
      }
      this.records = page.records.map((r) => this.decorate(r));
      this.total = page.total;
    } catch (e) {
      if (seq === this.requestSeq) {
        this.records = [];
        this.total = 0;
        this.error = reduceErrors(e).join(", ");
      }
    } finally {
      if (seq === this.requestSeq) {
        this.isLoading = false;
      }
    }
  }

  decorate(row) {
    if (this.isLeads) {
      return {
        ...row,
        badgeClass: STATUS_CLASS[row.qualificationStatus] || "slds-badge",
        canConvert: row.qualificationStatus === "Qualified",
        convertLabel: `Convert ${row.company}`,
        viewLabel: `Open ${row.name}`,
        detailsLabel: `Show details of ${row.name}`
      };
    }
    return {
      ...row,
      badgeClass: row.isOverdue ? "slds-badge slds-theme_error" : "slds-badge",
      badgeText: row.isOverdue
        ? "Overdue"
        : row.isClosed
          ? "Closed"
          : "On track",
      viewLabel: `Open ${row.name}`,
      detailsLabel: `Show details of ${row.name}`
    };
  }

  resetAndLoad() {
    this.offset = 0;
    this.selectedId = undefined;
    this.load();
  }

  handleTabActive(event) {
    const tab = event.target.value;
    if (tab === this.activeTab) {
      return;
    }
    this.activeTab = tab;
    this.records = [];
    this.resetAndLoad();
  }

  handleSearch(event) {
    this.searchTerm = event.target.value;
    clearTimeout(this.searchTimer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.searchTimer = setTimeout(() => this.resetAndLoad(), DEBOUNCE_MS);
  }

  handleStatus(event) {
    this.leadStatus = event.detail.value;
    this.resetAndLoad();
  }

  handleStage(event) {
    this.stage = event.detail.value;
    this.resetAndLoad();
  }

  handleMine(event) {
    this.mineOnly = event.target.checked;
    this.resetAndLoad();
  }

  handleIncludeClosed(event) {
    this.includeClosed = event.target.checked;
    this.resetAndLoad();
  }

  handlePrevious() {
    this.offset = Math.max(0, this.offset - PAGE_SIZE);
    this.load();
  }

  handleNext() {
    this.offset += PAGE_SIZE;
    this.load();
  }

  handleSelect(event) {
    this.selectedId = event.target.dataset.id;
  }

  handleView(event) {
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: {
        recordId: event.target.dataset.id,
        objectApiName: this.selectedObjectApiName,
        actionName: "view"
      }
    });
  }

  async handleConvert(event) {
    const leadId = event.target.dataset.id;
    this.convertingId = leadId;
    try {
      const result = await convertLead({ leadId });
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Lead converted",
          message: result.linkedExistingAccount
            ? "Linked to the existing account; an opportunity was created."
            : "Account, contact and opportunity were created.",
          variant: "success"
        })
      );
      this[NavigationMixin.Navigate]({
        type: "standard__recordPage",
        attributes: {
          recordId: result.opportunityId,
          objectApiName: "Opportunity",
          actionName: "view"
        }
      });
      this.load();
    } catch (e) {
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Conversion failed",
          message: reduceErrors(e).join(", "),
          variant: "error"
        })
      );
    } finally {
      this.convertingId = undefined;
    }
  }

  handleRetry() {
    this.load();
  }
}
