require 'rails_helper'

RSpec.describe ActivityFlow, type: :model do
  it "belongs to a CBV applicant" do
    cbv_applicant = create(:cbv_applicant)
    activity_flow = create(:activity_flow, cbv_applicant: cbv_applicant)

    expect(activity_flow.cbv_applicant).to eq(cbv_applicant)
  end

  describe "#tokenized?" do
    it "is true when the flow has an invitation" do
      flow = create(:activity_flow, activity_flow_invitation: create(:activity_flow_invitation))

      expect(flow.tokenized?).to be true
    end

    it "is false when the flow has no invitation" do
      flow = create(:activity_flow, activity_flow_invitation: nil)

      expect(flow.tokenized?).to be false
    end
  end

  describe ".flow_attributes_from_params" do
    it "sets employment_focused to true when params[:employment_focused] is truthy" do
      attrs = described_class.flow_attributes_from_params(employment_focused: "true")

      expect(attrs[:employment_focused]).to be(true)
    end

    it "sets employment_focused to false when params[:employment_focused] is falsy" do
      attrs = described_class.flow_attributes_from_params(employment_focused: "false")

      expect(attrs[:employment_focused]).to be(false)
    end

    it "defaults employment_focused to false when absent from params" do
      attrs = described_class.flow_attributes_from_params({})

      expect(attrs[:employment_focused]).to be(false)
    end
  end

  describe ".create_from_invitation" do
    let(:device_id) { "device123" }

    it "creates a flow from an invitation" do
      invitation = create(:activity_flow_invitation)

      flow = described_class.create_from_invitation(invitation, device_id)

      expect(flow).to be_persisted
      expect(flow.activity_flow_invitation).to eq(invitation)
      expect(flow.device_id).to eq(device_id)
      expect(flow.cbv_applicant).to be_present
    end

    it "uses invitation's cbv_applicant if present" do
      cbv_applicant = create(:cbv_applicant)
      invitation = create(:activity_flow_invitation, cbv_applicant: cbv_applicant)

      flow = described_class.create_from_invitation(invitation, device_id)

      expect(flow.cbv_applicant).to eq(cbv_applicant)
    end

    it "uses last_complete_month for the reporting window instead of renewal defaults" do
      invitation = create(:activity_flow_invitation, verification_range: "last_complete_month")
      flow = nil
      Timecop.freeze(Time.zone.local(2024, 3, 15)) do
        flow = described_class.create_from_invitation(invitation, device_id, reporting_window: "renewal")
      end

      expect(flow.reporting_window_months).to eq(1)
      expect(flow.reporting_months.size).to eq(1)
      expect(flow.reporting_window_range).to eq(Date.new(2024, 2, 1)..Date.new(2024, 2, 29))
      expect(flow.aggregator_lookback_days).to eq(w2: 29, gig: 29)
    end

    it "uses last_12_complete_months for the reporting window instead of renewal defaults" do
      invitation = create(:activity_flow_invitation, verification_range: "last_12_complete_months")
      flow = nil
      Timecop.freeze(Time.zone.local(2024, 3, 15)) do
        flow = described_class.create_from_invitation(invitation, device_id, reporting_window: "renewal")
      end

      expect(flow.reporting_window_months).to eq(12)
      expect(flow.reporting_months.size).to eq(12)
      expect(flow.reporting_window_range).to eq(Date.new(2023, 3, 1)..Date.new(2024, 2, 29))
      expect(flow.aggregator_lookback_days).to eq(w2: 366, gig: 366)
    end

    it "defaults employment_focused to false when absent from params" do
      invitation = create(:activity_flow_invitation)

      flow = described_class.create_from_invitation(invitation, device_id)

      expect(flow).to be_persisted
      expect(flow.employment_focused).to be(false)
    end

    it "uses invitation.employment_focused over a conflicting params[:employment_focused]" do
      invitation = create(:activity_flow_invitation, employment_focused: true)

      flow = described_class.create_from_invitation(invitation, device_id, employment_focused: "false")

      expect(flow.employment_focused).to be(true)
    end

    it "does not let params[:employment_focused] override a false invitation flag" do
      invitation = create(:activity_flow_invitation, employment_focused: false)

      flow = described_class.create_from_invitation(invitation, device_id, employment_focused: "true")

      expect(flow.employment_focused).to be(false)
    end
  end

  describe "unpaid-only invitations" do
    let(:invitation) { create(:activity_flow_invitation, unpaid_work_only: true) }

    it "persists the restriction from the invitation despite conflicting URL parameters" do
      flow = described_class.create_from_invitation(invitation, "device", unpaid_work_only: "false")

      expect(flow.reload).to be_unpaid_work_only
    end

    it "does not enable the restriction through URL parameters" do
      invitation.update!(unpaid_work_only: false)
      flow = described_class.create_from_invitation(invitation, "device", unpaid_work_only: "true")

      expect(flow.reload).not_to be_unpaid_work_only
    end

    it "preserves the restriction when resuming the flow" do
      flow = described_class.create_from_invitation(invitation, "device")
      resumed_flow = described_class.resume_or_create_from_invitation(invitation, "other-device", unpaid_work_only: "false")

      expect(resumed_flow).to eq(flow)
      expect(resumed_flow).to be_unpaid_work_only
    end
  end

  describe ".resume_or_create_from_invitation" do
    let(:device_id) { "device123" }
    let(:invitation) { create(:activity_flow_invitation) }

    it "creates a flow when the invitation has no incomplete flows" do
      flow = described_class.resume_or_create_from_invitation(invitation, device_id)

      expect(flow).to be_persisted
      expect(flow.activity_flow_invitation).to eq(invitation)
      expect(flow.device_id).to eq(device_id)
    end

    it "resumes an incomplete flow for the invitation" do
      existing_flow = create(:activity_flow, activity_flow_invitation: invitation, completed_at: nil)

      expect {
        expect(described_class.resume_or_create_from_invitation(invitation, device_id)).to eq(existing_flow)
      }.not_to change(described_class, :count)
    end

    it "resumes an incomplete flow for the invitation across devices" do
      existing_flow = create(:activity_flow, activity_flow_invitation: invitation, device_id: "other-device", completed_at: nil)

      expect(described_class.resume_or_create_from_invitation(invitation, "new-device")).to eq(existing_flow)
    end

    it "creates a new flow when the invitation only has completed flows" do
      create(:activity_flow, activity_flow_invitation: invitation, completed_at: Time.current)

      expect {
        flow = described_class.resume_or_create_from_invitation(invitation, device_id)
        expect(flow).not_to be_complete
      }.to change(described_class, :count).by(1)
    end
  end

  describe "reporting_window" do
    let(:flow) { create(:activity_flow, reporting_window_months: 2) }

    around do |example|
      Timecop.freeze(Time.zone.local(2025, 3, 15, 12, 0, 0)) { example.run }
    end

    it "ends on the last day of the last completed month" do
      expect(flow.reporting_window_range.end).to eq(Date.new(2025, 2, 28))
    end

    it "returns a range spanning the configured months" do
      expect(flow.reporting_window_range).to eq(Date.new(2025, 1, 1)..Date.new(2025, 2, 28))
    end

    it "returns a formatted display string" do
      expect(flow.reporting_window_display).to eq("January - February 2025")
    end

    it "returns a single month for a one-month reporting window" do
      flow = create(:activity_flow, reporting_window_months: 1)

      expect(flow.reporting_window_display).to eq("February 2025")
    end

    describe "#within_reporting_window?" do
      it "returns true when date range overlaps with reporting window" do
        expect(flow.within_reporting_window?(Date.new(2024, 12, 1), Date.new(2025, 1, 15))).to be true
        expect(flow.within_reporting_window?(Date.new(2025, 2, 15), Date.new(2025, 4, 1))).to be true
        expect(flow.within_reporting_window?(Date.new(2024, 12, 1), Date.new(2025, 4, 1))).to be true
      end

      it "returns false when date range does not overlap with reporting window" do
        expect(flow.within_reporting_window?(Date.new(2024, 10, 1), Date.new(2024, 12, 31))).to be false
        expect(flow.within_reporting_window?(Date.new(2025, 3, 1), Date.new(2025, 5, 1))).to be false
      end
    end
  end

  describe "#months_required_display" do
    let(:flow) { build_stubbed(:activity_flow, reporting_window_months: 2) }

    it "shows how many months can be chosen from the reporting period for an application" do
      expect(flow.months_required_display).to eq("any 2 months in the reporting period")
    end

    context "with a renewal" do
      let(:renewal_required_months) { 3 }
      let(:flow) { build_stubbed(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6, renewal_required_months: renewal_required_months) }

      it "shows how many months can be chosen from the reporting period" do
        expect(flow.months_required_display).to eq("any 3 months in the reporting period")
      end

      context "when one month is required" do
        let(:renewal_required_months) { 1 }

        it "uses the singular month" do
          expect(flow.months_required_display).to eq("any 1 month in the reporting period")
        end
      end
    end

    context "with an invitation for the last twelve complete months" do
      let(:invitation) { build_stubbed(:activity_flow_invitation, verification_range: "last_12_complete_months") }
      let(:flow) { build_stubbed(:activity_flow, activity_flow_invitation: invitation, reporting_window_months: 12) }

      it "uses renewal wording without an explicit renewal type" do
        expect(flow.months_required_display).to eq(
          I18n.t("activities.hub.months_required_any", count: flow.required_month_count)
        )
      end
    end

    context "with an invitation for the last complete month" do
      let(:invitation) { build_stubbed(:activity_flow_invitation, verification_range: "last_complete_month") }
      let(:flow) { build_stubbed(:activity_flow, activity_flow_invitation: invitation, reporting_window_type: "renewal", reporting_window_months: 1) }

      it "returns no months-required text" do
        expect(flow.months_required_display).to be_nil
      end
    end
  end

  it 'marked as complete when completed_at timestamp is set' do
    flow = create(:activity_flow, completed_at: nil)
    expect(flow).not_to be_complete

    flow.update(completed_at: Time.current)
    expect(flow).to be_complete
  end

  describe "#aggregator_lookback_days" do
    it "returns the number of days in the reporting window" do
      flow = create(:activity_flow, reporting_window_months: 2)
      expected_days = flow.reporting_window_range.to_a.size
      expect(flow.aggregator_lookback_days).to eq({ w2: expected_days, gig: expected_days })
    end
  end

  describe "#activity_month_order_oldest_first?" do
    it "returns true" do
      expect(create(:activity_flow).activity_month_order_oldest_first?).to be true
    end
  end

  describe "reporting window helpers" do
    it "returns true for renewal_reporting_window? on renewal flows" do
      flow = create(:activity_flow, reporting_window_type: "renewal")

      expect(flow.renewal_reporting_window?).to be true
    end

    it "returns false for renewal_reporting_window? on application flows" do
      flow = create(:activity_flow, reporting_window_type: "application")

      expect(flow.renewal_reporting_window?).to be false
    end
  end

  describe "#required_month_count" do
    it "returns reporting_window_months for application flows" do
      flow = create(:activity_flow, reporting_window_type: "application", reporting_window_months: 3)

      expect(flow.required_month_count).to eq(3)
    end

    it "uses a persisted override for application flows, same as renewal flows" do
      flow = create(:activity_flow, reporting_window_type: "application", reporting_window_months: 12)
      flow.set_required_month_count!(1)

      expect(flow.required_month_count).to eq(1)
    end

    it "uses the agency application required-month count for last_12_complete_months invitations" do
      stub_client_agency_config_value("sandbox", "application_required_months", 4)
      invitation = create(:activity_flow_invitation, verification_range: "last_12_complete_months")
      flow = create(:activity_flow, activity_flow_invitation: invitation, reporting_window_type: "application", reporting_window_months: 12)

      expect(flow.required_month_count).to eq(4)
    end

    it "defaults to a single required month for last_12_complete_months invitations with no agency override" do
      invitation = create(:activity_flow_invitation, verification_range: "last_12_complete_months")
      flow = create(:activity_flow, activity_flow_invitation: invitation, reporting_window_type: "application", reporting_window_months: 12)

      expect(flow.required_month_count).to eq(1)
    end

    it "does not apply the agency application required-month count to a plain application invitation" do
      stub_client_agency_config_value("sandbox", "application_required_months", 1)
      flow = create(:activity_flow, reporting_window_type: "application", reporting_window_months: 3)

      expect(flow.required_month_count).to eq(3)
    end

    it "defaults to reporting_window_months for renewal flows when no override is configured" do
      flow = create(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6)

      expect(flow.required_month_count).to eq(6)
    end

    it "uses the agency renewal required-month count for renewal flows" do
      stub_client_agency_config_value("sandbox", "renewal_required_months", 3)
      flow = create(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6)

      expect(flow.required_month_count).to eq(3)
    end

    it "prefers persisted override over agency config for renewal flows" do
      stub_client_agency_config_value("sandbox", "renewal_required_months", 4)
      flow = create(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6)
      flow.set_required_month_count!(2)

      expect(flow.required_month_count).to eq(2)
    end

    it "keeps the persisted required-month count even if agency config changes later" do
      stub_client_agency_config_value("sandbox", "renewal_required_months", 2)
      flow = create(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6)
      stub_client_agency_config_value("sandbox", "renewal_required_months", 5)

      expect(flow.required_month_count).to eq(2)
    end

    it "falls back to six months when renewal month fields are missing" do
      flow = create(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6, renewal_required_months: 6)
      flow.update_columns(reporting_window_months: nil, renewal_required_months: nil)

      expect(flow.required_month_count).to eq(6)
    end
  end

  describe "#set_reporting_window_months!" do
    it "updates reporting_window_months" do
      flow = create(:activity_flow, reporting_window_type: "renewal", reporting_window_months: 6, renewal_required_months: 6)

      flow.set_reporting_window_months!(3)

      expect(flow.reload.reporting_window_months).to eq(3)
      expect(flow.renewal_required_months).to eq(6)
    end
  end

  describe "#after_payroll_sync_succeeded" do
    let(:flow) { create(:activity_flow, reporting_window_months: 1) }
    let(:payroll_account) { create(:payroll_account, flow: flow, aggregator_account_id: "acct-1") }
    let(:report) { instance_double(Aggregators::AggregatorReports::AggregatorReport) }

    before do
      allow(report).to receive_messages(
        has_fetched?: true
      )
      allow(report).to receive(:monthly_summary_for_account)
        .with("acct-1", employment_id_filter: "emp-1")
        .and_return({})
      allow(report).to receive(:find_account_reports).with("acct-1").and_return(
        [
          double(
            employment_id_filter: "emp-1",
            employment: instance_double(Aggregators::ResponseObjects::Employment,
              employment_matching_id: "emp-1",
              employer_name: "Test Employer",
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
    end

    it "persists summaries from the report" do
      expect {
        flow.after_payroll_sync_succeeded(payroll_account, report)
      }
        .to change { flow.activity_flow_monthly_summaries.count }.by(flow.reporting_months.size)
        .and change { flow.activity_flow_employment_summaries.count }.by(1)

      expect(payroll_account.flow).to eq(flow)
    end
  end

  describe "#monthly_summaries_by_account_employer_with_fallback" do
    let(:flow) { create(:activity_flow, reporting_window_months: 1) }
    let!(:payroll_account) { create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "acct-1", draft: false) }
    let(:month_string) { flow.reporting_months.first.strftime("%Y-%m") }
    let(:mock_report) { instance_double(Aggregators::AggregatorReports::AggregatorReport) }

    before do
      allow(mock_report).to receive_messages(
        has_fetched?: true
      )
      allow(mock_report).to receive(:monthly_summary_for_account)
        .with("acct-1", employment_id_filter: "emp-1")
        .and_return(
          {
            month_string => {
              total_w2_hours: 40.0,
              total_gig_hours: 0.0,
              accrued_gross_earnings: 1000_00,
              total_mileage: 0.0,
              paystubs: [ double ]
            }
          }
        )
      allow(mock_report).to receive(:find_account_reports).with("acct-1").and_return(
        [
          double(
            employment_id_filter: "emp-1",
            employment: instance_double(Aggregators::ResponseObjects::Employment,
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

    it "returns summaries grouped by account and employer" do
      summary = flow.monthly_summaries_by_account_employer_with_fallback

      expect(payroll_account.aggregator_account_id).to eq("acct-1")
      expect(summary).to have_key("acct-1")
      expect(summary["acct-1"]).to have_key("emp-1")
      expect(summary["acct-1"]["emp-1"]).to have_key(month_string)
      expect(summary["acct-1"]["emp-1"][month_string]).to include(
        total_w2_hours: 40.0,
        accrued_gross_earnings: 1000_00,
        paychecks_count: 1
      )
    end
  end

  describe "#any_activities_added?" do
    let(:flow) do
      create(
        :activity_flow,
        volunteering_activities_count: 0,
        work_program_activities_count: 0,
        education_activities_count: 0
      )
    end

    it "returns false when flow has no activities" do
      expect(flow.any_activities_added?).to be false
    end

    it "returns false when flow only has draft activities" do
      create(:volunteering_activity, activity_flow: flow, draft: true)

      expect(flow.any_activities_added?).to be false
    end

    [
      [ :volunteering_activity, :activity_flow ],
      [ :work_program_activity, :activity_flow ],
      [ :education_activity, :activity_flow ],
      [ :employment_activity, :activity_flow ],
      [ :payroll_account, :flow ]
    ].each do |factory_name, flow_attribute|
      activity_name = factory_name.to_s.humanize.downcase

      it "returns true when flow includes a published #{activity_name}" do
        create(factory_name, flow_attribute => flow, draft: false)
        expect(flow.any_activities_added?).to be true
      end
    end
  end
end
