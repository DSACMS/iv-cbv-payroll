class FlowController < ApplicationController
  helper_method :next_path

  def set_generic_flow
    unless current_agency
      redirect_to "/404"
      return
    end

    @flow = create_flow_with_new_applicant
    @cbv_flow = @flow # Maintain for compatibility until all controllers are converted

    set_flow_session(@flow.id, flow_param)
    apply_launcher_overrides

    track_generic_link_clicked_event(@flow)
  end

  def next_path
    flow_navigator.next_path
  end

  def progress_calculator
    nil
  end

  def flow_navigator
    locales = Regexp.union(I18n.available_locales.map(&:to_s))

    case request.path
    when %r{^(/#{locales})?/activities}
      overall_progress_result = progress_calculator&.overall_result
      ActivityFlowNavigator.new(
        params,
        @flow,
        overall_progress_result: overall_progress_result,
        employment_focused: @flow&.employment_focused)
    when %r{^(/#{locales})?/cbv}
      CbvFlowNavigator.new(params)
    else
      raise "flow_navigator called from unknown page #{request.path}!"
    end
  end

  private

  def create_flow_with_new_applicant
    applicant = CbvApplicant.create!(client_agency_id: current_agency.id)
    flow_class(flow_param).create(
      cbv_applicant: applicant,
      device_id: cookies.permanent.signed[:device_id],
      **flow_attributes_from_params
    )
  end

  def set_flow
    if params[:token].present?
      invitation = usable_invitation
      start_invited_flow(invitation) if invitation
    elsif session[:flow_id]
      begin
        # For activity-scoped controllers, require the ActivityFlow class be
        # used so an activities controller cannot accidentally load a
        # CbvFlow from a session id. For other controllers preserve the
        # previous behavior of resolving the flow class from the
        # `session[:flow_type]` when present to avoid changing unrelated
        # behavior (eg. tests that expect a CBV controller to honor the
        # session's flow type).
        if flow_param == :activity
          @flow = flow_class(flow_param).find(session[:flow_id])
        else
          @flow = flow_class(session[:flow_type].presence || flow_param).find(session[:flow_id])
        end

        @cbv_flow = @flow # Maintain for compatibility until all controllers are converted
      rescue ActiveRecord::RecordNotFound
        reset_cbv_session!
        redirect_to root_url(cbv_flow_timeout: true)
      end
    else
      track_deeplink_without_cookie_event
      redirect_to root_url(cbv_flow_timeout: true), flash: { slim_alert: { type: "info", message_html: t("cbv.error_missing_token_html") } }
    end
  end

  def usable_invitation
    invitation = invitation_class.find_by(auth_token: normalize_token(params[:token]))
    if invitation.nil?
      redirect_to root_url, flash: { alert: invalid_token_message }
    elsif invitation_unusable?(invitation)
      track_expired_event(invitation)
      redirect_to expired_invitation_path(invitation)
    else
      return invitation
    end
    nil
  end

  def start_invited_flow(invitation)
    create_invited_flow(invitation)
    activate_invited_flow(invitation)
  end

  def create_invited_flow(invitation)
    @flow = @cbv_flow = flow_class(flow_param).create_from_invitation(invitation, cookies.permanent.signed[:device_id], params)
    apply_launcher_overrides
    @flow
  end

  def activate_invited_flow(invitation)
    set_flow_session(@flow.id, flow_param)
    track_invitation_clicked_event(invitation, @flow)
  end

  def track_generic_link_clicked_event(flow)
    # Skip tracking this event for a specific user agent, since we tend
    # to get a ton of traffic from it during LA SMS sends
    return if request.user_agent&.match?(/go-http-client/i)

    event_logger.track(TrackEvent::ApplicantClickedGenericLink, request, {
      time: Time.now.to_i,
      cbv_applicant_id: flow.cbv_applicant_id,
      cbv_flow_id: flow.id, # TODO: Genericize/migrate key, it could be activity or cbv
      client_agency_id: flow.cbv_applicant.client_agency_id,
      origin: params[:origin]
    })
  end

  def invitation_unusable?(invitation)
    invitation.expired?
  end

  def expired_invitation_path(invitation)
    cbv_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id)
  end

  def track_expired_event(invitation)
    event_logger.track(TrackEvent::ApplicantAccessedExpiredLinkPage, request, {
      invitation_id: invitation.id,
      cbv_applicant_id: invitation.cbv_applicant_id,
      client_agency_id: current_agency&.id,
      time: Time.now.to_i
    })
  end

  def track_deeplink_without_cookie_event
    event_logger.track(TrackEvent::ApplicantAccessedFlowWithoutCookie, request, {
      time: Time.now.to_i,
      client_agency_id: current_agency&.id
    })
  end

  def flow_attributes_from_params
    flow_class(flow_param).flow_attributes_from_params(params)
  end

  def apply_launcher_overrides
    return unless internal_environment?

    if params[:reporting_window_months].present?
      @flow.set_reporting_window_months!(params[:reporting_window_months])
    end

    if params[:renewal_required_months].present?
      @flow.set_required_month_count!(params[:renewal_required_months])
    end

    if params[:reporting_window_start].present?
      @flow.shift_reporting_window_start!(params[:reporting_window_start])
    end

    if params[:launcher_timeout].present?
      session[:launcher_timeout] = params[:launcher_timeout].to_i.minutes.to_i
    end
  end

  def redirect_empty_employment_flow
    return unless @flow.employment_focused? && !@flow.any_activities_added?

    redirect_to activities_flow_income_add_your_work_path
  end
end
