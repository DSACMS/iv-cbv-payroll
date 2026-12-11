import { describe, beforeEach, it, expect } from "vitest"
import HelpController from "@js/controllers/help"
import { trackUserAction } from "@js/utilities/api"

describe("HelpController", () => {
  beforeEach(() => {
    document.body.innerHTML = `
      <div id="help-modal" data-controller="help" data-help-url="/help"></div>
      <div id="ce-help-modal" data-controller="help" data-help-url="/activities/help"></div>
      <turbo-frame id="help_modal_content"></turbo-frame>
      <turbo-frame id="ce_help_modal_content"></turbo-frame>
      <a href="#help-modal" data-source="nav">Help</a>
      <a href="#ce-help-modal" data-source="nav" data-variant="ce" data-frame-id="ce_help_modal_content">Help</a>
    `

    window.Stimulus.register("help", HelpController)
  })

  it("tracks the income variant by default and resets its own turbo frame", () => {
    const incomeFrame = document.querySelector("#help_modal_content")
    incomeFrame.src = "/help/some-topic"

    document.querySelector('a[href="#help-modal"]').click()

    expect(trackUserAction).toHaveBeenCalledWith("ApplicantOpenedHelpModal", {
      source: "nav",
      variant: "income",
    })
    expect(incomeFrame.src).toBe("/help")
  })

  it("tracks the ce variant and resets only its own turbo frame", () => {
    const incomeFrame = document.querySelector("#help_modal_content")
    const ceFrame = document.querySelector("#ce_help_modal_content")
    incomeFrame.src = "/should-not-change"
    ceFrame.src = "/activities/help/some-topic"

    document.querySelector('a[href="#ce-help-modal"]').click()

    expect(trackUserAction).toHaveBeenCalledWith("ApplicantOpenedHelpModal", {
      source: "nav",
      variant: "ce",
    })
    expect(incomeFrame.src).toBe("/should-not-change")
    expect(ceFrame.src).toBe("/activities/help")
  })

  it("ignores clicks on unrelated links", () => {
    document.body.insertAdjacentHTML("beforeend", "<a href=\"/elsewhere\">Elsewhere</a>")
    document.querySelector('a[href="/elsewhere"]').click()

    expect(trackUserAction).not.toHaveBeenCalled()
  })
})
