import { describe, beforeEach, afterEach, it, expect, vi } from "vitest"
import StaleTabController from "@js/controllers/stale_tab_controller"

const tick = () => new Promise((resolve) => setTimeout(resolve, 0))

describe("StaleTabController", () => {
  beforeEach(() => {
    localStorage.clear()
    vi.stubGlobal("Turbo", { visit: vi.fn() })
    window.Stimulus.register("stale-tab", StaleTabController)
  })

  afterEach(() => {
    localStorage.clear()
    document.body.removeAttribute("data-controller")
    document.body.removeAttribute("data-stale-tab-flow-id-value")
    document.body.removeAttribute("data-stale-tab-stale-tab-path-value")
    document.body.removeAttribute("data-stale-tab-force-sync-value")
  })

  // Setting attributes directly on the real <body> (rather than assigning
  // innerHTML containing a nested <body> tag, which jsdom silently drops)
  // mirrors how application.html.erb actually renders this controller.
  async function renderBody(flowId, { forceSync = false } = {}) {
    document.body.setAttribute("data-controller", "stale-tab")
    document.body.setAttribute("data-stale-tab-flow-id-value", flowId)
    document.body.setAttribute("data-stale-tab-stale-tab-path-value", "/activities/stale_tab")
    document.body.setAttribute("data-stale-tab-force-sync-value", forceSync)
    await tick()
  }

  it("marks itself as the active flow on load", async () => {
    await renderBody("123")

    expect(localStorage.getItem("emmyActiveFlowId")).toBe("123")
    expect(Turbo.visit).not.toHaveBeenCalled()
  })

  it("redirects when an older flow id was already in localStorage and forceSync is not set", async () => {
    localStorage.setItem("emmyActiveFlowId", "456")
    await renderBody("123")

    expect(Turbo.visit).toHaveBeenCalledWith("/activities/stale_tab")
  })

  it("does not redirect itself when forceSync is set, even if an older flow id was already in localStorage", async () => {
    localStorage.setItem("emmyActiveFlowId", "456")
    await renderBody("123", { forceSync: true })

    expect(Turbo.visit).not.toHaveBeenCalled()
    expect(localStorage.getItem("emmyActiveFlowId")).toBe("123")
  })

  it("redirects immediately when another tab broadcasts a different active flow id", async () => {
    await renderBody("123")

    const otherTabChannel = new BroadcastChannel("emmy-stale-tab")
    otherTabChannel.postMessage("456")

    await vi.waitFor(() => expect(Turbo.visit).toHaveBeenCalledWith("/activities/stale_tab"))
    otherTabChannel.close()
  })
})
