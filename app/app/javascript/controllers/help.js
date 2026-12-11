import { Controller } from "@hotwired/stimulus"
import { trackUserAction } from "../utilities/api"

export default class extends Controller {
  static targets = ["content"]

  handleClick = (event) => {
    const modalHash = `#${this.element.id}`
    if (event.target.href?.includes(modalHash)) {
      trackUserAction("ApplicantOpenedHelpModal", {
        source: event.target.dataset.source,
        variant: event.target.dataset.variant || "income"
      })
      // Income's modal swaps content via a turbo frame and needs its src
      // reset to the index each time it's reopened. The CE modal is static
      // and has no such frame, so skip this when there's nothing to reset.
      if (this.element.dataset.helpUrl) {
        const frameId = event.target.dataset.frameId || "help_modal_content"
        document.querySelector(`#${frameId}`).src = this.element.dataset.helpUrl
      }
    }
  }

  connect() {
    document.addEventListener("click", this.handleClick)
  }

  disconnect() {
    document.removeEventListener("click", this.handleClick)
  }
}
