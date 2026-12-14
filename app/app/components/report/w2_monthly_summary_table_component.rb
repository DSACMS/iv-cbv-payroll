class Report::W2MonthlySummaryTableComponent < ViewComponent::Base
  include ReportViewHelper
  include Cbv::MonthlySummaryHelper

  attr_reader :employer_name

  def initialize(
    report,
    payroll_account,
    is_caseworker: false,
    show_footnote: true,
    show_header: true,
    is_pdf: false,
    activity_flow_labels: false,
    employment_id_filter: nil
  )
    @report = report
    @show_footnote = show_footnote
    @show_header = show_header
    @is_pdf = is_pdf
    @activity_flow_labels = activity_flow_labels
    @employment_id_filter = employment_id_filter

    # Note: payroll_account may either be the ID or the payroll_account object
    @account_id = payroll_account.class == String ? payroll_account : payroll_account.aggregator_account_id
    account_report = if @employment_id_filter.present?
                       report.find_account_reports(@account_id).find { |r| r.employment_id_filter == @employment_id_filter }
                     else
                       report.find_account_report(@account_id)
                     end
    @paystubs = account_report&.paystubs
    @employer_name = account_report&.dig(:employment, :employer_name)
    report_by_month = report.monthly_summary_for_account(@account_id, employment_id_filter: account_report&.employment_id_filter)
    @monthly_summary_data = ordered_monthly_summary_data(report_by_month, @report.flow)
    @is_caseworker = is_caseworker
  end

  def before_render
    # Note: since ViewComponents do not know about what view they are rendered in until render time,
    # the translation keys are not available until the before_render method.
    @report_data_range = @report.flow.reporting_window_display || report_data_range(@report, @account_id)
  end

  private

  def has_monthly_summary_results?
    @monthly_summary_data.present?
  end

  def payments_from_text
    if @is_caseworker
      I18n.t("components.report.monthly_summary_table.payments_from_text_caseworker", employer_name: @employer_name)
    else
      I18n.t("components.report.monthly_summary_table.payments_from_text", employer_name: @employer_name)
    end
  end

  def table_colspan
    4
  end

  def hours_header
    if @activity_flow_labels
      if @report.flow.respond_to?(:employment_focused?) && @report.flow.employment_focused?
        I18n.t("components.report.monthly_summary_table.activity.hours_worked")
      else
        I18n.t("components.report.monthly_summary_table.activity.community_engagement_hours")
      end
    else
      I18n.t("components.report.monthly_summary_table.w2.title_total_hours_worked")
    end
  end

  def show_footnote?
    @show_footnote && !@activity_flow_labels
  end

  def format_accrued_gross_earnings(month_summary)
    return I18n.t("shared.not_applicable") if month_summary[:paystubs].empty?
    format_money(month_summary[:accrued_gross_earnings])
  end

  def format_paychecks_count(month_summary)
    month_summary[:paystubs].count
  end

  def format_hours_worked(month_summary)
    return I18n.t("shared.not_applicable") if month_summary[:paystubs].empty?
    format_activity_hours(format_hours(month_summary[:total_w2_hours]))
  end

  def format_no_payments_found
    I18n.t("cbv.payment_details.show.none_found", report_data_range: @report_data_range)
  end

  def format_activity_hours(hours)
    return hours unless @activity_flow_labels

    hours.to_f == hours.to_i ? hours.to_i : hours
  end
end
