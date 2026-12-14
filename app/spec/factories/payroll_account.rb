FactoryBot.define do
  factory :payroll_account, class: "PayrollAccount" do
    association :flow, factory: :cbv_flow
    aggregator_account_id { SecureRandom.uuid }
    supported_jobs { %w[income paystubs employment identity] }
    type { "pinwheel" }
    synchronization_status { :in_progress }

    # Factory bot needs this to instantiate the proper subclass
    # @see https://stackoverflow.com/questions/57504422/how-to-make-factorybot-return-the-right-sti-sub-class
    initialize_with { PayrollAccount.sti_class_for(type).new }

    transient do
      # Use this to create a test case where a job has failed to sync for a
      # PayrollAccount.
      with_errored_jobs { %w[] }
      with_employment_id { nil }
    end

    trait :pinwheel_fully_synced do
      type { "pinwheel" }
      synchronization_status { :succeeded }

      after(:build) do |payroll_account, evaluator|
        payroll_account.supported_jobs.each do |job|
          event_name = PayrollAccount::Pinwheel::JOBS_TO_WEBHOOK_EVENTS[job]

          payroll_account.webhook_events << build(
            :webhook_event,
            event_name: event_name,
            event_outcome: evaluator.with_errored_jobs.include?(job) ? "error" : "success"
          )
        end
        if payroll_account.necessary_jobs_succeeded?
          payroll_account.synchronization_status = :succeeded
        else
          payroll_account.synchronization_status = :failed
        end
      end
    end

    # Add new trait for Argyle PayrollAccounts
    trait :argyle do
      type { "argyle" }
      supported_jobs { Aggregators::Webhooks::Argyle.get_supported_jobs }
    end

    trait :argyle_bob do
      argyle_fully_synced

      aggregator_account_id { "019571bc-2f60-3955-d972-dbadfe0913a8" }
    end

    trait :argyle_sync_in_progress do
      argyle

      after(:build) do |payroll_account, _|
        payroll_account.synchronization_status = :in_progress
      end
    end

    trait :argyle_fully_synced do
      argyle

      after(:build) do |payroll_account, evaluator|
        payroll_account.supported_jobs.each do |job|
          payroll_account.webhook_events << build(
            :webhook_event,
            event_name: Aggregators::Webhooks::Argyle::EVENT_NAMES_BY_JOB[job].first,
            event_outcome: evaluator.with_errored_jobs.include?(job) ? "error" : "success"
          )
        end

        if payroll_account.necessary_jobs_succeeded?
          payroll_account.synchronization_status = :succeeded
          if payroll_account.flow.is_a?(ActivityFlow) && payroll_account.activity_flow_employment_summaries.empty?
            create(:activity_flow_employment_summary,
              payroll_account: payroll_account,
              activity_flow: payroll_account.flow,
              employment_id: evaluator.with_employment_id)
          end
        else
          payroll_account.synchronization_status = :failed
        end

        if payroll_account.flow.is_a?(ActivityFlow) && payroll_account.activity_flow_employment_summaries.empty?
          create(:activity_flow_employment_summary,
                 payroll_account: payroll_account,
                 activity_flow: payroll_account.flow)
        end
      end
    end

    trait :argyle_system_error_encountered do
      argyle

      after(:build) do |payroll_account, evaluator|
        payroll_account.synchronization_status = :failed
        payroll_account.webhook_events << build(
          :webhook_event,
          event_name: "accounts.updated",
          event_outcome: "error"
        )
      end
    end
  end
end
