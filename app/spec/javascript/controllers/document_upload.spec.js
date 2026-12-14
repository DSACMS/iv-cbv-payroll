import { describe, beforeEach, afterEach, it, expect, vi } from "vitest"
import DocumentUploadController from "@js/controllers/document_upload_controller"
import fileChecksum from "@js/utilities/file_checksum"
import { trackUserAction } from "@js/utilities/api"

const CHECKSUM = "n4bQgYhMfWWaL+qgxVrQFaO/TxsrC4Is0V1sFbDwCgg="

vi.mock("@js/utilities/file_checksum", () => ({ default: vi.fn() }))

const MAX_FILE_SIZE = 40 * 1024 * 1024
const EMPTY = "That file is empty. Choose a different file."
const TOO_LARGE = "Each file must be smaller than 40 MB."
const UNSUPPORTED = "Select a PDF, PNG, JPEG, BMP, or TIFF file."
const FAILED = "We could not upload that file."
const MULTIPLE_FAILED = "We could not upload one or more files. Check the files and try again."
const SCAN_TIMED_OUT = "We could not confirm that this file passed a security check in time."
const REJECTED_MESSAGE =
  "We could not process that file. It may be encrypted, password protected, or in a format we do not support."
const SCANNING_STATUS = "Scanning for security threats..."

const setFiles = (input, files) =>
  Object.defineProperty(input, "files", { value: files, configurable: true })

const buildFile = (name, type, size) => {
  const file = new File(["x"], name, { type })
  Object.defineProperty(file, "size", { value: size })
  return file
}

const jsonResponse = (body, status = 200) => ({
  ok: status >= 200 && status < 300,
  status,
  headers: new Headers({ "Content-Type": "application/json" }),
  json: () => Promise.resolve(body),
  text: () => Promise.resolve(JSON.stringify(body)),
})

const s3Response = (status, code) => ({
  ok: status >= 200 && status < 300,
  status,
  headers: new Headers({ "Content-Type": "application/xml" }),
  json: () => Promise.reject(new Error("not json")),
  text: () => Promise.resolve(`<?xml version="1.0"?><Error><Code>${code}</Code></Error>`),
})

const presignedUploadFor = (filename, signedId) => ({
  filename,
  url: "https://bucket.s3.amazonaws.com",
  fields: { key: `key-for-${filename}`, policy: "signed-policy" },
  signed_id: signedId,
})

