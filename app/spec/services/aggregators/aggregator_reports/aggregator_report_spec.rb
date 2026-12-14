require 'rails_helper'

RSpec.describe Aggregators::AggregatorReports::AggregatorReport, type: :service do
  context 'for pinwheel reports' do
    let(:report) { build(:pinwheel_report, :with_pinwheel_account) }

    describe '#total_gross_income' do
      it 'handles nil gross_pay_amount values' do
        report.paystubs = [
          Aggregators::ResponseObjects::Paystub.new(gross_pay_amount: 100),
          Aggregators::ResponseObjects::Paystub.new(gross_pay_amount: nil)
        ]

        expect { report.total_gross_income }.not_to raise_error
        expect(report.total_gross_income).to eq(100)
      end
    end

    describe '#summarize_by_employer' do
      it "returns nil for income, employment & identity when job succeeds but no data found" do
        account_id = report.payroll_accounts.first.aggregator_account_id

        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("income").and_return(false)
        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("employment").and_return(true)
        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("paystubs").and_return(false)
        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("identity").and_return(false)

        summary = report.summarize_by_employer
        expect(summary[account_id][:income]).to be_nil
        expect(summary[account_id][:identity]).to be_nil
        expect(summary[account_id][:has_employment_data]).to be_truthy
      end

      it "returns nil for income, employment & identity when job fails" do
        account_id = report.payroll_accounts.first.aggregator_account_id

        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("income").and_return(false)
        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("employment").and_return(false)
        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("paystubs").and_return(false)
        allow(report.payroll_accounts.first).to receive(:job_succeeded?).with("identity").and_return(false)

        summary = report.summarize_by_employer
        expect(summary[account_id][:income]).to be_nil
        expect(summary[account_id][:employment]).to be_nil
        expect(summary[account_id][:identity]).to be_nil
        expect(summary[account_id][:has_employment_data]).to be_falsy
      end
    end
  end

  context 'for argyle reports' do
    include ArgyleApiHelper
    include Aggregators::ResponseObjects
    include ActiveSupport::Testing::TimeHelpers

    let(:account) { "01959b15-8b7f-5487-212d-2c0f50e3ec96" }
    let!(:payroll_account) do
      create(:payroll_account, :argyle_fully_synced, aggregator_account_id: account)
    end
    let(:days_ago_to_fetch) { 90 }
    let(:days_ago_to_fetch_for_gig) { 90 }
    let(:today) { Date.today }
    let(:argyle_service) { Aggregators::Sdk::ArgyleService.new(:sandbox) }

    let(:identities_json) { argyle_load_relative_json_file('busy_joe', 'request_identity.json') }
    let(:employments_json) { argyle_load_relative_json_file('busy_joe', 'request_employment.json') }
    let(:paystubs_json) { argyle_load_relative_json_file('busy_joe', 'request_paystubs.json') }
    let(:account_json) { argyle_load_relative_json_file('busy_joe', 'request_accounts.json') }

    before do
      allow(argyle_service).to receive_messages(fetch_identities_api: identities_json, fetch_employments_api: employments_json, fetch_paystubs_api: paystubs_json, fetch_account_api: account_json, fetch_gigs_api: nil)
    end

    around do |ex|
      Timecop.freeze(today, &ex)
    end

    describe '#summarize_by_employer' do
      let(:argyle_report) do
        Aggregators::AggregatorReports::ArgyleReport.new(
          payroll_accounts: [ payroll_account ],
          argyle_service: argyle_service,
          days_to_fetch_for_w2: days_ago_to_fetch,
          days_to_fetch_for_gig: days_ago_to_fetch_for_gig
        )
      end

      context 'when employments are not found' do
        it 'income_report does not crash when no matching employment' do
          cbv_flow = create(:cbv_flow, has_other_jobs: false)
          payroll_account.flow = cbv_flow

          # Override all mocks to return empty data
          allow(argyle_service).to receive_messages(
            fetch_employments_api: { "results" => [] },
            fetch_paystubs_api: { "results" => [] },
            fetch_identities_api: { "results" => [] },
            fetch_account_api: { "results" => [] }
          )
          allow(argyle_service).to receive(:fetch_gigs_api).and_return(nil)

          argyle_report.fetch

          expect {
            argyle_report.send(:pick_employment, argyle_report.employments, account)
          }.to raise_error(Aggregators::AggregatorReports::AggregatorReport::NoMatchingEmploymentError, /No employments found that match account_id/)

          # income_report should not crash and should return valid data
          expect { argyle_report.income_report }.not_to raise_error
          result = argyle_report.income_report

          # When no matching employment, that account is skipped, so employments should be empty
          expect(result[:employments]).to eq([])
          expect(result[:has_other_jobs]).to be_falsy
        end
      end

      context "busy joe, an employee with multiple employments" do
        before do
          argyle_report.fetch
        end

        it 'selects the correct employer' do
          summary = argyle_report.summarize_by_employer
          expect(summary[account][:employment].employer_name).to eq("Aramark")
        end

        it 'filters to the correct paystubs for that employer' do
          summary = argyle_report.summarize_by_employer
          expect(summary[account][:paystubs].count).to eq(2)
          for paystub in summary[account][:paystubs]
            expect(paystub.employment_id).to eq(summary[account][:employment].employment_matching_id)
          end
        end

        it "filters to the correct income for that employer" do
          summary = argyle_report.summarize_by_employer
          expect(summary[account][:income].employment_id).to eq(summary[account][:employment].employment_matching_id)
        end

        it "has the correct employment id filter" do
          summary = argyle_report.summarize_by_employer
          expect(summary[account][:employment_id_filter]).to eq(summary[account][:employment].employment_matching_id)
        end

        it "filters to the correct identity for that employer" do
          summary = argyle_report.summarize_by_employer
          expect(summary[account][:identity].employment_id).to eq(summary[account][:employment].employment_matching_id)
        end
      end

      context "when there are multiple employers for an account" do
        let(:activity_flow) { create(:activity_flow) }

        before do
          payroll_account.update!(flow: activity_flow)
          argyle_report.fetch
        end

        it "summarize_by_month returns data keyed by account and employer" do
          summary = argyle_report.summarize_by_month
          expect(summary.keys).to be_all { |k| k.start_with?("#{account}_") }
          expect(summary.keys.size).to eq(2)
        end

        it "summarize_by_employer returns data keyed by account and employer" do
          summary = argyle_report.summarize_by_employer
          expect(summary.keys).to be_all { |k| k.start_with?("#{account}_") }
          expect(summary.keys.size).to eq(2)
        end
      end

      context "when a paystub has a nil pay date" do
        let(:paystubs_json) do
          paystubs = argyle_load_relative_json_file('busy_joe', 'request_paystubs.json').deep_dup
          paystubs["results"].find { |p| p["id"] == "9e854b0d-a57f-3074-8a1a-e7ebcc654358" }["paystub_date"] = nil
          paystubs
        end

        before do
          argyle_report.fetch
        end

        it "does not crash when summarizing by employer" do
          expect { argyle_report.summarize_by_employer }.not_to raise_error
        end

        it 'selects the correct employer' do
          summary = argyle_report.summarize_by_employer
          expect(summary[account][:employment].employer_name).to eq("Aramark")
        end
      end
    end

    describe "#pick_employments" do
      let(:argyle_report) do
        Aggregators::AggregatorReports::ArgyleReport.new(
          payroll_accounts: [ payroll_account ],
          argyle_service: argyle_service,
          days_to_fetch_for_w2: days_ago_to_fetch,
          days_to_fetch_for_gig: days_ago_to_fetch_for_gig
        )
      end

      let(:employment_early) { { account_id: account, employment_matching_id: 'emp1', start_date: '2020-01-01', termination_date: nil } }
      let(:employment_late) { { account_id: account, employment_matching_id: 'emp2', start_date: '2021-01-01', termination_date: nil } }
      let(:employments) { [ employment_early, employment_late ] }

      before do
        # Use allow_any_instance_of or just pass them to the method since it's private but we use send
        argyle_report.instance_variable_set(:@paystubs, [])
      end

      it "picks the employment with the latest date (start_date)" do
        picked = argyle_report.send(:pick_employments, employments, account)
        expect(picked).to eq([ employment_late ])
      end

      context "when it is an activity flow" do
        let(:activity_flow) { create(:activity_flow) }

        before do
          payroll_account.update!(flow: activity_flow)
        end

        it "returns all matching employments" do
          picked = argyle_report.send(:pick_employments, employments, account)
          expect(picked).to contain_exactly(employment_early, employment_late)
        end
      end

      it "picks the employment with the latest paystub date" do
        paystub1 = { employment_id: 'emp1', pay_date: '2022-01-01' }
        argyle_report.instance_variable_set(:@paystubs, [ paystub1 ])

        picked = argyle_report.send(:pick_employments, employments, account)
        expect(picked).to eq([ employment_early ])
      end

      it "handles nil dates by defaulting to an early date" do
        emp3 = { account_id: account, employment_matching_id: 'emp3', start_date: nil, termination_date: nil }
        picked = argyle_report.send(:pick_employments, [ emp3 ], account)
        expect(picked).to eq([ emp3 ])
      end

      it "raises NoMatchingEmploymentError if no employments match account_id" do
        expect {
          argyle_report.send(:pick_employments, employments, 'other-account')
        }.to raise_error(Aggregators::AggregatorReports::AggregatorReport::NoMatchingEmploymentError)
      end
    end
  end

  describe '#income_report' do
    let(:comment) { "cool stuff" }
    let(:cbv_flow) { create(:cbv_flow, has_other_jobs: false) }
    let(:report) { build(:pinwheel_report, :hydrated, :with_pinwheel_account) }
    let(:earnings) do
      [
        Aggregators::ResponseObjects::Earning.new(
          category: "salary",
          amount: 10_000
        ),
        Aggregators::ResponseObjects::Earning.new(
          category: "tips",
          amount: 2_345
        )
      ]
    end

    before do
      report.payroll_accounts.first.flow = cbv_flow
      report.payroll_accounts.first.update!(additional_information: comment)
      report.paystubs.first.earnings = earnings
    end

    it 'income information' do
      expect(report.income_report).to eq(
        has_other_jobs: false,
        employments: [
          {
            applicant_full_name: "Cool Guy",
            applicant_ssn: "XXX-XX-1234",
            applicant_extra_comments: "cool stuff",
            employer_name: "Cool Company",
            employer_phone: "604-555-1234",
            employer_address: "1234 Main St Vancouver BC V5K 0A1",
            employment_status: "inactive",
            employment_type: "gig",
            employment_start_date: Date.new(2014, 1, 1).iso8601,
            employment_end_date: Date.new(2014, 1, 2).iso8601,
            pay_frequency: "variable",
            compensation_amount: 100,
            compensation_unit: "hour",
            paystubs: [
              {
                pay_date: Date.new(2014, 1, 1).iso8601,
                pay_period_start: Date.new(2014, 1, 1),
                pay_period_end: Date.new(2014, 1, 2),
                pay_gross: 12345,
                gross_pay_list: [
                  {
                    type: "salary",
                    amount: 10_000
                  },
                  {
                    type: "tips",
                    amount: 2_345
                  }
                ],
                pay_gross_ytd: 12345,
                pay_net: 12345,
                hours_paid: 12.0,
                deductions: []
              }
            ]
          }
        ]
      )
    end

    it 'does not crash when summarize_by_employer returns nil for various keys' do
      summary_data = {
        "some_account_id" => {
          total: 0,
          has_income_data: false,
          has_employment_data: false,
          has_identity_data: false,
          employment: nil,
          income: nil,
          identity: nil,
          paystubs: nil,
          gigs: nil
        }
      }
      employer_summary = Aggregators::AggregatorReports::AggregatorReport::EmployerSummary.new(report)
      employer_summary.instance_variable_set(:@summary_hash, summary_data)

      allow(report).to receive(:summarize_by_employer).and_return(employer_summary)

      # Expect no error when calling income_report
      expect { report.income_report }.not_to raise_error
      result = report.income_report
      expect(result[:employments].first[:paystubs]).to eq([])
    end

    context "when a paystub has no earnings" do
      before do
        report.paystubs.first.earnings = nil
      end

      it "renders gross_pay_list as an empty array" do
        expect(report.income_report[:employments].first[:paystubs].first[:gross_pay_list]).to eq([])
      end
    end

    context "when a paystub has earnings with null amounts" do
      before do
        report.paystubs.first.earnings = [
          Aggregators::ResponseObjects::Earning.new(
            category: "salary",
            amount: 10_000
          ),
          Aggregators::ResponseObjects::Earning.new(
            category: "bonus",
            amount: nil
          ),
          Aggregators::ResponseObjects::Earning.new(
            category: "tips",
            amount: 0
          )
        ]
      end

      it "excludes only the null amount entries from gross_pay_list" do
        expect(report.income_report[:employments].first[:paystubs].first[:gross_pay_list]).to eq([
          {
            type: "salary",
            amount: 10_000
          },
          {
            type: "tips",
            amount: 0
          }
        ])
      end
    end

    context "when a paystub has null gross_pay_amount" do
      before do
        report.paystubs.first.gross_pay_amount = nil
      end

      it "coerces to zero (because this field is required for LA)" do
        expect(report.income_report[:employments].first[:paystubs].first[:pay_gross]).to eq(0)
      end
    end
  end

  describe '#income_report with deductions' do
    let(:comment) { "Work work work" }
    let(:cbv_flow) { create(:cbv_flow, has_other_jobs: false) }
    let(:report) { build(:pinwheel_report, :hydrated_with_deductions, :with_pinwheel_account) }

    before do
      report.payroll_accounts.first.flow = cbv_flow
      report.payroll_accounts.first.update!(additional_information: comment)
    end

    it 'income information' do
      expect(report.income_report).to eq(
        has_other_jobs: false,
        employments: [
          {
            applicant_full_name: "Guy",
            applicant_ssn: "XXX-XX-2222",
            applicant_extra_comments: "Work work work",
            employer_name: "Company",
            employer_phone: "604-555-2222",
            employer_address: "1234 Main St Edmonton AB V5K 0A1",
            employment_status: "inactive",
            employment_type: "gig",
            employment_start_date: Date.new(2015, 1, 1).iso8601,
            employment_end_date: Date.new(2015, 1, 2).iso8601,
            pay_frequency: "variable",
            compensation_amount: 200,
            compensation_unit: "hour",
            paystubs: [
              {
                pay_date: Date.new(2015, 1, 1).iso8601,
                pay_period_start: Date.new(2015, 1, 1),
                pay_period_end: Date.new(2015, 1, 2),
                pay_gross: 2222,
                gross_pay_list: [],
                pay_gross_ytd: 2222,
                pay_net: 2222,
                hours_paid: 20.0,
                deductions:
                  [
                    { category: "401k", tax: "pre_tax", amount: "222" },
                    { category: "dental", tax: "unknown", amount: "22" }
                  ]
              }
            ]
          }
        ]
      )
    end
  end

  describe "Aggregators::AggregatorReports::AggregatorReport Gigs Filter", type: :service do
    include ArgyleApiHelper
    include Aggregators::ResponseObjects
    include ActiveSupport::Testing::TimeHelpers

    let(:account_id) { "account-123" }
    let(:flow) { create(:activity_flow) }
    let!(:payroll_account) do
      create(:payroll_account, :argyle_fully_synced, aggregator_account_id: account_id, flow: flow)
    end
    let(:argyle_service) { Aggregators::Sdk::ArgyleService.new(:sandbox) }

    let(:report) do
      Aggregators::AggregatorReports::ArgyleReport.new(
        payroll_accounts: [ payroll_account ],
        argyle_service: argyle_service
      )
    end

    it "filters gigs by employment_id" do
      # Mock data
      emp1 = Aggregators::ResponseObjects::Employment.new(account_id: account_id, employment_matching_id: "emp1")
      emp2 = Aggregators::ResponseObjects::Employment.new(account_id: account_id, employment_matching_id: "emp2")

      gig1 = Aggregators::ResponseObjects::Gig.new(account_id: account_id, employment_id: "emp1")
      gig2 = Aggregators::ResponseObjects::Gig.new(account_id: account_id, employment_id: "emp2")
      gig_no_id = Aggregators::ResponseObjects::Gig.new(account_id: account_id, employment_id: nil)
      gig_other_account = Aggregators::ResponseObjects::Gig.new(account_id: "other", employment_id: "emp1")

      report.instance_variable_set(:@employments, [ emp1, emp2 ])
      report.instance_variable_set(:@gigs, [ gig1, gig2, gig_no_id, gig_other_account ])
      report.instance_variable_set(:@identities, [])
      report.instance_variable_set(:@incomes, [])
      report.instance_variable_set(:@paystubs, [])

      reports = report.find_account_reports(account_id)

      expect(reports.size).to eq(2)

      report1 = reports.find { |r| r.employment_id_filter == "emp1" }
      report2 = reports.find { |r| r.employment_id_filter == "emp2" }

      expect(report1.gigs).to contain_exactly(gig1, gig_no_id)
      expect(report2.gigs).to contain_exactly(gig2, gig_no_id)
    end
  end
end
