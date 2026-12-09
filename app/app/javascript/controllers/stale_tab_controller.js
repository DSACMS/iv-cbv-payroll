import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "emmyActiveFlowId"

export default class extends Controller {
  static values = { flowId: String, staleTabPath: String }

  connect() {
    if (!this.flowIdValue) return

    this.checkAndSync()
    window.addEventListener("storage", this.handleStorage)
    document.addEventListener("turbo:submit-start", this.attachExpectedFlowHeader)
  }

  disconnect() {
    window.removeEventListener("storage", this.handleStorage)
    document.removeEventListener("turbo:submit-start", this.attachExpectedFlowHeader)
  }

  // Fires in *other* tabs whenever any tab writes to localStorage. Lets a
  // tab detect it's gone stale immediately, without waiting for it to submit or reload
  handleStorage = (event) => {
    if (event.key === STORAGE_KEY) this.checkAndSync()
  }

  checkAndSync() {
    const activeFlowId = localStorage.getItem(STORAGE_KEY)

    if (activeFlowId && activeFlowId !== this.flowIdValue) {
      Turbo.visit(this.staleTabPathValue)
      return
    }

    // Only write once this tab is confirmed not stale, otherwise a stale
    // tab's own subsequent page loads would overwrite the active flow ID
    // back to the wrong (old) value before the redirect above can run.
    localStorage.setItem(STORAGE_KEY, this.flowIdValue)
  }

  // Defense in depth for a submission that races the redirect above (or
  // happens before this controller's connect() runs): stamp every Turbo
  // form submission with the flow id this page was rendered for, so the
  // server can refuse to act on a request from an already-superseded tab
  // even if the client-side check above didn't catch it in time.
  attachExpectedFlowHeader = (event) => {
    event.detail.formSubmission.fetchRequest.headers["X-Expected-Flow-Id"] = this.flowIdValue
  }
}
