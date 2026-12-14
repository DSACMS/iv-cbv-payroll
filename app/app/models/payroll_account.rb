class PayrollAccount < ApplicationRecord
  def self.sti_name
    # "PayrollAccount::Pinwheel" => "pinwheel"
    name.demodulize.underscore
  end

  def self.sti_class_for(type_name)
    # "pinwheel" => PayrollAccount::Pinwheel
    PayrollAccount.const_get(type_name.capitalize)
  end

  belongs_to :flow, polymorphic: true
  validates :flow, presence: true
  has_many :webhook_events, dependent: :destroy
  has_many :activity_flow_monthly_summaries, dependent: :destroy
  has_many :activity_flow_employment_summaries, dependent: :destroy

  enum :data_source, { self_attested: "self_attested", validated: "validated" }, default: :validated

  enum :synchronization_status, {
    unknown: "unknown", # defines the method: sync_unknown?
    in_progress: "in_progress", # defines the method: sync_in_progress?
    succeeded: "succeeded", # defines the method: sync_succeeded?
    failed: "failed" # defines the method: sync_failed?
  }, prefix: "sync"

  scope :published, -> { where(draft: false) }

  def publish!
    update!(draft: false)
  end

  # Returns whether the sync process is entirely finished, including both
  # aggregator sync and application-level data processing.
  #
  # To determine whether the sync was ultimately successful, use the value of
  # the `synchronization_status` column (via `sync_succeeded?`).
  def has_fully_synced?
    raise NotImplementedError
  end

  # This signifies that the aggregator has finished sending data, but does not
  # necessarily mean that our application has finished processing it (e.g.
  # generating summaries).
  def has_received_all_webhooks?
    raise NotImplementedError
  end

  # Returns whether the job was successful.
  def job_succeeded?(job)
    raise NotImplementedError
  end

  # Returns the status of the job. Valid return values are:
  #   :unsupported - The job is not supported for this account.
  #   :succeeded   - The job completed successfully.
  #   :failed      - The job completed with an error.
  #   :in_progress - The job has not yet completed.
  def job_status(job)
    raise NotImplementedError
  end

  # Returns whether the minimal set of webhooks succeeded.
  #
  # This is an early way to bail out of even fetching the report if we know the
  # data is not going to be present.
  def necessary_jobs_succeeded?
    raise NotImplementedError
  end

  # Redact data associated with this PayrollAccount when triggered by the
  # DataRetentionService.
  def redact!
    raise NotImplementedError
  end

  def additional_information=(value)
    super(ActionController::Base.helpers.sanitize(value))
  end

  private

  def find_webhook_event(event_name, event_outcome = nil)
    webhook_events.find do |webhook_event|
      webhook_event.event_name == event_name &&
        (event_outcome.nil? || webhook_event.event_outcome == event_outcome.to_s)
    end
  end
end
