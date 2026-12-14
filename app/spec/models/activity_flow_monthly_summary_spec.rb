require "rails_helper"

RSpec.describe ActivityFlowMonthlySummary, type: :model do
  describe "#redact!" do
    it "clears persisted income fields" do
      summary = create(
        :activity_flow_monthly_summary,
        total_w2_hours: 12.5,
        total_gig_hours: 8.0,
        accrued_gross_earnings_cents: 123_45,
        total_mileage: 15.2
      )

      summary.redact!

      expect(summary.reload).to have_attributes(
        total_w2_hours: 0.0,
        total_gig_hours: 0.0,
        accrued_gross_earnings_cents: 0,
        total_mileage: 0.0,
        redacted_at: be_present
      )
    end
  end

  describe ".upsert_from_report" do
    let(:flow) { create(:activity_flow, reporting_window_months: 2) }
    let(:payroll_account) { create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-1") }
    let(:report) { instance_double(Aggregators::AggregatorReports::AggregatorReport) }
    let(:range) { flow.reporting_window_range }
    let(:month_1_key) { range.begin.strftime("%Y-%m") }
    let(:month_2_key) { (range.begin + 1.month).strftime("%Y-%m") }

    before { allow(report).to receive(:has_fetched?).and_return(true) }

    it "persists one row per reporting month and fills missing months with zeros" do
      allow(report).to receive(:find_account_reports).with("acct-1").and_return([ double(employment_id_filter: nil) ])
      allow(report).to receive(:monthly_summary_for_account).with("acct-1", employment_id_filter: nil).and_return(
        month_1_key => {
          total_w2_hours: 40.0,
          total_gig_hours: 10.0,
          accrued_gross_earnings: 250_00,
          total_mileage: 12.5
        }
      )

      described_class.upsert_from_report(activity_flow: flow, payroll_account: payroll_account, report: report)

      summaries = described_class.where(activity_flow: flow, payroll_account: payroll_account).order(:month)
      expect(summaries.length).to eq(2)

      expect(summaries.first).to have_attributes(
        month: range.begin.beginning_of_month,
        total_w2_hours: 40.0,
        total_gig_hours: 10.0,
        accrued_gross_earnings_cents: 250_00,
        total_mileage: 12.5,
        paychecks_count: 0
      )

      expect(summaries.second).to have_attributes(
        month: (range.begin + 1.month).beginning_of_month,
        total_w2_hours: 0.0,
        total_gig_hours: 0.0,
        accrued_gross_earnings_cents: 0,
        total_mileage: 0.0,
        paychecks_count: 0
      )
    end
  end

  describe ".by_account_with_fallback" do
    let(:flow) { create(:activity_flow, reporting_window_months: 1) }
    let!(:payroll_account) { create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-1") }

    context "when complete persisted data exists" do
      before do
        flow.reporting_months.each do |month|
          create(:activity_flow_monthly_summary,
            activity_flow: flow,
            payroll_account: payroll_account,
            employment_id: "emp-1",
            month: month.beginning_of_month,
            total_w2_hours: 40.0,
            accrued_gross_earnings_cents: 100_00)
        end
      end

      it "returns persisted data without fetching from the aggregator" do
        allow(AggregatorReportFetcher).to receive(:new).and_raise("should not fetch")

        result = described_class.by_account_with_fallback(activity_flow: flow)

        expect(result.keys).to eq([ "acct-1" ])
        month_key = flow.reporting_months.first.strftime("%Y-%m")
        expect(result["acct-1"]["emp-1"][month_key]).to include(
          total_w2_hours: 40.0,
          accrued_gross_earnings: 100_00
        )
      end
    end

    context "when persisted data is incomplete" do
      let(:month_key) { flow.reporting_months.first.strftime("%Y-%m") }
      let(:mock_report) { instance_double(Aggregators::AggregatorReports::AggregatorReport) }

      before do
        allow(mock_report).to receive_messages(
          has_fetched?: true
        )
        allow(mock_report).to receive(:monthly_summary_for_account).with("acct-1", employment_id_filter: "emp-1").and_return(
          month_key => {
            total_w2_hours: 10.0,
            total_gig_hours: 0.0,
            accrued_gross_earnings: 50_00,
            total_mileage: 0.0
          }
        )
        allow(mock_report).to receive(:find_account_reports).with("acct-1").and_return(
          [
            double(
              employment_id_filter: "emp-1",
              employment: double(
                employment_matching_id: "emp-1",
                employer_name: "Fetched Employer",
                employment_type: :w2,
                employer_phone_number: nil,
                employer_address: nil,
                status: nil,
                start_date: nil,
                termination_date: nil
              ),
              income: nil
            )
          ]
        )
        allow(AggregatorReportFetcher).to receive(:new).with(flow).and_return(double(report: mock_report))
      end

      it "falls back to fetching and returns the fetched data" do
        result = described_class.by_account_with_fallback(activity_flow: flow)

        expect(result["acct-1"]["emp-1"][month_key]).to include(
          accrued_gross_earnings: 50_00
        )
      end

      it "persists summary rows for each reporting month" do
        described_class.by_account_with_fallback(activity_flow: flow)

        expect(flow.activity_flow_monthly_summaries.where(payroll_account: payroll_account).count)
          .to eq(flow.reporting_months.size)
      end
    end

    context "when there are multiple synced payroll accounts" do
      let(:flow) { create(:activity_flow, reporting_window_months: 2) }
      let(:month_keys) { flow.reporting_months.map { |m| m.strftime("%Y-%m") } }
      let(:mock_report) { instance_double(Aggregators::AggregatorReports::AggregatorReport) }

      before do
        create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-1")
        create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-2")
        month_data = month_keys.index_with { { accrued_gross_earnings: 100_00 } }
        allow(mock_report).to receive_messages(has_fetched?: true)
        allow(mock_report).to receive(:monthly_summary_for_account).and_return(month_data)
        allow(mock_report).to receive(:find_account_reports) do
          [
            double(
              employment_id_filter: "emp-1",
              employment: double(
                employment_matching_id: "emp-1",
                employer_name: "Employer",
                employment_type: :w2,
                employer_phone_number: nil,
                employer_address: nil,
                status: nil,
                start_date: nil,
                termination_date: nil
              ),
              income: nil
            )
          ]
        end
        allow(AggregatorReportFetcher).to receive(:new).with(flow).and_return(double(report: mock_report))
      end

      it "persists complete cached rows for both the first and second job" do
        result = described_class.by_account_with_fallback(activity_flow: flow)

        [ "acct-1", "acct-2" ].each do |account_id|
          expect(result[account_id].keys).to eq([ "emp-1" ])
          month_keys.each do |month_key|
            expect(result[account_id]["emp-1"][month_key][:accrued_gross_earnings]).to be > 0
          end
        end
      end
    end

    context "when a draft payroll account has persisted summaries" do
      let!(:draft_account) do
        create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "draft-acct", draft: true)
      end

      before do
        flow.reporting_months.each do |month|
          create(:activity_flow_monthly_summary,
            activity_flow: flow,
            payroll_account: payroll_account,
            month: month.beginning_of_month,
            total_w2_hours: 40.0,
            accrued_gross_earnings_cents: 100_00)

          create(:activity_flow_monthly_summary,
            activity_flow: flow,
            payroll_account: draft_account,
            month: month.beginning_of_month,
            total_w2_hours: 50.0,
            accrued_gross_earnings_cents: 200_00)
        end
      end

      it "excludes the draft account's data from the returned summaries" do
        allow(AggregatorReportFetcher).to receive(:new).and_raise("should not fetch")
        result = described_class.by_account_with_fallback(activity_flow: flow)

        expect(result.keys).to eq([ "acct-1" ])
        expect(result).not_to have_key("draft-acct")
      end
    end

    context "when there is no report available" do
      before do
        allow(AggregatorReportFetcher).to receive(:new).with(flow).and_return(double(report: nil))
      end

      it "returns an empty hash" do
        expect(described_class.by_account_with_fallback(activity_flow: flow)).to eq({})
      end
    end
  end

  describe ".load_complete_summary_data" do
    let(:flow) { create(:activity_flow, reporting_window_months: 1) }
    let(:month) { flow.reporting_months.first.beginning_of_month }

    context "with two payroll accounts, one with employments, one without" do
      let!(:account_with_emp) { create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-1") }

      before do
        # Create a selected employment for only one account
        create(:activity_flow_employment_summary,
               activity_flow: flow,
               payroll_account: account_with_emp,
               employment_id: "emp-1",
               selected: true)

        # Create monthly summaries only for the account with employment
        create(:activity_flow_monthly_summary,
               activity_flow: flow,
               payroll_account: account_with_emp,
               employment_id: "emp-1",
               month: month)

        create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-2")
      end

      it "returns nil because data for the second account is missing" do
        # This is the expected behavior. If it's buggy, it might return a non-nil hash
        # because expected_count might only be (1 employment * 1 month) = 1.
        # And we have 1 row.
        expect(described_class.load_complete_summary_data(activity_flow: flow)).to be_nil
      end
    end
  end
end
