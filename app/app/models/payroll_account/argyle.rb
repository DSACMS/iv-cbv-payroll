class PayrollAccount::Argyle < PayrollAccount
  before_destroy { @destroy_argyle_environment = argyle_environment }
  after_destroy_commit :safely_delete_aggregator_account

  # Temporary: Skip redaction for pre-migration Argyle accounts, since the
  # Argyle account will be deleted soon anyway
  #
  # Remove this after 90 days (after 12/22/2026)
  ARGYLE_MIGRATION_DATE = Date.new(2026, 9, 23)

  scope :awaiting_fully_synced_webhook, -> do
    joins(<<~SQL).where(webhook_events: { id: nil })
      LEFT OUTER JOIN webhook_events
      ON webhook_events.payroll_account_id = payroll_accounts.id
      AND webhook_events.event_name = 'users.fully_synced'
    SQL
  end

  def has_received_all_webhooks?
    # Consider the sync finished if every webhook has returned either an error
    # or success. Any webhook with an "unknown" status will not impact the
    # result of this method.
    supported_jobs.all? do |job|
      supported_jobs.exclude?(job) ||
        find_webhook_event_for_job(job, "error").present? ||
        find_webhook_event_for_job(job, "success").present?
    end
  end

  def has_fully_synced?
    return false unless has_received_all_webhooks?

    if flow.is_a?(ActivityFlow)
      return activity_flow_employment_summaries.exists?
    end

    true
  end

  def job_succeeded?(job)
    job_status(job) == :succeeded
  end

  def job_status(job)
    if supported_jobs.exclude?(job)
      :unsupported
    elsif find_webhook_event_for_job(job, "error").present?
      :failed
    elsif find_webhook_event_for_job(job, "success").present?
      :succeeded
    else
      :in_progress
    end
  end

  def necessary_jobs_succeeded?
    job_succeeded?("accounts") && (job_succeeded?("paystubs") || job_succeeded?("gigs"))
  end

  def find_webhook_event_for_job(job, event_outcome = nil)
    webhook_events.find do |webhook_event|
      Aggregators::Webhooks::Argyle::EVENT_NAMES_BY_JOB[job].include?(webhook_event.event_name) &&
        (event_outcome.nil? || webhook_event.event_outcome == event_outcome.to_s)
    end
  end

  def sync_started_at
    # Argyle sends `account.updated` webhook events while the user still has
    # the modal open (as they complete MFA). Since the user may take
    # arbitrarily long to complete MFA, we don't want to count this against the
    # sync time.
    account_connected_at = webhook_events
      .find { |webhook_event| webhook_event.event_name == "accounts.connected" }
      &.created_at

    # If, for some reason, we didn't get the `accounts.connected` event (?),
    # let's at least not crash anything that depends on this method.
    account_connected_at || created_at
  end

  def safely_delete_aggregator_account
    delete_aggregator_account(@destroy_argyle_environment)
  rescue => ex
    Rails.logger.error "Unable to delete Argyle account #{aggregator_account_id}: #{ex.message}"
  end

  def argyle_environment
    Rails.application.config.client_agencies[flow.cbv_applicant.client_agency_id].argyle_environment
  end

  def delete_aggregator_account(environment = argyle_environment)
    argyle = Aggregators::Sdk::ArgyleService.new(environment)
    argyle.delete_account_api(account: aggregator_account_id)
  rescue Faraday::ResourceNotFound
    # Account already deleted on Argyle's side
  rescue Faraday::ForbiddenError => ex
    # Argyle accounts linked in the old Argyle account will fail to delete with
    # a 403 since the API key is a mismatch. Let's keep redaction succeeding by
    # only raising these errors if the account should be in the new account (it
    # was created after the migration).
    #
    # Remove this whole rescue block after 90 days (after 12/22/2026).
    raise if created_at.to_date > ARGYLE_MIGRATION_DATE
    Rails.logger.warn "Skipping Argyle account deletion for #{aggregator_account_id} - #{ex.message}"
  end

  def redact!
    delete_aggregator_account
    update_column(:additional_information, Redactable::REDACTION_REPLACEMENTS[:string])
    touch(:redacted_at)
  rescue => ex
    raise ex unless Rails.env.production?

    NewRelic::Agent.notice_error(ex)
    Rails.logger.error "Unable to redact PayrollAccount::Argyle Account ID #{aggregator_account_id} - #{ex.message}"
    GenericEventTracker.new.track("DataRedactionFailure", nil, { account_id: aggregator_account_id })
  end
end
