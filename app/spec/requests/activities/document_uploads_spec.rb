require "rails_helper"

RSpec.describe "Activities document uploads", type: :request do
  include_context "activity_hub"

  let(:invitation) { create(:activity_flow_invitation, client_agency_id: "sandbox") }
  let(:flow) { invitation.activity_flows.sole }
  let(:activity) { create(:volunteering_activity, activity_flow: flow) }

  before do
    Rails.application.config.active_storage.service = :local
    get activities_flow_start_path(token: invitation.auth_token)
    activity
  end

  describe "DELETE #destroy" do
    let(:destroy_path) do
      activities_flow_community_service_document_upload_path(community_service_id: activity, id: attachment.id)
    end
    let(:turbo_stream_accept) { "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }
    let(:attachment) { activity.document_uploads_attachments.first }

    before do
      activity.document_uploads.attach(io: StringIO.new("%PDF-1.4"), filename: "old.pdf", content_type: "application/pdf")
    end

    # Regression test for a bug where every route in this app is wrapped in
    # `scope "(:locale)", format: "html"` (config/routes.rb), which forces
    # params[:format] to "html" on every request. That made Rails' format
    # negotiation ignore the Accept header entirely, so `respond_to`'s
    # `format.turbo_stream` branch could never be selected -- Turbo's delete
    # link always fell through to the full-page redirect, wiping out any
    # unsaved, newly-selected upload still staged in the browser. A
    # controller spec using `as: :turbo_stream` can't catch this, because it
    # sets request.format directly and bypasses routing/format negotiation
    # altogether -- this has to go through the real router.
    it "responds with a turbo stream instead of falling back to a redirect" do
      get new_activities_flow_community_service_document_upload_path(community_service_id: activity)
      row_id = ActionView::RecordIdentifier.dom_id(attachment)
      field_id = "document-upload-field-#{attachment.id}"
      expect(response.body).to include(%(id="#{row_id}"), %(id="#{field_id}"))

      delete destroy_path, headers: { "Accept" => turbo_stream_accept }

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(target="#{row_id}"), %(target="#{field_id}"))
    end

    it "removes the attachment and does not redirect" do
      expect do
        delete destroy_path, headers: { "Accept" => turbo_stream_accept }
      end.to change { activity.reload.document_uploads.count }.by(-1)

      expect(response).not_to be_redirect
    end

    it "updates the previously-uploaded documents section so the stale heading disappears" do
      delete destroy_path, headers: { "Accept" => turbo_stream_accept }

      expect(response.body).not_to include(I18n.t("activities.document_uploads.heading_previous", document_count: 1))
    end

    it "falls back to redirecting when the request doesn't accept a turbo stream" do
      delete destroy_path, headers: { "Accept" => "text/html" }

      expect(response).to redirect_to(
        new_activities_flow_community_service_document_upload_path(community_service_id: activity)
      )
    end
  end

  describe "POST #create" do
    let(:create_path) { activities_flow_community_service_document_uploads_path(community_service_id: activity) }

    # Regression test for a bug where a stale signed_id for an
    # already-deleted attachment -- e.g. left behind by a race between
    # removing a previously-uploaded document and submitting the form --
    # crashed the whole update. ActiveStorage's has_many_attached setter
    # resolves every signed_id with Blob.find_signed! (not the safe
    # find_signed), which raises ActiveRecord::RecordNotFound for a signed_id
    # whose blob no longer exists, wiping out every attachment in the same
    # update instead of just the stale one.
    it "ignores a stale signed_id for an already-deleted attachment and keeps the new upload" do
      activity.document_uploads.attach(io: StringIO.new("%PDF-1.4"), filename: "old.pdf", content_type: "application/pdf")
      stale_attachment = activity.document_uploads_attachments.first
      stale_signed_id = stale_attachment.blob.signed_id
      stale_blob = stale_attachment.blob
      stale_attachment.delete
      stale_blob.destroy

      new_blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new("%PDF-1.4"),
        filename: "new.pdf",
        content_type: "application/pdf",
        service_name: PresignedUploadService::SERVICE_NAME
      )

      expect do
        post create_path, params: { activity: { document_uploads: [ stale_signed_id, new_blob.signed_id ] } }
      end.not_to raise_error

      expect(activity.reload.document_uploads.count).to eq(1)
      expect(activity.document_uploads.first.filename.to_s).to eq("new.pdf")
    end
  end

  describe "DELETE #destroy from the employment-focused review page" do
    let(:invitation) { create(:activity_flow_invitation, client_agency_id: "sandbox", employment_focused: true) }
    let(:employment_activity) { create(:employment_activity, activity_flow: flow) }
    let(:attachment) { employment_activity.document_uploads_attachments.first }
    let(:turbo_stream_accept) { "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

    before do
      employment_activity.document_uploads.attach(io: StringIO.new("%PDF-1.4"), filename: "paystub.pdf", content_type: "application/pdf")
    end

    # Regression test for a bug where the "Review and submit" page for
    # employment-focused flows (activities/activities/employment_focused_review.html.erb)
    # renders its own previously-uploaded documents list inline, separately
    # from Activities::DocumentUploadsController's own `new` page/partial, and
    # without the container id that #destroy's turbo stream response targets.
    # The server-side deletion succeeded, but the turbo stream update/remove
    # actions silently no-op when their target id doesn't exist on the
    # current page, so the file visibly stayed on screen after being removed.
    it "targets the exact container id the review page renders, not just the one new.html.erb uses" do
      get activities_flow_root_path
      expect(response.body).to include(%(id="previous-uploads-#{employment_activity.id}"))

      delete activities_flow_income_employment_document_upload_path(employment_id: employment_activity, id: attachment.id),
        headers: { "Accept" => turbo_stream_accept }

      expect(response.body).to include(%(target="previous-uploads-#{employment_activity.id}"))
    end
  end
end
