# This is an abstract class that should be inherited by all aggregator report classes.
module Aggregators::AggregatorReports
  class AggregatorReport
    include Cbv::MonthlySummaryHelper

    class NoMatchingEmploymentError < StandardError; end

    attr_accessor :payroll_accounts, :identities, :incomes, :employments, :gigs, :paystubs, :has_fetched, :fetched_days, :reporting_date_range

    def initialize(payroll_accounts: [], days_to_fetch_for_w2: nil, days_to_fetch_for_gig: nil, reporting_date_range: nil)
      @has_fetched = false
      @payroll_accounts = payroll_accounts
      @identities = []
      @incomes = []
      @employments = []
      @paystubs = []
      @gigs = []
      @days_to_fetch_for_w2 = days_to_fetch_for_w2
      @days_to_fetch_for_gig = days_to_fetch_for_gig
      @fetched_days = days_to_fetch_for_w2
      @reporting_date_range = reporting_date_range
    end

    def fetch
      return false unless is_ready_to_fetch?
      fetch_report_data
    end

    def has_fetched?
      @has_fetched
    end

    def flow
      @payroll_accounts.first.flow
    end

    def is_ready_to_fetch?
      @payroll_accounts.all? do |payroll_account|
        payroll_account.has_received_all_webhooks?
      end
    end

    def fetch_report_data
      begin
        all_successful = true
        @payroll_accounts.each do |payroll_account|
          fetch_report_data_for_account(payroll_account)
        end
      rescue StandardError => e
        Rails.logger.error("Report Fetch Error: #{e.message}")
        all_successful = false
      end
      @has_fetched = all_successful
    end

    AccountReportStruct = Struct.new(:identity, :income, :employment, :paystubs, :gigs, :employment_id_filter)
    def find_account_report(account_id)
      find_account_reports(account_id).first
    end

    def find_account_reports(account_id)
      begin
        relevant_employments = pick_employments(@employments, account_id)
      rescue NoMatchingEmploymentError
        Rails.logger.warn("Skipping account #{account_id}: No relevant employments found")
        return []
      end

      relevant_employments.map do |employment|
        employment_id_filter = employment&.employment_matching_id
        employment_filter = employment_filter_for(account_id, employment_id_filter)

        AccountReportStruct.new(
          @identities.filter(&employment_filter).first,
          @incomes.filter(&employment_filter).first,
          employment,
          @paystubs.filter(&employment_filter),
          @gigs.filter(&employment_filter),
          employment_id_filter
        )
      end
    end

    def monthly_summary_for_account(account_id, employment_id_filter: nil)
      summary = summarize_by_month
      if employment_id_filter.present?
        summary["#{account_id}_#{employment_id_filter}"] || summary[account_id]
      else
        summary[account_id]
      end
    end

    def income_report
      {
        has_other_jobs: flow.has_other_jobs,
        employments: income_report_employments
      }
    end

    def income_report_employments(employment_id_filters: [], reporting_window_range: nil)
      summary_collection = summarize_by_employer
      summary_collection.filter_map do |report_key, summary|
        next if employment_id_filters.any? && !employment_id_filters.include?(summary[:employment_id_filter])

        cbv_flow = flow
        payroll_account = cbv_flow.payroll_accounts.find do |account|
          account.aggregator_account_id == summary_collection.account_id_for(report_key)
        end

        paystubs = summary[:paystubs] || []
        if reporting_window_range.present?
          paystubs = paystubs.select do |paystub|
            pay_date = paystub.pay_date&.to_date
            pay_date && reporting_window_range.cover?(pay_date)
          end
        end

        {
          applicant_full_name: summary[:identity]&.full_name,
          applicant_ssn: summary[:identity]&.ssn,
          applicant_extra_comments: payroll_account&.additional_information,
          employer_name: summary[:employment]&.employer_name,
          employer_phone: summary[:employment]&.employer_phone_number,
          employer_address: summary[:employment]&.employer_address,
          employment_status: summary[:employment]&.status,
          employment_type: summary[:employment]&.employment_type&.to_s,
          employment_start_date: summary[:employment]&.start_date,
          employment_end_date: summary[:employment]&.termination_date,
          pay_frequency: summary[:income]&.pay_frequency,
          compensation_amount: summary[:income]&.compensation_amount,
          compensation_unit: summary[:income]&.compensation_unit,
          paystubs: paystubs.map do |paystub|
            {
              pay_date: paystub.pay_date,
              pay_period_start: paystub.pay_period_start,
              pay_period_end: paystub.pay_period_end,
              pay_gross: paystub.gross_pay_amount || 0,
              gross_pay_list: (paystub.earnings || []).filter_map do |earning|
                next if earning.amount.nil?

                {
                  type: earning.category,
                  amount: earning.amount
                }
              end,
              pay_gross_ytd: paystub.gross_pay_ytd,
              pay_net: paystub.net_pay_amount,
              hours_paid: paystub.hours,
              deductions: (paystub.deductions || []).map(&:to_h)
            }
          end
        }
      end
    end

    def summarize_by_employer
      EmployerSummary.new(self)
    end

    class EmployerSummary
      include Enumerable

      def initialize(report)
        @report = report
        @summary_hash = generate_summary_hash
      end

      def each(&block)
        @summary_hash.each(&block)
      end

      def [](key)
        @summary_hash[key]
      end

      def keys
        @summary_hash.keys
      end

      def each_with_index(&block)
        @summary_hash.each_with_index(&block)
      end

      def filter_map(&block)
        @summary_hash.filter_map(&block)
      end

      def any?
        @summary_hash.any?
      end

      def empty?
        @summary_hash.empty?
      end

      def size
        @summary_hash.size
      end

      def values
        @summary_hash.values
      end

      def account_id_for(report_key)
        summary = self[report_key]
        return report_key if summary.nil?

        summary[:employment_id_filter].present? ? report_key.split("_").first : report_key
      end

      private

      def generate_summary_hash
        @report.payroll_accounts.each_with_object({}) do |payroll_account, hash|
          account_id = payroll_account.aggregator_account_id
          account_reports = @report.find_account_reports(account_id)

          account_reports.each do |account_report|
            report_key = if account_reports.size > 1 && account_report.employment_id_filter.present?
                           "#{account_id}_#{account_report.employment_id_filter}"
                         else
                           account_id
                         end

            has_income_data = payroll_account.job_succeeded?("income")
            has_employment_data = payroll_account.job_succeeded?("employment")
            has_identity_data = payroll_account.job_succeeded?("identity")
            has_paystubs_data = payroll_account.job_succeeded?("paystubs")

            hash[report_key] ||= {
              total: account_report.paystubs.sum { |paystub| paystub.gross_pay_amount || 0 },
              has_income_data: has_income_data,
              has_employment_data: has_employment_data,
              has_identity_data: has_identity_data,
              employment: has_employment_data ? account_report.employment : nil,
              income: has_income_data ? account_report.income : nil,
              identity: has_identity_data ? account_report.identity : nil,
              paystubs: has_paystubs_data ? account_report.paystubs : nil,
              gigs: account_report.gigs,
              employment_id_filter: account_report.employment_id_filter
            }
          end
        end
      end
    end

    def report_account_name
    end

    def summarize_by_month(from_date: nil, to_date: nil)
      from_date = parse_date_safely(self.from_date) if from_date.nil?
      to_date = parse_date_safely(self.to_date) if to_date.nil?

      @payroll_accounts
        .each_with_object({}) do |payroll_account, hash|
          account_id = payroll_account.aggregator_account_id
          account_reports = find_account_reports(account_id)

          account_reports.each do |account_report|
            report_key = if account_reports.size > 1 && account_report.employment_id_filter.present?
                           "#{account_id}_#{account_report.employment_id_filter}"
                         else
                           account_id
                         end

            paystubs = account_report.paystubs
            gigs = account_report.gigs
            extracted_dates = extract_dates(paystubs, gigs)
            months = unique_months(extracted_dates)

            # Group paystubs and gigs by month
            hash[report_key] ||= months.each_with_object({}) do |month, result|
              month_string = month.strftime("%Y-%m")
              month_beginning = month.beginning_of_month
              month_end = month.end_of_month

              paystubs_in_month = paystubs.select { |paystub| parse_date_safely(paystub.pay_date)&.between?(month_beginning, month_end) }
              gigs_in_month = gigs.select { |gig| parse_date_safely(gig.end_date)&.between?(month_beginning, month_end) }
              extracted_dates_in_month = extract_dates(paystubs_in_month, gigs_in_month)

              result[month_string] = {
                paystubs: paystubs_in_month,
                gigs: gigs_in_month,
                accrued_gross_earnings: paystubs_in_month.sum { |paystub| paystub.gross_pay_amount || 0 },
                total_gig_hours: gigs_in_month.sum { |gig| gig.hours || 0 },
                total_w2_hours: paystubs_in_month.sum { |paystub| paystub.hours.to_f },
                total_mileage: total_miles(gigs_in_month),
                partial_month_range: partial_month_details(month, extracted_dates_in_month, from_date, to_date)
              }
            end
          end
        end
    end

    def total_miles(gigs)
      gigs.sum { |g| g.mileage || 0 }
    end

    def total_gross_income
      @paystubs.reduce(0) { |sum, paystub| sum + (paystub.gross_pay_amount || 0) }
    end

    def days_since_last_paydate
      latest_paystub_date = paystubs.map(&:pay_date).compact.map { |pay_date| Date.parse(pay_date) }.max
      return nil if latest_paystub_date.nil?
      (Date.current - latest_paystub_date).to_i
    end

    def from_date
      # For Activity flows, use the reporting_date_range start date directly
      return @reporting_date_range.begin if @reporting_date_range.present?

      @fetched_days.days.ago.to_date
    end

    def to_date
      # For Activity flows, use the reporting_date_range end date directly
      return @reporting_date_range.end if @reporting_date_range.present?

      # Use the CBV flow as the basis for the end of the report range, as it
      # reflects the actual time that the user was completing the flow (as
      # opposed to the invitation, which they could have been sitting on for
      # many days.)
      flow.created_at.to_date
    end

    def fetched_days_for_account(account_id)
      begin
        account_employment = pick_employment(@employments, account_id)
      rescue NoMatchingEmploymentError => e
        return @fetched_days
      end
      return @fetched_days unless account_employment

      case account_employment.employment_type
      when :gig
        @days_to_fetch_for_gig
      when :w2
        @days_to_fetch_for_w2
      else
        @fetched_days
      end
    end

    private

    def employment_filter_for(account_id, employment_id_filter)
      # Create a filter that filters any entities that don't match the account id and the employment id.
      # If the entity doesn't have an employment id, allow it (eg for Pinwheel)
      lambda do |item|
        item.account_id == account_id &&
          (item.employment_id.nil? || item.employment_id == employment_id_filter)
      end
    end

    def pick_employments(employments, account_id)
      # In Argyle, the employments endpoint can return more than one employment.
      # This method chooses the employment we want to use. Later, we must filter related
      # data sets to make sure we're only using ones that match the employment ID we chose here.
      relevant_employments = employments.select { |e| e[:account_id] == account_id }
      if relevant_employments.empty?
        Rails.logger.error("No employments found that match account_id #{account_id} out of #{employments.count} employments")
        raise NoMatchingEmploymentError, "No employments found that match account_id #{account_id}"
      end

      # For Activity flows, we want to return ALL employments so they can be summarized by employer.
      # For other flows (like CBV), we still want the "latest" one for some UI displays,
      # but even then we're moving towards pluralization.
      return relevant_employments if flow.is_a?(ActivityFlow)

      # Pick the employment with the latest update when considering the start_date,
      # terminated_at, and any related paystub's pay_date properties.
      chosen = relevant_employments.max_by do |emp|
        relevant_paystubs = @paystubs.select { |p| p[:employment_id] == (emp.respond_to?(:employment_matching_id) ? emp.employment_matching_id : emp[:employment_matching_id]) }
        all_dates = [
                      emp.respond_to?(:start_date) ? emp.start_date : emp[:start_date],
                      emp.respond_to?(:termination_date) ? emp.termination_date : emp[:termination_date]
                    ] + relevant_paystubs.map { |p| p[:pay_date] }

        # In case an employment has no non-nil dates, default to something really early.
        all_dates.compact.max || "1900-01-01"
      end

      [ chosen ]
    end

    def pick_employment(employments, account_id)
      pick_employments(employments, account_id).first
    end
  end
end
