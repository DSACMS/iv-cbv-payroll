import { describe, beforeEach, afterEach, it, expect, vi } from "vitest"
import StaleTabController from "@js/controllers/stale_tab_controller"

describe("StaleTabController", () => {
  beforeEach(() => {
    localStorage.clear()
    window.Turbo = { visit: vi.fn() }

    document.body.innerHTML = `
      <body data-controller="stale-tab"
            data-stale-tab-flow-id-value="123"
            data-stale-tab-stale-tab-path-value="/activities/stale_tab">
      </body>
    `

    window.Stimulus.register("stale-tab", StaleTabController)
  })

  afterEach(() => {
    localStorage.clear()
  })

  it("marks itself as the active flow when no other flow has claimed it", () => {
    expect(localStorage.getItem("emmyActiveFlowId")).toBe("123")
    expect(window.Turbo.visit).not.toHaveBeenCalled()
  })

  it("redirects when a different flow is already active", () => {
    localStorage.clear()
    localStorage.setItem("emmyActiveFlowId", "456")

    document.body.innerHTML = `
      <body data-controller="stale-tab"
            data-stale-tab-flow-id-value="123"
            data-stale-tab-stale-tab-path-value="/activities/stale_tab">
      </body>
    `

    expect(window.Turbo.visit).toHaveBeenCalledWith("/activities/stale_tab")
  })

  it("redirects immediately when another tab overrides the session via the storage event", () => {
    const event = new Event("storage")
    event.key = "emmyActiveFlowId"
    window.dispatchEvent(event)

    // No change yet, still matches
    expect(window.Turbo.visit).not.toHaveBeenCalled()

    localStorage.setItem("emmyActiveFlowId", "999")
    const overrideEvent = new Event("storage")
    overrideEvent.key = "emmyActiveFlowId"
    window.dispatchEvent(overrideEvent)

    expect(window.Turbo.visit).toHaveBeenCalledWith("/activities/stale_tab")
  })
})
