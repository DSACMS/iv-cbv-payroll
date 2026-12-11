class Activities::HelpController < ApplicationController
  def index
    @title = t("activities.help.index.title")
    render layout: false
  end

  def show
    @help_topic = params[:topic].to_s.gsub("-", "_")

    return head :not_found unless t("activities.help.show").include?(@help_topic.to_sym)

    @title = t("activities.help.show.#{@help_topic}.title")

    @flow = @cbv_flow = ActivityFlow.find_by(id: session[:flow_id]) if session[:flow_type].to_s == "activity"

    event_logger.track(TrackEvent::ApplicantViewedHelpTopic, request, {
      time: Time.now.to_i,
      topic: @help_topic,
      variant: "ce",
      activity_flow_id: @flow&.id,
      cbv_applicant_id: @flow&.cbv_applicant_id,
      invitation_id: @flow&.invitation_id,
      client_agency_id: current_agency&.id,
      flow_started_seconds_ago: @flow ? (Time.now - @flow.created_at).to_i : nil,
      locale: I18n.locale
    })

    render layout: false if turbo_frame_request?
  end
end
