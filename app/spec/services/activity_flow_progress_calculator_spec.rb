require "rails_helper"

RSpec.describe ActivityFlowProgressCalculator do
  include ActiveSupport::Testing::TimeHelpers

  describe "#overall_result" do
    subject(:result) { described_class.new(flow).overall_result }

    let(:flow) { create(:activity_flow, reporting_window_months: 1) }

    let(:first_month) { flow.reporting_window_range.begin }

    it "returns zero when no activities exist" do
      expect(result.total_hours).to eq(0)
    end

    it "sums volunteering hours and work program hours" do
      activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
      create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 3)
      activity2 = create(:volunteering_activity, activity_flow: flow, organization_name: "Library")
      create(:volunteering_activity_month, volunteering_activity: activity2, month: first_month, hours: 2)
      create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 5)

      expect(result.total_hours).to eq(10)
    end

    context "meets_requirements" do
      it "does not meet requirements when below 80 hours threshold" do
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 79)

        expect(result.meets_requirements).to be(false)
      end

      it "meets requirements when month has at least 80 hours from volunteering and work program" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 40)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40)

        expect(result.meets_requirements).to be(true)
      end
    end

    context "meets_routing_requirements" do
      it "does not meet routing requirements when below 80 hours threshold" do
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 79)

        expect(result.meets_routing_requirements).to be(false)
      end

      it "does not meet routing requirements when threshold met only via self-attested data" do
        education_activity = create(:education_activity, activity_flow: flow, status: "succeeded")
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "less_than_half_time")
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 80)

        expect(result.meets_routing_requirements).to be(false)
      end

      it "meets routing requirements when threshold is met via a validated work program" do
        create(:work_program_activity, activity_flow: flow, data_source: :validated, hours: 80)

        expect(result.meets_routing_requirements).to be(true)
      end

      it "does not meet routing requirements from a validated draft work program" do
        create(:work_program_activity, draft: true, data_source: :validated, activity_flow: flow, hours: 80)

        expect(result.meets_routing_requirements).to be(false)
      end

      context "when the threshold is met by self-attested volunteering" do
        let(:activity) { create(:volunteering_activity, activity_flow: flow) }

        before do
          create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 80)
        end

        it "counts hours toward progress" do
          expect(result.meets_requirements).to be(true)
        end

        it "still requires verification" do
          expect(result.meets_routing_requirements).to be(false)
        end
      end

      context "when threshold is met via validated data" do
        let(:flow) { create(:activity_flow, reporting_window_months: 1, volunteering_activities_count: 0, work_program_activities_count: 0, education_activities_count: 0) }

        before do
          education_activity = create(:education_activity, activity_flow: flow, status: "succeeded")
          create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "half_time")
        end

        it "meets routing requirements" do
          expect(result.meets_routing_requirements).to be(true)
        end
      end
    end

    context "with multi-month reporting window" do
      let(:flow) { create(:activity_flow, reporting_window_months: 3) }
      let(:first_month) { flow.reporting_window_range.begin }
      let(:second_month) { first_month + 1.month }
      let(:third_month) { first_month + 2.months }

      it "does not meet requirements when any month has less than 80 hours" do
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 240, date: first_month)

        expect(result.meets_requirements).to be(false)
      end

      it "meets requirements when each month has at least 80 hours" do
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 80, date: first_month)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 80, date: second_month)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 80, date: third_month)

        expect(result.meets_requirements).to be(true)
      end

      it "meets requirements when volunteering hours and work program combine to reach threshold each month" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 40)
        create(:volunteering_activity_month, volunteering_activity: activity, month: second_month, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: activity, month: third_month, hours: 40)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: first_month)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: third_month)

        expect(result.meets_requirements).to be(true)
      end
    end

    context "with renewal required-month thresholds" do
      let(:flow) do
        create(
          :activity_flow,
          reporting_window_type: "renewal",
          reporting_window_months: 6,
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0
        )
      end
      let(:reporting_months) { flow.reporting_months }

      before do
        stub_client_agency_config_value("sandbox", "renewal_required_months", 2)
      end

      it "meets requirements when the required number of months meet threshold" do
        activity = create(:volunteering_activity, activity_flow: flow)
        create(:volunteering_activity_month, volunteering_activity: activity, month: reporting_months.first.beginning_of_month, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: activity, month: reporting_months.second.beginning_of_month, hours: 80)

        expect(result.meets_requirements).to be(true)
      end

      it "does not meet requirements when completed months are below the required count" do
        activity = create(:volunteering_activity, activity_flow: flow)
        create(:volunteering_activity_month, volunteering_activity: activity, month: reporting_months.first.beginning_of_month, hours: 80)

        expect(result.meets_requirements).to be(false)
      end

      it "applies the required-month threshold to routing requirements" do
        validated_activity = create(:volunteering_activity, activity_flow: flow, data_source: :validated)
        create(:volunteering_activity_month, volunteering_activity: validated_activity, month: reporting_months.first.beginning_of_month, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: validated_activity, month: reporting_months.second.beginning_of_month, hours: 80)

        expect(result.meets_routing_requirements).to be(true)
      end

      it "does not meet routing requirements when validated months are below the required count" do
        validated_activity = create(:volunteering_activity, activity_flow: flow, data_source: :validated)
        create(:volunteering_activity_month, volunteering_activity: validated_activity, month: reporting_months.first.beginning_of_month, hours: 80)

        expect(result.meets_routing_requirements).to be(false)
      end
    end

    context "with employment" do
      let(:progress) { described_class.new(flow).overall_result }

      context "derived from payroll report" do
        include PinwheelApiHelper

        # Fixture paystub has pay_date "2020-12-31" with 80 hours
        # Freeze to January 2021 so reporting_window covers December 2020
        let(:current_time) { Date.parse("2021-01-15") }
        let(:account_id) { "03e29160-f7e7-4a28-b2d8-813640e030d3" }

        let(:flow) do
          create(:activity_flow, reporting_window_months: 1, created_at: current_time)
        end

        let(:first_month) { flow.reporting_window_range.begin }

        before do
          create(:payroll_account, :pinwheel_fully_synced,
            flow: flow,
            aggregator_account_id: account_id,
            with_employment_id: "a3e3a4ff-ff5f-4b7c-b347-3e497a729aac")

          pinwheel_stub_request_end_user_paystubs_response
          pinwheel_stub_request_employment_info_response
          pinwheel_stub_request_income_metadata_response
          pinwheel_stub_request_identity_response
          pinwheel_stub_request_end_user_account_response
          pinwheel_stub_request_platform_response
          pinwheel_stub_request_shifts_response
        end

        around do |ex|
          Timecop.freeze(current_time, &ex)
        end

        it "includes employment hours in total hours" do
          # Fixture has 80 W2 hours + 45 gig hours in December 2020
          expect(progress.total_hours).to eq(125)
        end

        it "meets requirements when employment hours reach threshold" do
          # Fixture has 125 total hours (80 W2 + 45 gig)
          expect(progress.meets_requirements).to be(true)
        end

        it "combines employment hours with work program hours" do
          create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 10, date: first_month)

          # 125 from fixture (80 W2 + 45 gig) + 10 from work program
          expect(progress.total_hours).to eq(135)
        end

        it "combines employment hours with volunteering hours" do
          activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
          create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 10)

          # 125 from fixture (80 W2 + 45 gig) + 10 from volunteering
          expect(progress.total_hours).to eq(135)
        end
      end

      context "with persisted employment data" do
        let(:flow) { create(:activity_flow, reporting_window_months: 1) }
        let(:first_month) { flow.reporting_window_range.begin }
        let!(:payroll_account) { create(:payroll_account, synchronization_status: :succeeded, flow: flow, aggregator_account_id: "test-account-123") }

        def create_summary(month:, **attrs)
          create(:activity_flow_monthly_summary,
            activity_flow: flow, payroll_account: payroll_account,
            month: month.beginning_of_month, **attrs)
        end

        it "includes W2 hours in total hours" do
          create_summary(month: first_month, total_w2_hours: 40.0)
          expect(progress.total_hours).to eq(40)
        end

        it "includes gig hours in total hours" do
          create_summary(month: first_month, total_gig_hours: 25.0)
          expect(progress.total_hours).to eq(25)
        end

        it "combines W2 and gig hours" do
          create_summary(month: first_month, total_w2_hours: 30.0, total_gig_hours: 20.0)
          expect(progress.total_hours).to eq(50)
        end

        it "combines employment hours with work program hours" do
          create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 10, date: first_month)
          create_summary(month: first_month, total_w2_hours: 40.0)

          expect(progress.total_hours).to eq(50)
        end

        it "combines employment hours with volunteering hours" do
          activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
          create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 10)
          create_summary(month: first_month, total_w2_hours: 40.0)

          expect(progress.total_hours).to eq(50)
        end

        it "meets requirements when employment hours reach threshold" do
          create_summary(month: first_month, total_w2_hours: 80.0)
          expect(progress.meets_requirements).to be(true)
        end

        it "meets routing requirements when threshold met via validated employment data" do
          create_summary(month: first_month, total_w2_hours: 80.0)
          expect(progress.meets_routing_requirements).to be(true)
        end

        it "meets requirements when combined work program and employment hours reach threshold" do
          create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: first_month)
          create_summary(month: first_month, total_w2_hours: 40.0)

          expect(progress.meets_requirements).to be(true)
        end

        it "meets requirements when combined volunteering hours and employment hours reach threshold" do
          activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
          create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 40)
          create_summary(month: first_month, total_w2_hours: 40.0)

          expect(progress.meets_requirements).to be(true)
        end

        it "does not meet requirements when below threshold" do
          create_summary(month: first_month, total_w2_hours: 79.0)
          expect(progress.meets_requirements).to be(false)
        end

        context "with earnings threshold" do
          it "meets requirements when earnings reach threshold" do
            create_summary(month: first_month, accrued_gross_earnings_cents: 580_00)
            expect(progress.meets_requirements).to be(true)
          end

          it "does not meet requirements when earnings below threshold" do
            create_summary(month: first_month, accrued_gross_earnings_cents: 579_00)
            expect(progress.meets_requirements).to be(false)
          end

          it "meets requirements when hours below threshold but earnings above" do
            create_summary(month: first_month, total_w2_hours: 50.0, accrued_gross_earnings_cents: 600_00)
            expect(progress.meets_requirements).to be(true)
          end

          it "meets routing requirements when threshold met via validated earnings only" do
            create_summary(month: first_month, accrued_gross_earnings_cents: 580_00)
            expect(progress.meets_routing_requirements).to be(true)
          end
        end

        context "with multi-month reporting window" do
          let(:flow) { create(:activity_flow, reporting_window_months: 3) }
          let(:first_month) { flow.reporting_window_range.begin }
          let(:second_month) { first_month + 1.month }
          let(:third_month) { first_month + 2.months }

          it "meets requirements when each month has at least 80 employment hours" do
            [ first_month, second_month, third_month ].each do |month|
              create_summary(month: month, total_w2_hours: 80.0)
            end
            expect(progress.meets_requirements).to be(true)
          end

          it "does not meet requirements when one month is below threshold" do
            create_summary(month: first_month, total_w2_hours: 80.0)
            create_summary(month: second_month, total_w2_hours: 50.0)
            create_summary(month: third_month, total_w2_hours: 80.0)
            expect(progress.meets_requirements).to be(false)
          end

          it "combines work program and employment per month" do
            create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: second_month)
            create_summary(month: first_month, total_w2_hours: 80.0)
            create_summary(month: second_month, total_w2_hours: 40.0)
            create_summary(month: third_month, total_w2_hours: 80.0)

            expect(progress.meets_requirements).to be(true)
          end

          it "combines volunteering hours and employment per month" do
            activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
            create(:volunteering_activity_month, volunteering_activity: activity, month: second_month, hours: 40)
            create_summary(month: first_month, total_w2_hours: 80.0)
            create_summary(month: second_month, total_w2_hours: 40.0)
            create_summary(month: third_month, total_w2_hours: 80.0)

            expect(progress.meets_requirements).to be(true)
          end

          it "meets requirements when each month has earnings above threshold" do
            create_summary(month: first_month, accrued_gross_earnings_cents: 600_00)
            create_summary(month: second_month, accrued_gross_earnings_cents: 580_00)
            create_summary(month: third_month, accrued_gross_earnings_cents: 700_00)
            expect(progress.meets_requirements).to be(true)
          end

          it "meets requirements with mix of hours and earnings across months" do
            create_summary(month: first_month, total_w2_hours: 80.0)
            create_summary(month: second_month, accrued_gross_earnings_cents: 600_00)
            create_summary(month: third_month, total_w2_hours: 80.0)
            expect(progress.meets_requirements).to be(true)
          end

          it "does not meet requirements when one month has neither hours nor earnings threshold" do
            create_summary(month: first_month, total_w2_hours: 80.0)
            create_summary(month: second_month, total_w2_hours: 50.0, accrued_gross_earnings_cents: 400_00)
            create_summary(month: third_month, total_w2_hours: 80.0)
            expect(progress.meets_requirements).to be(false)
          end
        end
      end

      context "with self-attested employment" do
        let(:flow) { create(:activity_flow, reporting_window_months: 1) }
        let(:first_month) { flow.reporting_window_range.begin }
        let(:progress) { described_class.new(flow).overall_result }

        it "includes self-attested employment hours in total hours" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 40, gross_income: 500)

          expect(progress.total_hours).to eq(40)
        end

        it "includes self-attested employment hours in monthly results" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 50, gross_income: 500)

          monthly_results = described_class.new(flow).monthly_results
          first_result = monthly_results.find { |r| r.month == first_month }

          expect(first_result.total_hours).to eq(50)
        end

        it "meets requirements when self-attested earnings reach threshold" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 10, gross_income: 580)

          expect(progress.meets_requirements).to be(true)
        end

        it "does not meet requirements when self-attested earnings are below threshold" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 10, gross_income: 579)

          expect(progress.meets_requirements).to be(false)
        end

        it "does not count self-attested employment toward meets_routing_requirements" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 80, gross_income: 600)

          expect(progress.meets_routing_requirements).to be(false)
        end

        it "combines self-attested employment with volunteering hours" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 40, gross_income: 200)

          vol_activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
          create(:volunteering_activity_month, volunteering_activity: vol_activity, month: first_month, hours: 40)

          expect(progress.total_hours).to eq(80)
          expect(progress.meets_requirements).to be(true)
        end

        it "combines self-attested employment with work program hours" do
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 40, gross_income: 200)

          create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: first_month)

          expect(progress.total_hours).to eq(80)
          expect(progress.meets_requirements).to be(true)
        end

        it "combines self-attested employment with payroll employment" do
          # Self-attested
          activity = create(:employment_activity, activity_flow: flow, employer_name: "Acme Corp")
          create(:employment_activity_month, employment_activity: activity, month: first_month, hours: 40, gross_income: 200)

          # Payroll
          payroll_account = create(:payroll_account, synchronization_status: :succeeded, flow: flow, aggregator_account_id: "test-account-456")
          create(:activity_flow_employment_summary, payroll_account: payroll_account, activity_flow: flow, selected: true)
          create(:activity_flow_monthly_summary,
            activity_flow: flow, payroll_account: payroll_account,
            month: first_month.beginning_of_month, total_w2_hours: 40.0)

          expect(progress.total_hours).to eq(80)
          expect(progress.meets_requirements).to be(true)
        end
      end
    end
  end

  describe "#monthly_results" do
    subject(:result) { described_class.new(flow).monthly_results }

    let(:flow) { create(:activity_flow, reporting_window_months: 3) }
    let(:reporting_range_months) { flow.reporting_window_range.uniq(&:beginning_of_month) }

    it "returns empty results for all months when no activities exist" do
      expect(result).to contain_exactly(
        have_attributes(month: reporting_range_months.first, total_hours: 0, total_earnings_cents: 0, default_unit: :hours, meets_requirements: false),
        have_attributes(month: reporting_range_months.second, total_hours: 0, total_earnings_cents: 0, default_unit: :hours, meets_requirements: false),
        have_attributes(month: reporting_range_months.third, total_hours: 0, total_earnings_cents: 0, default_unit: :hours, meets_requirements: false),
      )
    end

    context "when a month is complete by earnings only" do
      let(:flow) { create(:activity_flow, reporting_window_months: 1) }
      let(:month) { flow.reporting_window_range.begin }
      let!(:payroll_account) { create(:payroll_account, synchronization_status: :succeeded, flow: flow, aggregator_account_id: "unit-test-account") }

      before do
        create(:activity_flow_employment_summary, payroll_account: payroll_account, activity_flow: flow, selected: true)
        create(
          :activity_flow_monthly_summary,
          activity_flow: flow,
          payroll_account: payroll_account,
          month: month.beginning_of_month,
          total_w2_hours: 77.0,
          accrued_gross_earnings_cents: 597_00
        )
      end

      it "uses dollars as the monthly default unit" do
        monthly_result = result.first

        expect(monthly_result).to have_attributes(
          month: month,
          total_hours: 77.0,
          total_earnings_cents: 597_00,
          default_unit: :dollars,
          meets_requirements: true
        )
      end
    end

    context "when both hours and earnings meet thresholds" do
      let(:flow) { create(:activity_flow, reporting_window_months: 1) }
      let(:month) { flow.reporting_window_range.begin }
      let!(:payroll_account) { create(:payroll_account, synchronization_status: :succeeded, flow: flow, aggregator_account_id: "unit-test-account-2") }

      before do
        create(:activity_flow_employment_summary, payroll_account: payroll_account, activity_flow: flow, selected: true)
        create(
          :activity_flow_monthly_summary,
          activity_flow: flow,
          payroll_account: payroll_account,
          month: month.beginning_of_month,
          total_w2_hours: 82.0,
          accrued_gross_earnings_cents: 620_00
        )
      end

      it "keeps hours as the monthly default unit" do
        monthly_result = result.first

        expect(monthly_result).to have_attributes(
          default_unit: :hours,
          meets_requirements: true
        )
      end
    end

    context "when a month is complete through sufficient education enrollment" do
      let(:flow) do
        create(
          :activity_flow,
          reporting_window_months: 1,
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0
        )
      end
      let(:education_activity) { create(:education_activity, activity_flow: flow, status: "succeeded") }

      before do
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: flow.reporting_months.first,
          term_end: flow.reporting_months.first.end_of_month
        )
      end

      it "marks the monthly result with sufficient enrollment" do
        expect(result.first).to have_attributes(
          total_hours: ActivityFlowProgressCalculator::PER_MONTH_HOURS_THRESHOLD,
          meets_requirements: true,
          sufficient_enrollment: true
        )
      end
    end

    context "when a month is complete through self-attested education credit hours" do
      let(:flow) do
        create(
          :activity_flow,
          reporting_window_months: 1,
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0
        )
      end
      let(:education_activity) do
        create(
          :education_activity,
          :with_self_attested_term,
          activity_flow: flow,
          credit_hours: 7
        )
      end

      before { education_activity }

      it "does not mark the monthly result with sufficient enrollment" do
        expect(result.first).to have_attributes(
          total_hours: 91,
          meets_requirements: true,
          sufficient_enrollment: false
        )
      end
    end

    context "when a month has sufficient education enrollment and volunteering hours" do
      let(:flow) do
        create(
          :activity_flow,
          reporting_window_months: 1,
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0
        )
      end
      let(:education_activity) { create(:education_activity, activity_flow: flow, status: "succeeded") }
      let(:volunteering_activity) { create(:volunteering_activity, activity_flow: flow) }

      before do
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: flow.reporting_months.first,
          term_end: flow.reporting_months.first.end_of_month
        )
        create(
          :volunteering_activity_month,
          volunteering_activity: volunteering_activity,
          month: flow.reporting_months.first.beginning_of_month,
          hours: 30
        )
      end

      it "keeps sufficient enrollment while including other activity hours" do
        expect(result.first).to have_attributes(
          total_hours: ActivityFlowProgressCalculator::PER_MONTH_HOURS_THRESHOLD + 30,
          meets_requirements: true,
          sufficient_enrollment: true
        )
      end
    end

    context "when a month is below both thresholds" do
      let(:flow) { create(:activity_flow, reporting_window_months: 1) }
      let(:month) { flow.reporting_window_range.begin }
      let!(:payroll_account) { create(:payroll_account, :pinwheel_fully_synced, flow: flow, aggregator_account_id: "unit-test-account-3") }

      before do
        create(
          :activity_flow_monthly_summary,
          activity_flow: flow,
          payroll_account: payroll_account,
          month: month.beginning_of_month,
          total_w2_hours: 77.0,
          accrued_gross_earnings_cents: 570_00
        )
      end

      it "uses hours as the default unit and remains incomplete" do
        monthly_result = result.first

        expect(monthly_result).to have_attributes(
          default_unit: :hours,
          meets_requirements: false
        )
      end
    end

    context "when there are work program activities within the reporting range" do
      before do
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: reporting_range_months.first + 1.day)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: reporting_range_months.first + 2.day)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: reporting_range_months.second + 1.day)
      end

      it "returns monthly results for those months" do
        expect(result).to contain_exactly(
          have_attributes(month: reporting_range_months.first, total_hours: 80, meets_requirements: true),
          have_attributes(month: reporting_range_months.second, total_hours: 40, meets_requirements: false),
          have_attributes(month: reporting_range_months.third, total_hours: 0, meets_requirements: false),
        )
      end
    end

    context "when there are volunteering hours within the reporting range" do
      before do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: reporting_range_months.first, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: activity, month: reporting_range_months.second, hours: 40)
      end

      it "returns monthly results for those months" do
        expect(result).to contain_exactly(
          have_attributes(month: reporting_range_months.first, total_hours: 80, meets_requirements: true),
          have_attributes(month: reporting_range_months.second, total_hours: 40, meets_requirements: false),
          have_attributes(month: reporting_range_months.third, total_hours: 0, meets_requirements: false),
        )
      end
    end
  end

  describe "volunteering hours" do
    subject(:result) { described_class.new(flow).overall_result }

    context "with single-month reporting window" do
      let(:flow) { create(:activity_flow, reporting_window_months: 1) }
      let(:first_month) { flow.reporting_window_range.begin }

      it "includes volunteering_activity_months hours in total" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 40)

        expect(result.total_hours).to eq(40)
      end

      it "sums hours across multiple volunteering activities" do
        activity1 = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        activity2 = create(:volunteering_activity, activity_flow: flow, organization_name: "Library")
        create(:volunteering_activity_month, volunteering_activity: activity1, month: first_month, hours: 30)
        create(:volunteering_activity_month, volunteering_activity: activity2, month: first_month, hours: 20)

        expect(result.total_hours).to eq(50)
      end

      it "meets requirements when monthly hours reach threshold" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 80)

        expect(result.meets_requirements).to be(true)
      end

      it "does not meet requirements when below threshold" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 79)

        expect(result.meets_requirements).to be(false)
      end

      it "combines volunteering hours with work program hours" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 40)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 40, date: first_month)

        expect(result.total_hours).to eq(80)
        expect(result.meets_requirements).to be(true)
      end
    end

    context "with multi-month reporting window" do
      let(:flow) { create(:activity_flow, reporting_window_months: 3) }
      let(:first_month) { flow.reporting_window_range.begin }
      let(:second_month) { first_month + 1.month }
      let(:third_month) { first_month + 2.months }

      it "meets requirements when each month has at least 80 hours" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: activity, month: second_month, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: activity, month: third_month, hours: 80)

        expect(result.meets_requirements).to be(true)
      end

      it "does not meet requirements when one month is below threshold" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 80)
        create(:volunteering_activity_month, volunteering_activity: activity, month: second_month, hours: 40)
        create(:volunteering_activity_month, volunteering_activity: activity, month: third_month, hours: 80)

        expect(result.meets_requirements).to be(false)
      end

      it "assigns hours to the correct month" do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: second_month, hours: 50)

        flow.reload
        monthly_results = described_class.new(flow).monthly_results
        second_result = monthly_results.find { |r| r.month == second_month }
        first_result = monthly_results.find { |r| r.month == first_month }

        expect(second_result.total_hours).to eq(50)
        expect(first_result.total_hours).to eq(0)
      end

      it "sums across multiple activities per month" do
        activity1 = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        activity2 = create(:volunteering_activity, activity_flow: flow, organization_name: "Library")
        create(:volunteering_activity_month, volunteering_activity: activity1, month: first_month, hours: 50)
        create(:volunteering_activity_month, volunteering_activity: activity2, month: first_month, hours: 30)

        monthly_results = described_class.new(flow).monthly_results
        first_result = monthly_results.find { |r| r.month == first_month }

        expect(first_result.total_hours).to eq(80)
      end
    end
  end

  describe "#reporting_months" do
    subject(:calculator) { described_class.new(flow) }

    let(:flow) { create(:activity_flow, reporting_window_months: 2) }

    around do |ex|
      Timecop.freeze(Date.parse("2026-01-01"), &ex)
    end

    it "gives the start of months prior to the reporting window" do
      expect(calculator.reporting_months).to contain_exactly(
        Date.new(2025, 12, 1),
        Date.new(2025, 11, 1)
      )
    end
  end

  describe "education progress" do
    subject(:progress) { described_class.new(flow).overall_result }

    around { |example| travel_to(Date.new(2025, 11, 15)) { example.run } }

    let(:flow) { create(:activity_flow, reporting_window_months: 1, education_activities_count: 0) }
    let(:education_activity) { create(:education_activity, activity_flow: flow, status: "succeeded") }

    before { education_activity }

    context "when education is fully self-attested" do
      let(:flow) { create(:activity_flow, reporting_window_months: 2, education_activities_count: 0) }
      let(:credit_hours) { 4 }
      let(:education_activity) do
        create(
          :education_activity,
          :with_self_attested_term,
          activity_flow: flow,
          school_name: "University of Illinois",
          credit_hours: credit_hours
        )
      end

      it "converts term credit hours to CE hours for each reporting month" do
        expected_hours = credit_hours * EducationActivity::CREDIT_HOUR_CE_MULTIPLIER * flow.reporting_months.length
        expect(progress.total_hours).to eq(expected_hours)
      end

      it "does not count fully self-attested education toward routing requirements" do
        expect(progress.meets_routing_requirements).to be(false)
      end
    end

    context "when education has half_time or above enrollment for the month" do
      before do
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "half_time")
      end

      it "adds 80 hours to total" do
        expect(progress.total_hours).to eq(80)
      end

      it "meets requirements" do
        expect(progress.meets_requirements).to be(true)
      end
    end

    context "when education has less_than_half_time enrollment" do
      before do
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "less_than_half_time")
      end

      it "adds 0 hours to total" do
        expect(progress.total_hours).to eq(0)
      end

      it "does not meet requirements" do
        expect(progress.meets_requirements).to be(false)
      end
    end

    context "when education has mixed half_time and less_than_half_time enrollment for the month" do
      before do
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "half_time")
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "less_than_half_time")
      end

      it "adds 80 hours to total" do
        expect(progress.total_hours).to eq(80)
      end

      it "meets requirements and routing requirements from validated half-time data" do
        expect(progress.meets_requirements).to be(true)
        expect(progress.meets_routing_requirements).to be(true)
      end
    end

    context "with multi-month reporting window and mixed enrollment in only one month" do
      let(:flow) { create(:activity_flow, reporting_window_months: 2, education_activities_count: 0) }
      let(:first_month) { flow.reporting_window_range.begin }

      before do
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: first_month,
          term_end: first_month.end_of_month
        )
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "less_than_half_time",
          term_begin: first_month,
          term_end: first_month.end_of_month
        )
      end

      it "does not meet requirements or routing requirements when the other month is below threshold" do
        expect(progress.meets_requirements).to be(false)
        expect(progress.meets_routing_requirements).to be(false)
      end

      context "when the flow's required month count is reduced below the full window" do
        before { flow.set_required_month_count!(1) }

        it "meets routing requirements once only the sufficient month is required" do
          expect(progress.meets_routing_requirements).to be(true)
        end
      end
    end

    context "for a last_12_complete_months application using the configured required-month count" do
      let(:invitation) { create(:activity_flow_invitation, verification_range: "last_12_complete_months") }
      let(:flow) do
        create(:activity_flow, activity_flow_invitation: invitation, reporting_window_type: "application", education_activities_count: 0)
      end
      let(:first_month) { flow.reporting_window_range.begin }

      before do
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: first_month,
          term_end: first_month.end_of_month
        )
      end

      it "uses the default required-month count for routing" do
        expect(flow.renewal_required_months).to eq(1)
        expect(flow.reporting_window_months).to eq(12)
        expect(flow.required_month_count).to eq(1)
        expect(progress.meets_routing_requirements).to be(true)
      end
    end

    context "when education is partially self-attested with less-than-half-time credit hours" do
      let(:education_activity) do
        create(
          :education_activity,
          activity_flow: flow,
          data_source: :partially_self_attested,
          status: "succeeded"
        )
      end

      before do
        create(
          :nsc_enrollment_term,
          :less_than_half_time,
          education_activity: education_activity,
          credit_hours: 7
        )
      end

      it "converts credit hours to CE hours for total progress" do
        expect(progress.total_hours).to eq(91)
      end

      it "meets requirements but does not meet routing requirements" do
        expect(progress.meets_requirements).to be(true)
        expect(progress.meets_routing_requirements).to be(false)
      end
    end

    context "when education is partially self-attested with mixed half_time and less_than_half_time statuses" do
      let(:education_activity) do
        create(
          :education_activity,
          activity_flow: flow,
          data_source: :partially_self_attested,
          status: "succeeded"
        )
      end

      before do
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "half_time")
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "less_than_half_time", credit_hours: 0)
      end

      it "meets requirements and routing requirements from NSC half-time status" do
        expect(progress.meets_requirements).to be(true)
        expect(progress.meets_routing_requirements).to be(true)
      end
    end

    context "when education sync has not succeeded" do
      let(:education_activity) { create(:education_activity, activity_flow: flow, status: "unknown") }

      before do
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "full_time")
      end

      it "adds 0 hours to total" do
        expect(progress.total_hours).to eq(0)
      end
    end

    context "when combining education with work program" do
      before do
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 20)
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "half_time")
      end

      it "sums both activity types" do
        expect(progress.total_hours).to eq(100)
      end

      it "meets requirements" do
        expect(progress.meets_requirements).to be(true)
      end
    end

    context "when combining education with volunteering hours" do
      let(:first_month) { flow.reporting_window_range.begin }

      before do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 20)
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "half_time")
      end

      it "sums both activity types" do
        expect(progress.total_hours).to eq(100)
      end

      it "meets requirements" do
        expect(progress.meets_requirements).to be(true)
      end
    end

    context "when combining volunteering and work program when education should not count" do
      let(:first_month) { flow.reporting_window_range.begin }

      before do
        activity = create(:volunteering_activity, activity_flow: flow, organization_name: "Food Pantry")
        create(:volunteering_activity_month, volunteering_activity: activity, month: first_month, hours: 20)
        create(:work_program_activity, activity_flow: flow, program_name: "Career Prep", organization_address: "123 Main St", hours: 20)
        create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: "less_than_half_time")
      end

      it "sums volunteering hours and work program but education hours are not awarded" do
        expect(progress.total_hours).to eq(40)
      end

      it "does not meet requirements when combined total is below threshold" do
        expect(progress.meets_requirements).to be(false)
      end
    end

    context "with multi-month reporting window" do
      let(:flow) { create(:activity_flow, reporting_window_months: 2, education_activities_count: 0) }
      let(:first_month) { flow.reporting_window_range.begin }
      let(:second_month) { first_month + 1.month }

      context "when enrollment covers both months with half_time or above" do
        before do
          create(:nsc_enrollment_term,
                 education_activity: education_activity,
                 enrollment_status: "full_time",
                 term_begin: first_month,
                 term_end: second_month.end_of_month)
        end

        it "adds 80 hours per month (160 total)" do
          expect(progress.total_hours).to eq(160)
        end

        it "meets requirements" do
          expect(progress.meets_requirements).to be(true)
        end
      end

      context "when enrollment only covers one month" do
        before do
          create(:nsc_enrollment_term,
                 education_activity: education_activity,
                 enrollment_status: "full_time",
                 term_begin: first_month,
                 term_end: first_month.end_of_month)
        end

        it "adds 80 hours for covered month only" do
          expect(progress.total_hours).to eq(80)
        end

        it "does not meet requirements (second month has 0 hours)" do
          expect(progress.meets_requirements).to be(false)
        end
      end
    end

    context "when using spring enrollment for summer routing" do
      let(:flow) { create(:activity_flow, reporting_window_months: 2, education_activities_count: 0) }
      let(:education_activity) { create(:education_activity, activity_flow: flow, status: "succeeded") }
      let(:reporting_months) { flow.reporting_months.sort }

      before do
        flow.shift_reporting_window_start!("2025-07-01")
        create(:nsc_enrollment_term,
                  education_activity: education_activity,
                  enrollment_status: "half_time",
                  term_begin: Date.new(2025, 3, 1),
                  term_end: Date.new(2025, 6, 15))
        create(:nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "less_than_half_time",
          term_begin: Date.new(2025, 7, 1),
          term_end: Date.new(2025, 8, 15))
      end


      it "marks each summer reporting month complete" do
        monthly_results = described_class.new(flow).monthly_results.sort_by(&:month)

        expect(monthly_results.map(&:month)).to eq(reporting_months)
        expect(monthly_results.map(&:total_hours)).to eq([ 80, 80 ])
        expect(monthly_results).to all(have_attributes(meets_requirements: true))
      end

      it "meets routing requirements with validated spring carryover data" do
        expect(progress.meets_requirements).to be(true)
        expect(progress.meets_routing_requirements).to be(true)
      end
    end

    context "when using spring enrollment for summer routing with no summer term" do
      let(:flow) { create(:activity_flow, reporting_window_months: 4, education_activities_count: 0) }
      let(:education_activity) do
        create(
          :education_activity,
          activity_flow: flow,
          data_source: :partially_self_attested,
          status: "succeeded"
        )
      end

      before do
        flow.shift_reporting_window_start!("2025-07-01")
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: Date.new(2025, 3, 1),
          term_end: Date.new(2025, 6, 15)
        )
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: Date.new(2025, 9, 1),
          term_end: Date.new(2025, 12, 15)
        )
      end

      it "meets routing requirements with spring carryover and fall enrollment" do
        expect(progress.meets_requirements).to be(true)
        expect(progress.meets_routing_requirements).to be(true)
      end
    end

    context "when summer logic should outrank partial self-attestation in July" do
      let(:flow) { create(:activity_flow, reporting_window_months: 2, education_activities_count: 0) }
      let(:education_activity) do
        create(
          :education_activity,
          activity_flow: flow,
          data_source: :partially_self_attested,
          status: "succeeded"
        )
      end

      before do
        flow.shift_reporting_window_start!("2025-06-01")
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: Date.new(2025, 3, 1),
          term_end: Date.new(2025, 6, 15)
        )
        create(
          :nsc_enrollment_term,
          education_activity: education_activity,
          enrollment_status: "half_time",
          term_begin: Date.new(2025, 7, 1),
          term_end: Date.new(2025, 8, 15)
        )
        create(
          :nsc_enrollment_term,
          :less_than_half_time,
          education_activity: education_activity,
          credit_hours: 4,
          term_begin: Date.new(2025, 6, 1),
          term_end: Date.new(2025, 6, 30)
        )
      end

      it "still meets routing requirements for the reporting range" do
        expect(progress.meets_requirements).to be(true)
        expect(progress.meets_routing_requirements).to be(true)
      end
    end
  end
end
