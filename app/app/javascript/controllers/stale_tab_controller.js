import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "emmyActiveFlowId"
const CHANNEL_NAME = "emmy-stale-tab"

export default class extends Controller {
  static values = { flowId: String, staleTabPath: String, forceSync: Boolean, clear: Boolean }

  connect() {
    if (this.clearValue) localStorage.removeItem(STORAGE_KEY)

    if (!this.flowIdValue) return

    this.channel = new BroadcastChannel(CHANNEL_NAME)
    this.channel.addEventListener("message", this.handleBroadcast)
    document.addEventListener("turbo:submit-start", this.attachExpectedFlowHeader)

    if (this.forceSyncValue) {
      this.syncActive()
    } else {
      this.checkAndSync()
    }
  }

  disconnect() {
    this.channel?.close()
    document.removeEventListener("turbo:submit-start", this.attachExpectedFlowHeader)
  }

  // Fires in *other* tabs the instant any tab announces a new active flow. Lets a
  // tab detect it's gone stale immediately, without waiting for it to submit or reload
  handleBroadcast = (event) => {
    if (event.data !== this.flowIdValue) Turbo.visit(this.staleTabPathValue)
  }

  checkAndSync() {
    const activeFlowId = localStorage.getItem(STORAGE_KEY)

    if (activeFlowId && activeFlowId !== this.flowIdValue) {
      Turbo.visit(this.staleTabPathValue)
      return
    }

    this.syncActive()
  }

  syncActive() {
    localStorage.setItem(STORAGE_KEY, this.flowIdValue)
    this.channel?.postMessage(this.flowIdValue)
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
