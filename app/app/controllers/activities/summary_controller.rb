class Activities::SummaryController < Activities::BaseController
  include ConfirmationCodeGeneratable

  before_action :load_summary_data, only: %i[show]
  after_action :track_review_viewed_event, only: :show

  def show
    flash.keep(:activity_added)
  end

  def update
    unless @flow.any_activities_added?
      flash[:slim_alert] = { message: t("activities.summary.no_activities_added"), type: "error" }
      return redirect_to activities_flow_root_path
    end

    unless params.dig(:activity_flow, :consent_to_submit) == "1"
      @consent_error = t("activities.submit.consent_required")

      if @flow.employment_focused?
        load_employment_focused_review_data
        return render "activities/activities/employment_focused_review", status: :unprocessable_content
      end

      load_summary_data
      flash.keep(:activity_added)
      return render :show, status: :unprocessable_content
    end

    @flow.transaction do
      invitation = @flow.activity_flow_invitation
      if invitation && !Rails.application.config.client_agencies[invitation.client_agency_id].allow_activity_invitation_reuse
        # Different sessions have different flows, so serialize on their shared
        # invitation and check usage only after acquiring the database lock.
        invitation.lock!
        if invitation.used?
          track_expired_event(invitation)
          return redirect_to(expired_invitation_path(invitation))
        end
      end

      ensure_confirmation_code
      mark_as_completed
      enqueue_transmission
    end

    track_event(TrackEvent::ActivityReportSubmitted)
    redirect_to after_submit_path
  end

  private

  def track_review_viewed_event
    return unless response.successful?

    track_event(TrackEvent::ActivityReportReviewViewed)
  end

  def after_submit_path
    household = @flow.household_member&.household
    return household_start_path(token: household.auth_token) if household

    activities_flow_success_path
  end

  def ensure_confirmation_code
    return if @flow.complete? || @flow.confirmation_code.present?

    confirmation_code = generate_confirmation_code(@flow)
    @flow.update!(confirmation_code: confirmation_code)
  end

  def mark_as_completed
    @flow.completed_at.nil? ? @flow.update!(completed_at: Time.zone.now) : @flow.touch(:completed_at)
  end

  def enqueue_transmission
    return if @flow.activity_flow_invitation_id.blank?

    ActivityFlowTransmitterJob.perform_later(@flow.id)
  end

  def load_summary_data
    @community_service_activities = @flow.volunteering_activities.published.order(created_at: :asc)
    @work_program_activities = @flow.work_program_activities.published.order(created_at: :asc)
    @education_activities = @flow.education_activities.published.order(created_at: :asc)
    @employment_payroll_accounts = @flow.payroll_accounts.published.select(&:sync_succeeded?)
    @self_attested_employment_activities = @flow.employment_activities.published.order(created_at: :asc)
    @persisted_report = PersistedReportAdapter.new(@flow)
    @all_activities = build_activities_list
  end

  def build_activities_list
    activities = []

    @education_activities.each do |activity|
      next if activity.validated? && activity.nsc_enrollment_terms.none?
      activities << { type: :education, activity: activity, created_at: activity.created_at }
    end

    @community_service_activities.each do |activity|
      activities << { type: :community_service, activity: activity, created_at: activity.created_at }
    end

    @work_program_activities.each do |activity|
      activities << { type: :work_programs, activity: activity, created_at: activity.created_at }
    end

    @self_attested_employment_activities.each do |employment_activity|
      activities << { type: :employment, employment_activity: employment_activity, created_at: employment_activity.created_at }
    end

    @employment_payroll_accounts.each do |payroll_account|
      account_reports = @persisted_report.find_account_reports(payroll_account.aggregator_account_id)
      if account_reports.size > 1
        account_reports.each do |account_report|
          activities << {
            type: :employment,
            payroll_account: payroll_account,
            account_report: account_report,
            created_at: payroll_account.created_at
          }
        end
      else
        activities << { type: :employment, payroll_account: payroll_account, created_at: payroll_account.created_at }
      end
    end

    activities.sort_by { |activity| activity[:created_at] }
  end
end
