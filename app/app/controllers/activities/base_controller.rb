class Activities::BaseController < FlowController
  include ActivityFlowInvitationUsability

  before_action :redirect_unless_activity_hub_enabled, :set_flow, :redirect_if_stale_tab
  before_action :ensure_activity_flow_not_yet_complete
  before_action :redirect_if_activity_invitation_used

  helper_method :current_identity, :progress_calculator

  # Infer the `Identity` that is associated with the current request
  #
  # @return [Identity, nil] An Identity instance that may or may not
  #   already exist in the database. nil if no identity is associated
  #   with this request
  def current_identity
    @flow&.identity
  end

  # Infer the current {Identity} from this request and redirect back
  # to the activity hub if nil.
  #
  # @return [Identity]
  def current_identity!
    current_identity || redirect_to(
      activities_flow_root_path,
      flash: { alert: t("activities.error_no_identity") }
    )
  end

  def show_activity_reporting_banner?
    true
  end

  private

  # The client stamps every Turbo form submission with the flow id the page
  # was rendered for (see stale_tab_controller.js). If a different flow is
  # now active in this session (i.e., another tab overrode it), refuse the
  # request instead of silently acting on the new flow's data. Only
  # enforced for tokenized flows, per this feature's scope.
  def redirect_if_stale_tab
    return unless @flow&.tokenized?

    expected_flow_id = request.headers["X-Expected-Flow-Id"]
    return if expected_flow_id.blank?
    return if expected_flow_id.to_i == @flow.id
    return if @flow.respond_to?(:replaced_flow_id) && expected_flow_id.to_i == @flow.replaced_flow_id

    redirect_to activities_flow_stale_tab_path(client_agency_id: @flow.cbv_applicant.client_agency_id)
  end

  def active_session_report(scope = ActivityFlow.incomplete)
    return unless session[:flow_type].to_s == "activity" && session[:flow_id].present?

    flow = scope.find_by(id: session[:flow_id])
    flow unless invitation_unusable?(flow&.activity_flow_invitation)
  end

  def start_invited_flow(invitation)
    return super unless active_session_report

    redirect_to activities_flow_override_path(token: invitation.auth_token, **invitation_entry_options)
  end

  def invitation_entry_options
    params.permit(:reporting_window, :reporting_window_months, :reporting_window_start, :renewal_required_months, :launcher_timeout).to_h
  end

  def publish_activity(activity, activity_type:)
    newly_added = activity.draft?
    activity.publish!
    flash[:activity_added] = activity_type if newly_added

    if newly_added
      track_event(
        TrackEvent::HubActivityMarkedComplete,
        activity_type: activity_type
      )
    end
  end

  def redirect_if_nsc_disabled
    redirect_to new_activities_flow_education_path(education_type: params[:education_type].presence) if nsc_disabled?
  end

  def after_activity_path
    return activities_flow_root_path if @flow.employment_focused?

    progress_result = progress_calculator.overall_result
    progress_result.meets_routing_requirements ? activities_flow_summary_path : activities_flow_root_path
  end

  # Loads the data needed to render the employment-focused review page
  # (app/views/activities/activities/employment_focused_review.html.erb).
  # Shared by Activities::ActivitiesController#index and
  # Activities::SummaryController#update, since the latter needs to
  # re-render this same page when consent validation fails for an
  # employment-focused flow, instead of falling back to the generic summary.
  def load_employment_focused_review_data
    @employment_payroll_accounts = @flow.payroll_accounts.published.order(created_at: :desc).select(&:sync_succeeded?)
    @employment_activities = @flow.employment_activities.published.includes(:employment_activity_months).order(created_at: :desc)
    @persisted_report = PersistedReportAdapter.new(@flow) if @employment_payroll_accounts.any?
  end

  def progress_calculator
    return nil unless @flow

    @_progress_calculator ||= ActivityFlowProgressCalculator.new(@flow)
  end

  def flow_param
    :activity
  end

  def entry_path
    activities_flow_entry_path
  end

  def invitation_class
    ActivityFlowInvitation
  end

  def invalid_token_message
    t("activities.errors.invalid_token")
  end

  def invitation_unusable?(invitation)
    activity_flow_invitation_unusable?(invitation)
  end

  def ensure_activity_flow_not_yet_complete
    redirect_to activities_flow_success_path if @flow&.complete?
  end

  def redirect_if_activity_invitation_used
    return if @flow.nil? || @flow.complete?

    invitation = @flow.activity_flow_invitation
    return unless activity_flow_invitation_unusable?(invitation)

    track_expired_event(invitation)
    redirect_to expired_invitation_path(invitation)
  end

  def expired_invitation_path(invitation)
    activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id)
  end

  def track_expired_event(invitation)
    event_logger.track(TrackEvent::ApplicantAccessedExpiredLinkPage, request, {
      invitation_id: invitation.id,
      cbv_applicant_id: invitation.cbv_applicant_id,
      client_agency_id: invitation.client_agency_id,
      time: Time.now.to_i
    })
  end

  def track_invitation_clicked_event(invitation, flow)
    # No-op for activities currently
  end
end
