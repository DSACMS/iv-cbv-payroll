class Activities::DocumentUploadsController < Activities::BaseController
  include NavigationTracking
  include NscEducationTracking

  TRACKED_ACTIVITIES = {
    education_id: [ "Education", :education_activity_id ],
    employment_id: [ "Employment", :employment_activity_id ],
    work_program_id: [ "WorkProgram", :work_program_activity_id ],
    community_service_id: [ "CommunityService", :volunteering_activity_id ]
  }.freeze

  before_action :set_activity
  before_action :set_back_url, only: %i[new]
  after_action :track_viewed_event, only: :new
  after_action :track_submitted_event, only: :create

  helper_method :upload_path, :remove_document_upload_path, :track_event_prefix, :document_upload_track_attributes

  def new
  end

  def create
    if params.exclude?(:activity)
      # User clicked the submit button without adding any files
      return redirect_to after_activity_path
    end

    if @activity.update(document_upload_params)
      @document_upload_scan_rejected_filenames = purge_rejected_uploads!

      if @document_upload_scan_rejected_filenames.any?
        flash.now[:alert] = t(
          "activities.document_uploads.new.errors.scan_rejected_summary",
          filenames: @document_upload_scan_rejected_filenames.map { |name| ERB::Util.html_escape(name) }.to_sentence
        )
        @activity.reload
        return render :new
      end

      redirect_to after_activity_path
    else
      render :new
    end
  end

  def destroy
    attachment = @activity.document_uploads_attachments.find(params[:id])
    blob = attachment.blob
    attachment.delete
    blob.destroy unless blob.attachments.exists?

    if turbo_stream_request?
      @activity.reload
      render turbo_stream: [
        turbo_stream.replace("previous-uploads-#{@activity.id}", partial: "previous_uploads"),
        turbo_stream.remove(attachment),
        turbo_stream.remove("document-upload-field-#{params[:id]}")
      ]
    else
      redirect_to upload_page_path
    end
  end

  private

  # request.format can't be trusted here: every route in this app is wrapped
  # in `scope "(:locale)", format: "html"` (config/routes.rb), which forces
  # params[:format] to "html" on every request. Since Rails' format
  # negotiation (and therefore respond_to/format.turbo_stream) prefers
  # params[:format] over the Accept header whenever it's present, that
  # forced default makes `format.turbo_stream` blocks never fire -- even for
  # Turbo's own data-turbo-method requests. Inspect the raw Accept header
  # instead, which request.accepts parses independently of params[:format].
  def turbo_stream_request?
    request.accepts.include?(Mime[:turbo_stream])
  end

  def document_upload_params
    attributes = params.expect(activity: [ { document_uploads: [] } ])
    attributes[:document_uploads] = Array(attributes[:document_uploads]).select do |value|
      !value.is_a?(String) || ActiveStorage::Blob.find_signed(value).present?
    end
    attributes
  end

  def set_back_url
    if params[:community_service_id]
      @back_url = edit_activities_flow_community_service_month_path(
        community_service_id: @activity,
        id: @activity.months_to_report.length - 1,
        from_edit: params[:from_edit].presence
      )
    elsif params[:work_program_id]
      @back_url = edit_activities_flow_work_program_month_path(
        work_program_id: @activity,
        id: @activity.months_to_report.length - 1,
        from_edit: params[:from_edit].presence
      )
    elsif params[:education_id]
      @back_url = if @activity.fully_self_attested?
                    edit_activities_flow_education_add_your_term_path(
                      education_id: @activity,
                      from_review: params[:from_review].presence,
                      from_edit: params[:from_edit].presence
                    )
                  elsif @activity.partially_self_attested? && @activity.has_less_than_half_time_terms?
                    edit_activities_flow_education_term_credit_hour_path(
                      education_id: @activity,
                      id: @activity.less_than_half_time_terms_in_reporting_window.length - 1,
                      from_review: params[:from_review].presence,
                      from_edit: params[:from_edit].presence
                    )
                  else
                    progress_calculator.overall_result.meets_routing_requirements ? activities_flow_summary_path : activities_flow_root_path
                  end
    elsif params[:employment_id]
      @back_url = edit_activities_flow_income_employment_month_path(
        employment_id: @activity,
        id: @activity.months_to_report.length - 1,
        from_edit: params[:from_edit].presence
      )
    end
  end

  def set_activity
    @activity = if params[:community_service_id]
                  @flow.volunteering_activities.find(params[:community_service_id])
                elsif params[:work_program_id]
                  @flow.work_program_activities.find(params[:work_program_id])
                elsif params[:education_id]
                  @flow.education_activities.find(params[:education_id])
                elsif params[:employment_id]
                  @flow.employment_activities.find(params[:employment_id])
                else
                  raise <<~ERROR
                    No activity param matched in DocumentUploadsController#set_activity.
                    Make sure to add it there if you're adding DocumentUploadable to a
                    new activity type.
                  ERROR
                end

    unless @activity.present?
      raise ActiveRecord::RecordNotFound.new("No activity found for the current flow.")
    end
  end

  def after_activity_path
    if params[:community_service_id]
      review_activities_flow_community_service_path(id: @activity, from_edit: params[:from_edit].presence)
    elsif params[:work_program_id]
      review_activities_flow_work_program_path(id: @activity, from_edit: params[:from_edit].presence)
    elsif params[:education_id]
      review_activities_flow_education_path(id: @activity, from_edit: params[:from_edit].presence)
    elsif params[:employment_id]
      review_activities_flow_income_employment_path(id: @activity, from_edit: params[:from_edit].presence)
    else
      super
    end
  end

  def upload_path
    if params[:community_service_id]
      activities_flow_community_service_document_uploads_path(from_edit: params[:from_edit].presence, from_review: params[:from_review].presence)
    elsif params[:work_program_id]
      activities_flow_work_program_document_uploads_path(from_edit: params[:from_edit].presence, from_review: params[:from_review].presence)
    elsif params[:education_id]
      activities_flow_education_document_uploads_path(from_edit: params[:from_edit].presence, from_review: params[:from_review].presence)
    elsif params[:employment_id]
      activities_flow_income_employment_document_uploads_path(from_edit: params[:from_edit].presence, from_review: params[:from_review].presence)
    else
      raise <<~ERROR
        No activity param matched in DocumentUploadsController#upload_path.
        Make sure to add it there if you're adding DocumentUploadable to a
        new activity type.
      ERROR
    end
  end

  def upload_page_path
    if params[:community_service_id]
      new_activities_flow_community_service_document_upload_path(
        community_service_id: @activity,
        from_edit: params[:from_edit].presence,
        from_review: params[:from_review].presence
      )
    elsif params[:work_program_id]
      new_activities_flow_work_program_document_upload_path(
        work_program_id: @activity,
        from_edit: params[:from_edit].presence,
        from_review: params[:from_review].presence
      )
    elsif params[:education_id]
      new_activities_flow_education_document_upload_path(
        education_id: @activity,
        from_edit: params[:from_edit].presence,
        from_review: params[:from_review].presence
      )
    elsif params[:employment_id]
      new_activities_flow_income_employment_document_upload_path(
        employment_id: @activity,
        from_edit: params[:from_edit].presence,
        from_review: params[:from_review].presence
      )
    else
      raise <<~ERROR
        No activity param matched in DocumentUploadsController#upload_page_path.
        Make sure to add it there if you're adding DocumentUploadable to a
        new activity type.
      ERROR
    end
  end

  def remove_document_upload_path(attachment)
    if params[:community_service_id]
      activities_flow_community_service_document_upload_path(
        community_service_id: @activity,
        id: attachment,
        from_edit: params[:from_edit].presence
      )
    elsif params[:work_program_id]
      activities_flow_work_program_document_upload_path(
        work_program_id: @activity,
        id: attachment,
        from_edit: params[:from_edit].presence
      )
    elsif params[:education_id]
      activities_flow_education_document_upload_path(
        education_id: @activity,
        id: attachment,
        from_edit: params[:from_edit].presence
      )
    elsif params[:employment_id]
      activities_flow_income_employment_document_upload_path(
        employment_id: @activity,
        id: attachment,
        from_edit: params[:from_edit].presence
      )
    else
      raise <<~ERROR
        No activity param matched in DocumentUploadsController#remove_document_upload_path.
        Make sure to add it there if you're adding DocumentUploadable to a
        new activity type.
      ERROR
    end
  end

  def tracking_config
    TRACKED_ACTIVITIES.find { |param, _| params[param].present? }&.last
  end

  def track_event_prefix
    tracking_config&.first
  end

  # Attributes identifying which activity a document was attached to, for the
  # Mixpanel events tracked client-side (see document_upload_controller.js's
  # #trackScanRejected) and server-side (#track_submitted_event below).
  def document_upload_track_attributes
    return {} unless tracking_config

    { tracking_config.last => @activity.id }
  end

  def track_viewed_event
    return unless response.successful? && tracking_config

    track_event(
      TrackEvent.const_get("#{track_event_prefix}DocumentUploadViewed"),
      tracking_config.last => @activity.id
    )
  end

  # Purges any attachment whose scan hasn't resolved to "clean" -- not just
  # ones explicitly rejected. A document still "pending" at submission time
  # was never confirmed safe, so we treat it the same as a rejection rather
  # than silently letting it through (the client polls for a resolution
  # before this point, but can't guarantee one arrives in time -- see
  # #watchScanStatus in document_upload_controller.js).
  def purge_rejected_uploads!
    @activity.document_uploads_attachments.includes(:blob).reject { |attachment| DocumentScanStatusService.call(attachment.blob).clean? }.map do |attachment|
      filename = attachment.blob.filename.to_s
      blob = attachment.blob
      attachment.delete
      blob.destroy unless blob.attachments.exists?
      filename
    end
  end

  def track_submitted_event
    return unless tracking_config

    if response.redirect?
      track_event(
        TrackEvent.const_get("#{track_event_prefix}DocumentUploadSubmitted"),
        tracking_config.last => @activity.id,
        document_count: @activity.document_uploads.count
      )
    elsif @document_upload_scan_rejected_filenames.present?
      # Fallback for rejections the client never saw (JS disabled, the user
      # submitted before a poll resolved, etc). The normal path fires this
      # same event from #watchScanStatus in document_upload_controller.js as
      # soon as a rejection is detected, before the upload is ever removed
      # from the form. See document_upload_track_attributes above.
      track_event(
        TrackEvent.const_get("#{track_event_prefix}DocumentUploadScanRejected"),
        tracking_config.last => @activity.id,
        rejected_count: @document_upload_scan_rejected_filenames.size
      )
    elsif params[:work_program_id].present? && @activity.errors.any?
      track_event(
        TrackEvent::WorkProgramDocumentUploadValidationFailed,
        work_program_activity_id: @activity.id,
        error_fields: @activity.errors.attribute_names.map(&:to_s)
      )
    end
  end
end