describe("DocumentUploadController", () => {
  let input

  const flush = () => new Promise((resolve) => setTimeout(resolve, 0))

  beforeEach(() => {
    document.body.innerHTML = `
      <form
        data-controller="document-upload"
        data-document-upload-presign-url-value="/activities/presigned_uploads"
        data-document-upload-max-file-size-value="${MAX_FILE_SIZE}"
        data-document-upload-allowed-types-value="application/pdf,image/png,image/jpeg,image/bmp,image/tiff"
        data-document-upload-error-empty-value="${EMPTY}"
        data-document-upload-error-too-large-value="${TOO_LARGE}"
        data-document-upload-error-unsupported-type-value="${UNSUPPORTED}"
        data-document-upload-error-upload-failed-value="${FAILED}"
        data-document-upload-error-multiple-files-value="${MULTIPLE_FAILED}"
      >
        <div hidden data-document-upload-target="signedIds"></div>
        <div class="document-uploads" hidden data-document-upload-target="listSection">
          <h2 data-document-upload-target="listHeading" data-heading-template="Uploaded documents (%{count})"></h2>
          <ul data-document-upload-target="list"></ul>
          <template data-document-upload-target="itemTemplate">
            <li><span class="document-uploads__filename"></span><button type="button" data-action="document-upload#remove">Remove file</button></li>
          </template>
        </div>
        <input type="file" multiple
               data-document-upload-target="input"
               data-action="change->document-upload#select">
        <div class="usa-error-message" hidden data-document-upload-target="error"></div>
        <p hidden data-document-upload-target="scanningStatus">${SCANNING_STATUS}</p>
        <input type="submit" id="upload-continue" value="Continue" data-document-upload-target="submit">
      </form>
    `

    fileChecksum.mockImplementation(() => Promise.resolve(CHECKSUM))

    window.Stimulus.register("document-upload", DocumentUploadController)
    input = document.querySelector("input[type=file]")
  })

  afterEach(() => {
    document.body.innerHTML = ""
  })

  const selectFiles = async (...files) => {
    setFiles(input, files)
    input.dispatchEvent(new Event("change", { bubbles: true }))
    await flush()
  }

  const errorText = () => document.querySelector("[data-document-upload-target=error]").textContent
  const signedIdValues = () =>
    Array.from(document.querySelectorAll("[data-document-upload-target=signedIds] input")).map(
      (node) => node.value
    )
  const listItems = () => document.querySelectorAll("[data-document-upload-target=list] li")
  const submitButton = () => document.querySelector("input[type=submit]")
  const scanningStatus = () =>
    document.querySelector("[data-document-upload-target=scanningStatus]")

  describe("empty upload confirmation", () => {
    let controller
    let event
    let openModal

    beforeEach(async () => {
      const form = document.querySelector("form")
      form.insertAdjacentHTML(
        "beforeend",
        `
        <button type="button" data-document-upload-target="emptyUploadTrigger" aria-controls="empty-modal"></button>
      `
      )
      document.body.insertAdjacentHTML("beforeend", '<div id="empty-modal"></div>')
      await flush()
      controller = window.Stimulus.getControllerForElementAndIdentifier(form, "document-upload")
      event = { preventDefault: vi.fn(), submitter: submitButton() }
      openModal = vi.spyOn(controller.emptyUploadTriggerTarget, "click")
    })

    it("opens confirmation for an empty upload and restores focus to Continue", () => {
      controller.confirmEmptyUpload(event)
      expect(event.preventDefault).toHaveBeenCalled()
      expect(openModal).toHaveBeenCalledOnce()
      expect(document.getElementById("empty-modal").dataset.opener).toBe("upload-continue")
    })

    it("allows the explicit confirmation submitter", () => {
      event.submitter = { dataset: { confirmWithoutUpload: "true" } }
      controller.confirmEmptyUpload(event)
      expect(event.preventDefault).not.toHaveBeenCalled()
      expect(openModal).not.toHaveBeenCalled()
    })

    it("does not prompt for a previously saved document", () => {
      controller.element.insertAdjacentHTML(
        "beforeend",
        '<input type="hidden" name="activity[document_uploads][]" value="saved-document">'
      )
      controller.confirmEmptyUpload(event)
      expect(event.preventDefault).not.toHaveBeenCalled()
    })

    it("does not prompt after a successful new upload", async () => {
      fetch
        .mockResolvedValueOnce(
          jsonResponse({ uploads: [presignedUploadFor("proof.pdf", "new-id")] })
        )
        .mockResolvedValueOnce({ ok: true, status: 204 })
      await selectFiles(buildFile("proof.pdf", "application/pdf", 1024))
      controller.confirmEmptyUpload(event)
      expect(event.preventDefault).not.toHaveBeenCalled()
    })

    it("prompts again after the new upload is removed", async () => {
      fetch
        .mockResolvedValueOnce(
          jsonResponse({ uploads: [presignedUploadFor("proof.pdf", "new-id")] })
        )
        .mockResolvedValueOnce({ ok: true, status: 204 })
      await selectFiles(buildFile("proof.pdf", "application/pdf", 1024))
      document.querySelector("[data-signed-id] button").click()
      controller.confirmEmptyUpload(event)
      expect(openModal).toHaveBeenCalledOnce()
    })

    it("still prompts after a rejected file", async () => {
      await selectFiles(buildFile("empty.pdf", "application/pdf", 0))
      controller.confirmEmptyUpload(event)
      expect(openModal).toHaveBeenCalledOnce()
    })

    it("blocks keyboard submission while a file is still uploading", async () => {
      let finishUpload
      fetch
        .mockResolvedValueOnce(
          jsonResponse({ uploads: [presignedUploadFor("proof.pdf", "new-id")] })
        )
        .mockImplementationOnce(
          () =>
            new Promise((resolve) => {
              finishUpload = resolve
            })
        )
      await selectFiles(buildFile("proof.pdf", "application/pdf", 1024))
      controller.confirmEmptyUpload(event)
      expect(event.preventDefault).toHaveBeenCalled()
      expect(openModal).not.toHaveBeenCalled()
      finishUpload({ ok: true, status: 204 })
      await flush()
    })

    it("keeps generic flows without a modal trigger unchanged", async () => {
      controller.emptyUploadTriggerTarget.remove()
      await flush()
      controller.confirmEmptyUpload(event)
      expect(event.preventDefault).not.toHaveBeenCalled()
    })
  })

  it("uploads a selected file to the bucket and records a signed ID", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    const [presignUrl] = fetch.mock.calls[0]
    const [uploadUrl, uploadOptions] = fetch.mock.calls[1]

    expect(presignUrl).toBe("/activities/presigned_uploads")
    expect(uploadUrl).toBe("https://bucket.s3.amazonaws.com")
    expect(uploadOptions.method).toBe("POST")
    expect(signedIdValues()).toEqual(["signed-id-1"])
    expect(listItems()).toHaveLength(1)
  })

  it("appends the file after every policy field", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    const body = fetch.mock.calls[1][1].body
    const names = Array.from(body.keys())

    expect(names).toEqual(["key", "policy", "file"])
  })

  it("blocks Continue until the upload finishes, so the form cannot submit without the signed ID", async () => {
    let submitDisabledDuringUpload = null
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockImplementationOnce(async () => {
        submitDisabledDuringUpload = submitButton().disabled
        return { ok: true, status: 204 }
      })

    expect(submitButton().disabled).toBe(false)

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(submitDisabledDuringUpload).toBe(true)
    expect(submitButton().disabled).toBe(false)
    expect(signedIdValues()).toEqual(["signed-id-1"])
  })

  it("keeps Continue disabled while the uploaded file's scan is still pending", async () => {
    expect(scanningStatus().hidden).toBe(true)

    const form = document.querySelector("form")
    form.dataset.documentUploadScanStatusPathValue =
      "/api/document_scan_statuses/SIGNED_ID_PLACEHOLDER"
    form.dataset.documentUploadScanPollIntervalValue = "10"
    form.dataset.documentUploadScanTimeoutValue = "5000"

    let resolveScanStatus
    const pendingScanStatus = new Promise((resolve) => {
      resolveScanStatus = resolve
    })

    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })
      .mockImplementationOnce(() => pendingScanStatus)

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(submitButton().disabled).toBe(true)
    expect(scanningStatus().hidden).toBe(false)
    expect(scanningStatus().textContent).toBe(SCANNING_STATUS)

    resolveScanStatus(jsonResponse({ status: "clean", error: null }))
    await flush()

    expect(submitButton().disabled).toBe(false)
    expect(scanningStatus().hidden).toBe(true)
  })

  it("re-enables Continue when the upload fails", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce(s3Response(403, "AccessDenied"))

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(submitButton().disabled).toBe(false)
    expect(errorText()).toBe(FAILED)
  })

  it("hashes one file at a time so a multi-file selection cannot exhaust memory", async () => {
    let concurrent = 0
    let peak = 0
    fileChecksum.mockImplementation(async () => {
      peak = Math.max(peak, (concurrent += 1))
      await Promise.resolve()
      concurrent -= 1
      return CHECKSUM
    })

    fetch
      .mockResolvedValueOnce(
        jsonResponse({
          uploads: [
            presignedUploadFor("a.pdf", "signed-id-1"),
            presignedUploadFor("b.pdf", "signed-id-2"),
            presignedUploadFor("c.pdf", "signed-id-3"),
          ],
        })
      )
      .mockResolvedValue({ ok: true, status: 204 })

    await selectFiles(
      buildFile("a.pdf", "application/pdf", 1024),
      buildFile("b.pdf", "application/pdf", 1024),
      buildFile("c.pdf", "application/pdf", 1024)
    )

    expect(fileChecksum).toHaveBeenCalledTimes(3)
    expect(peak).toBe(1)
  })

  it("sends the browser-computed checksum with the presign request", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    const payload = JSON.parse(fetch.mock.calls[0][1].body)

    expect(payload.files[0]).toEqual({
      filename: "verification.pdf",
      content_type: "application/pdf",
      byte_size: 1024,
      checksum: CHECKSUM,
    })
  })

  it("rejects an oversized file without contacting the server", async () => {
    await selectFiles(buildFile("huge.pdf", "application/pdf", MAX_FILE_SIZE + 1))

    expect(fetch).not.toHaveBeenCalled()
    expect(errorText()).toBe(TOO_LARGE)
    expect(signedIdValues()).toEqual([])
  })

  it("uploads valid files from a mixed selection and reports a generic error", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(
      buildFile("verification.pdf", "application/pdf", 1024),
      buildFile("huge.pdf", "application/pdf", MAX_FILE_SIZE + 1)
    )

    const payload = JSON.parse(fetch.mock.calls[0][1].body)

    expect(payload.files.map((file) => file.filename)).toEqual(["verification.pdf"])
    expect(errorText()).toBe(MULTIPLE_FAILED)
    expect(signedIdValues()).toEqual(["signed-id-1"])
  })

  it("rejects a multi-file selection when every file is invalid", async () => {
    await selectFiles(
      buildFile("huge.pdf", "application/pdf", MAX_FILE_SIZE + 1),
      buildFile("installer.exe", "application/x-msdownload", 1024)
    )

    expect(fetch).not.toHaveBeenCalled()
    expect(errorText()).toBe(MULTIPLE_FAILED)
  })

  it("rejects an empty file without contacting the server", async () => {
    await selectFiles(buildFile("empty.pdf", "application/pdf", 0))

    expect(fetch).not.toHaveBeenCalled()
    expect(errorText()).toBe(EMPTY)
  })

  it("rejects a disallowed file type without contacting the server", async () => {
    await selectFiles(buildFile("installer.exe", "application/x-msdownload", 1024))

    expect(fetch).not.toHaveBeenCalled()
    expect(errorText()).toBe(UNSUPPORTED)
  })

  it("accepts an image type in the agency allowlist", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("scan.tiff", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("scan.tiff", "image/tiff", 1024))

    expect(errorText()).toBe("")
    expect(signedIdValues()).toEqual(["signed-id-1"])
  })

  it("rejects an image type outside the agency allowlist", async () => {
    await selectFiles(buildFile("photo.heic", "image/heic", 1024))

    expect(fetch).not.toHaveBeenCalled()
    expect(errorText()).toBe(UNSUPPORTED)
  })

  it("surfaces the server's message when the policy request is refused", async () => {
    fetch.mockResolvedValueOnce(jsonResponse({ error: UNSUPPORTED }, 422))

    await selectFiles(buildFile("installer.pdf", "application/pdf", 1024))

    expect(errorText()).toBe(UNSUPPORTED)
    expect(signedIdValues()).toEqual([])
  })

  it("reports S3's EntityTooLarge as a size problem rather than a generic failure", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce(s3Response(400, "EntityTooLarge"))

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(errorText()).toBe(TOO_LARGE)
    expect(signedIdValues()).toEqual([])
  })

  it("surfaces the local upload endpoint's validation message", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce(jsonResponse({ error: TOO_LARGE }, 422))

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(errorText()).toBe(TOO_LARGE)
    expect(signedIdValues()).toEqual([])
  })

  it("reports other S3 failures generically", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce(s3Response(403, "AccessDenied"))

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(errorText()).toBe(FAILED)
  })

  it("reports a generic error when a multi-file upload fails", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({
          uploads: [
            presignedUploadFor("first.pdf", "signed-id-1"),
            presignedUploadFor("second.pdf", "signed-id-2"),
          ],
        })
      )
      .mockResolvedValueOnce(s3Response(403, "AccessDenied"))
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(
      buildFile("first.pdf", "application/pdf", 1024),
      buildFile("second.pdf", "application/pdf", 1024)
    )

    expect(errorText()).toBe(MULTIPLE_FAILED)
    expect(signedIdValues()).toEqual(["signed-id-2"])
  })

  it("accumulates files across separate selections", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("first.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("first.pdf", "application/pdf", 1024))

    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("second.pdf", "signed-id-2")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("second.pdf", "application/pdf", 1024))

    expect(signedIdValues()).toEqual(["signed-id-1", "signed-id-2"])
    expect(Array.from(listItems()).map((li) => li.textContent.trim())).toEqual([
      expect.stringContaining("first.pdf"),
      expect.stringContaining("second.pdf"),
    ])
    expect(input.value).toBe("")
  })

  it("updates the combined count when a saved file is removed and keeps new uploads", async () => {
    document.querySelector("[data-document-upload-target=list]").innerHTML =
      '<li data-document-upload-target="savedItem">saved.pdf</li>'
    fetch
      .mockResolvedValueOnce(
        jsonResponse({
          uploads: [
            presignedUploadFor("a.pdf", "signed-id-1"),
            presignedUploadFor("b.pdf", "signed-id-2"),
          ],
        })
      )
      .mockResolvedValue({ ok: true, status: 204 })

    await selectFiles(
      buildFile("a.pdf", "application/pdf", 1024),
      buildFile("b.pdf", "application/pdf", 1024)
    )

    const heading = document.querySelector("[data-document-upload-target=listHeading]")
    const section = document.querySelector("[data-document-upload-target=listSection]")

    expect(section.hidden).toBe(false)
    expect(heading.textContent).toBe("Uploaded documents (3)")

    listItems()[0].remove()
    await flush()

    expect(heading.textContent).toBe("Uploaded documents (2)")
    expect(signedIdValues()).toEqual(["signed-id-1", "signed-id-2"])
  })

  it("drops the signed ID when an uploaded file is removed", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    const removeLink = listItems()[0].querySelector("button")
    expect(removeLink.getAttribute("aria-label")).toBe("Remove file verification.pdf")
    removeLink.click()

    expect(signedIdValues()).toEqual([])
    expect(listItems()).toHaveLength(0)
    expect(document.querySelector("[data-document-upload-target=listSection]").hidden).toBe(true)
  })

  it("removes the upload and shows a retry message when the scan never resolves in time", async () => {
    const form = document.querySelector("form")
    form.dataset.documentUploadScanStatusPathValue =
      "/activities/document_scan_statuses/SIGNED_ID_PLACEHOLDER"
    form.dataset.documentUploadScanPollIntervalValue = "5"
    form.dataset.documentUploadScanTimeoutValue = "20"
    form.dataset.documentUploadErrorScanTimedOutValue = SCAN_TIMED_OUT

    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })
      .mockResolvedValue(jsonResponse({ status: "pending", error: null }))

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))

    expect(submitButton().disabled).toBe(true)
    expect(signedIdValues()).toEqual(["signed-id-1"])

    await new Promise((resolve) => setTimeout(resolve, 50))

    expect(signedIdValues()).toEqual([])
    expect(listItems()).toHaveLength(0)
    expect(errorText()).toBe(SCAN_TIMED_OUT)
    expect(submitButton().disabled).toBe(false)
  })

  it("tracks the scan rejection, with activity context, as soon as it's detected", async () => {
    const form = document.querySelector("form")
    form.dataset.documentUploadScanStatusPathValue =
      "/activities/document_scan_statuses/SIGNED_ID_PLACEHOLDER"
    form.dataset.documentUploadScanPollIntervalValue = "5"
    form.dataset.documentUploadScanTimeoutValue = "20000"
    form.dataset.documentUploadTrackEventPrefixValue = "Employment"
    form.dataset.documentUploadTrackAttributesValue = JSON.stringify({
      employment_activity_id: 42,
    })

    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })
      .mockResolvedValue(jsonResponse({ status: "rejected", error: REJECTED_MESSAGE }))

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))
    await new Promise((resolve) => setTimeout(resolve, 20))

    expect(errorText()).toBe(REJECTED_MESSAGE)
    expect(signedIdValues()).toEqual([])
    expect(trackUserAction).toHaveBeenCalledOnce()
    expect(trackUserAction).toHaveBeenCalledWith("EmploymentDocumentUploadScanRejected", {
      employment_activity_id: 42,
      rejected_count: 1,
    })
  })

  it("does not track a rejection when no activity flow is tracked", async () => {
    fetch
      .mockResolvedValueOnce(
        jsonResponse({ uploads: [presignedUploadFor("verification.pdf", "signed-id-1")] })
      )
      .mockResolvedValueOnce({ ok: true, status: 204 })
      .mockResolvedValue(jsonResponse({ status: "rejected", error: REJECTED_MESSAGE }))

    const form = document.querySelector("form")
    form.dataset.documentUploadScanStatusPathValue =
      "/activities/document_scan_statuses/SIGNED_ID_PLACEHOLDER"
    form.dataset.documentUploadScanPollIntervalValue = "5"
    form.dataset.documentUploadScanTimeoutValue = "20000"

    await selectFiles(buildFile("verification.pdf", "application/pdf", 1024))
    await new Promise((resolve) => setTimeout(resolve, 20))

    expect(errorText()).toBe(REJECTED_MESSAGE)
    expect(trackUserAction).not.toHaveBeenCalled()
  })
})
