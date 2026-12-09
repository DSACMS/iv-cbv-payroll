class Activities::StaleTabsController < ApplicationController
  before_action :redirect_unless_activity_hub_enabled

  def show
    event_logger.track(TrackEvent::ApplicantAccessedStaleTabPage, request, {
      time: Time.now.to_i,
      client_agency_id: current_agency&.id
    })
  end

  private

  def current_agency
    agency_config[params[:client_agency_id].presence || client_agency_from_domain]
  end

  def activity_flow?
    true
  end

  def session_timeout_enabled?
    false
  end
end
