# frozen_string_literal: true

class ActivityPdfReport
  EMPTY_INCOME_SUMMARY = {
    accrued_gross_earnings: 0,
    paychecks_count: 0,
    total_gig_hours: 0,
    total_mileage: 0,
    total_w2_hours: 0
  }.freeze

  EmploymentEntry = Struct.new(:source, :record, :employment_id, keyword_init: true) do
    def payroll?
      source == :payroll
    end
  end

  EducationEntry = Struct.new(:activity, :school_name, :enrollment_terms, :comments, :documents, keyword_init: true)

  attr_reader :flow, :report_created_at

  def initialize(flow:, caseworker:, report_created_at: Time.current)
    @flow = flow
    @caseworker = caseworker
    @report_created_at = report_created_at
  end

  def caseworker?
    @caseworker
  end

  def agency_name
    I18n.t("shared.agency_full_name.#{flow.cbv_applicant.client_agency_id}")
  end

  def client_name
    applicant = flow.cbv_applicant
    [ applicant.first_name, applicant.middle_name, applicant.last_name ].compact_blank.join(" ").presence
  end

  def employment_entries
    @employment_entries ||= (
      payroll_accounts.flat_map do |account|
        employment_summaries = flow.activity_flow_employment_summaries.where(payroll_account: account)
        selected_summaries = employment_summaries.where(selected: true)
        summaries = selected_summaries.any? ? selected_summaries : employment_summaries

        if summaries.any?
          summaries.map do |summary|
            EmploymentEntry.new(source: :payroll, record: account, employment_id: summary.employment_id)
          end
        else
          [ EmploymentEntry.new(source: :payroll, record: account) ]
        end
      end +
      employment_activities.map { |activity| EmploymentEntry.new(source: :self_attested, record: activity) }
    ).sort_by { |entry| entry.record.created_at }
  end

  def education_entries
    @education_entries ||= education_activities.flat_map do |activity|
      documents = document_names_for(activity)

      if activity.fully_self_attested?
        EducationEntry.new(
          activity: activity,
          school_name: activity.school_name,
          enrollment_terms: [],
          comments: activity.additional_comments,
          documents: documents
        )
      else
        term_groups = grouped_enrollment_terms(activity)
        term_groups = [ [] ] if term_groups.empty?

        term_groups.map do |terms|
          EducationEntry.new(
            activity: activity,
            school_name: terms.first&.school_name || activity.review_description_school_names,
            enrollment_terms: terms,
            comments: activity.additional_comments,
            documents: documents
          )
        end
      end
    end
  end

  def community_service_activities
    @community_service_activities ||= flow.volunteering_activities.published.order(:created_at)
  end

  def work_program_activities
    @work_program_activities ||= flow.work_program_activities.published.order(:created_at)
  end

  def included_activity_types
    types = []
    types << :employment if employment_entries.any?
    types << :education if education_entries.any?
    types << :community_service if community_service_activities.any?
    types << :work_programs if work_program_activities.any?
    types
  end

  def employment_summary_for(entry)
    account_id = entry.record.aggregator_account_id
    summaries = employment_summaries.fetch(account_id, [])

    if entry.employment_id.present?
      Array.wrap(summaries).find { |s| s[:employment_id] == entry.employment_id } || {}
    else
      Array.wrap(summaries).first || {}
    end
  end

  def monthly_income_summaries_for(entry)
    payroll_account = entry.is_a?(EmploymentEntry) ? entry.record : entry
    account_id = payroll_account.aggregator_account_id
    summaries_by_account = monthly_income_summaries.fetch(account_id, {})

    summaries = if entry.is_a?(EmploymentEntry) && entry.employment_id.present?
                  summaries_by_account[entry.employment_id] || {}
                elsif entry.is_a?(PayrollAccount) && entry.type == "pinwheel"
                  summaries_by_account[nil] || {}
                elsif entry.is_a?(PayrollAccount) && entry.type == "argyle"
                  # Argyle accounts shouldn't reach this condition--let's raise and monitor just in case during the transition something funny happens
                  raise "Argyle account #{account_id} has no employment ID"
                else
                  summaries_by_account
                end

    flow.reporting_months.map do |month|
      [ month.beginning_of_month, summaries.fetch(month.strftime("%Y-%m"), EMPTY_INCOME_SUMMARY) ]
    end
  end

  def payroll_details_for(entry)
    payroll_account = entry.record
    @payroll_details ||= {}
    cache_key = "#{payroll_account.id}_#{entry.employment_id}"
    return @payroll_details[cache_key] if @payroll_details.key?(cache_key)

    report = detailed_income_report
    account_id = payroll_account.aggregator_account_id
    details = report.find_account_reports(account_id).find do |ar|
      entry.employment_id.nil? || ar.employment_id_filter == entry.employment_id
    end

    details.paystubs = details.paystubs.select { |paystub| paystub_in_reporting_window?(paystub) } if details
    @payroll_details[cache_key] = details
  end

  def activity_month_records(records, months: flow.reporting_months)
    records_by_month = records.index_by { |record| record.month.beginning_of_month }

    months.map do |month|
      month = month.beginning_of_month
      [ month, records_by_month[month] ]
    end
  end

  def document_names_for(activity)
    documents_for(activity).map do |document|
      caseworker? ? document.file_name : document.attachment.filename.to_s
    end
  end

  private

  def documents_for(activity)
    documents_by_activity.fetch(activity, [])
  end

  def documents_by_activity
    @documents_by_activity ||= activity_documents.group_by(&:activity)
  end

  def grouped_enrollment_terms(activity)
    terms = activity.nsc_enrollment_terms
      .select { |term| term.within_reporting_window?(flow.reporting_window_range) }
      .sort_by { |term| [ term.term_begin, term.term_end ] }

    terms.group_by { |term| term.school_name.to_s.strip.downcase }.values
  end

  def education_activities
    @education_activities ||= flow.education_activities.published.order(:created_at).reject do |activity|
      activity.validated? && activity.nsc_enrollment_terms.none?
    end
  end

  def paystub_in_reporting_window?(paystub)
    pay_date = paystub.pay_date
    return false unless pay_date

    flow.reporting_window_range.cover?(Date.parse(pay_date))
  end

  def detailed_income_report
    return @detailed_income_report if defined?(@detailed_income_report)

    @detailed_income_report = AggregatorReportFetcher.new(flow).report
  end

  def payroll_accounts
    @payroll_accounts ||= flow.payroll_accounts.published.select { |pa| pa.sync_succeeded? || pa.sync_in_progress? }
  end

  def employment_activities
    @employment_activities ||= flow.employment_activities.published
  end

  def employment_summaries
    @employment_summaries ||= flow.employment_summaries_by_account_with_fallback
  end

  def monthly_income_summaries
    @monthly_income_summaries ||= flow.monthly_summaries_by_account_with_fallback
  end

  def activity_documents
    @activity_documents ||= ActivityDocumentsService.new(flow).all
  end
end
