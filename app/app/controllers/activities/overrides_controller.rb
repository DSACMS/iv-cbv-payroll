class Activities::OverridesController < Activities::BaseController
  # The incoming link is validated here without starting it or binding it to the session.
  skip_before_action :set_flow, :ensure_activity_flow_not_yet_complete, :redirect_if_activity_invitation_used
  before_action :load_invitation
  after_action :track_override_viewed_event, only: :show

  def show
    no_store
    @flow = @cbv_flow = active_session_report
    return redirect_to activities_flow_start_path(token: @invitation.auth_token, **invitation_entry_options) unless @flow

    @confirmation = confirmation_verifier.generate(@flow.id, purpose: @invitation.id.to_s)
    return if @flow.for_invitation_recipient?(@invitation)

    applicant = @invitation.cbv_applicant
    @name = @invitation.household_member&.display_name.presence ||
      [ applicant&.first_name, applicant&.last_name ].compact_blank.join(" ").presence
  end

  def create
    return redirect_to root_path, status: :see_other unless session[:flow_type].to_s == "activity" && session[:flow_id]

    replacement = @invitation.with_lock do
      if invitation_unusable?(@invitation)
        track_expired_event(@invitation)
        return redirect_to expired_invitation_path(@invitation), status: :see_other
      end
      replace_confirmed_report
    end
    return if performed?

    if replacement
      @flow = @cbv_flow = replacement
      if internal_environment? && params[:launcher_timeout].present?
        session[:launcher_timeout] = params[:launcher_timeout].to_i.minutes.to_i
      else
        session.delete(:launcher_timeout)
      end
      flash.clear
      flash[:confirmed_override_flow_id] = replacement.id
      activate_invited_flow(@invitation)
    else
      # A competing confirmation for another invitation may already have set the browser's cookie.
      request.session_options[:skip] = true
    end
    redirect_to activities_flow_entry_path, status: :see_other
  end

  def show_activity_reporting_banner?
    false
  end

  private

  def track_override_viewed_event
    return unless request.get? && response.successful?

    track_event(TrackEvent::ActivityReportOverrideViewed, client_agency_id: @flow.cbv_applicant.client_agency_id)
  end

  def load_invitation
    @invitation = usable_invitation
  end

  def replace_confirmed_report
    active = active_session_report(ActivityFlow.incomplete.lock)
    confirmed_id = confirmation_verifier.verified(params[:confirmation], purpose: @invitation.id.to_s)
    unless confirmed_id == session[:flow_id]
      redirect_to override_path, status: :see_other if active
      return
    end

    # The previous report may already be gone when a second request acquires the lock.
    return @invitation.activity_flows.find_by(replaced_flow_id: confirmed_id) unless active

    active.destroy!

    event_logger.track(TrackEvent::ApplicantReplacedActivityFlow, request, {
      replaced_flow_id: active.id,
      invitation_id: @invitation.id,
      client_agency_id: @invitation.client_agency_id,
      time: Time.now.to_i
    })

    replacement = create_invited_flow(@invitation)
    replacement.update!(replaced_flow_id: active.id)
    replacement
  end

  def confirmation_verifier
    Rails.application.message_verifier(:activity_flow_override)
  end

  def override_path
    activities_flow_override_path(token: @invitation.auth_token, **invitation_entry_options)
  end
  helper_method :override_path

  def current_agency
    @invitation ? agency_config[@invitation.client_agency_id] : super
  end
end
