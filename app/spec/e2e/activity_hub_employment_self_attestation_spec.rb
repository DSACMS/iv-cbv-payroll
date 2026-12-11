require "rails_helper"

RSpec.describe "e2e Employment self-attestation review flow", :js, type: :feature do
  include E2e::TestHelpers
  include_context "activity_hub"

  around do |ex|
    override_supported_providers([ :argyle ]) do
      e2e = E2e::MockingService.new(server_url: URI(page.server_url))
      e2e.use_recording("e2e_activity_flow", &ex)
    end
  end

  it "supports editing an employment activity through the full flow" do # rubocop:disable RSpec/ExampleLength,RSpec/MultipleExpectations
    visit URI(root_url).request_uri
    applicant = create(:cbv_applicant, first_name: "Example", last_name: "Member")
    invitation = create(:activity_flow_invitation, client_agency_id: "sandbox", verification_range: "last_12_complete_months", cbv_applicant: applicant)
    visit activities_flow_start_path(token: invitation.auth_token)
    click_link I18n.t("activities.entries.show.continue")
    verify_page(page, title: I18n.t("activities.hub.title"))

    flow = ActivityFlow.last
    expect(page).to have_selector("p",
      text: "#{I18n.t("activities.hub.months_required_label")} #{I18n.t("activities.hub.months_required_any", count: flow.required_month_count)}",
      normalize_ws: true)
    flow.update!(employment_focused: true)
    flow.set_required_month_count!(2)
    expect(flow.reporting_months.size).to eq(12)
    first_selected_month = flow.reporting_months.first
    unselected_month = flow.reporting_months.second
    second_selected_month = flow.reporting_months.last
    first_selected_month_label = I18n.l(first_selected_month, format: :month_year)
    unselected_month_label = I18n.l(unselected_month, format: :month_year)
    second_selected_month_label = I18n.l(second_selected_month, format: :month_year)
    first_selected_month_name = I18n.l(first_selected_month, format: :month)
    second_selected_month_name = I18n.l(second_selected_month, format: :month)

    # --- Step 1: Create a new employment activity ---
    within("[data-activity-type='employment']") do
      click_button I18n.t("activities.hub.add")
    end

    # Add your work page
    verify_page(page, title: I18n.t("activities.employment.add_your_work.show.employment_focused.header"))
    expect(page).to have_text(I18n.t("activities.employment.add_your_work.show.employment_focused.description"))
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    click_button I18n.t("continue")
    expect(page).to have_content(I18n.t("shared.next_path.notice_no_answer"))
    find("label[for='add_work_method_connect_automatically']").click
    click_button I18n.t("continue")

    # Employer search page
    verify_page(page, title: I18n.t("activities.income.employer_searches.show.header"))
    find('.usa-input[type="search"]').fill_in with: "blahblahblah"
    click_button I18n.t("activities.income.employer_searches.show.search")
    verify_page(page, title: I18n.t("activities.income.employer_searches.show.search_results_header"))
    expect(page).to have_selector("strong", text: "Reporting period:")
    expect(page).to have_text(flow.reporting_window_display)
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    expect(page).to have_content(I18n.t("activities.income.employer_searches.employer.search_subheader"))
    click_link I18n.t("activities.income.employer_searches.employer.add_employment_manually")

    verify_page(page, title: I18n.t("activities.employment_info.title"))
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    expect(page).to have_selector("input[name='employment_activity[employer_name]'][required]")
    expect(page).to have_selector("#employment_activity_employer_name[aria-describedby='employer_name_hint']")
    expect(page).to have_selector("#employer_name_hint.usa-hint", text: I18n.t("activities.employment_info.employer_name_hint"))
    expect(page).to have_selector("#employment_activity_street_address[aria-describedby='street_address_hint']")
    expect(page).to have_selector("#street_address_hint.usa-hint", text: I18n.t("activities.employment_info.street_address_hint"))
    expect(page).to have_selector("label[for='employment_activity_street_address'] strong", text: I18n.t("activities.employment_info.street_address"))
    %w[employer_name street_address_line_2 city state zip_code contact_name contact_email contact_phone_number].each do |field|
      expect(page).to have_selector("label[for='employment_activity_#{field}'] strong", text: I18n.t("activities.employment_info.#{field}"))
    end
    fill_in I18n.t("activities.employment_info.employer_name"), with: "Gainesville Wrecking"
    fill_in I18n.t("activities.employment_info.street_address"), with: "942 W Harlan Ave"
    fill_in I18n.t("activities.employment_info.city"), with: "Gainesville"
    fill_in I18n.t("activities.employment_info.state"), with: "Florida"
    find(".usa-combo-box__list-option", text: "Florida (FL)").click
    fill_in I18n.t("activities.employment_info.zip_code"), with: "32611"
    fill_in I18n.t("activities.employment_info.contact_name"), with: "Donny Spears"
    fill_in I18n.t("activities.employment_info.contact_email"), with: "donny@gainesvillewrecking.com"
    fill_in I18n.t("activities.employment_info.contact_phone_number"), with: "(415) 344-8009"
    click_button I18n.t("activities.employment_info.continue")

    # Month selection
    month_selection_title = I18n.t(
      "activities.employment.month_selections.edit.title",
      employer_name: "Gainesville Wrecking"
    )
    verify_page(page, title: month_selection_title)
    expect(page).to have_text(I18n.t("activities.employment.month_selections.edit.employment_focused.description"))
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    expect(page).to have_content(flow.reporting_window_display)
    click_button I18n.t("activities.employment.month_selections.edit.continue")
    expect(page).to have_selector(".usa-alert--error",
      text: I18n.t("activities.employment.month_selections.edit.error_body"))

    [ first_selected_month_label, second_selected_month_label ].each do |month_label|
      find("label", text: month_label, exact_text: true).click
    end
    click_button I18n.t("activities.employment.month_selections.edit.continue")

    # Hours input for the first selected month
    monthly_details_title = I18n.t(
      "activities.employment.hours_input.heading",
      organization: "Gainesville Wrecking"
    )
    expect(page).to have_selector(".month-indicator", text:
      [
        I18n.t(
          "activities.employment.hours_input.month_indicator",
          current: 1,
          total: 2
        ),
        first_selected_month_name
      ].join(" "),
      normalize_ws: true
    )
    verify_page(page, title: monthly_details_title)
    expect(page).to have_selector("h1", text: "Add your income and hours for Gainesville Wrecking")
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    expect(page).to have_no_selector('input[name="no_hours"]', visible: :all)

    page.go_back
    verify_page(page, title: month_selection_title)
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    [ first_selected_month_label, second_selected_month_label ].each do |month_label|
      expect(page).to have_field(month_label, checked: true, visible: :all)
    end
    expect(page).to have_field(unselected_month_label, checked: false, visible: :all)
    click_button I18n.t("activities.employment.month_selections.edit.continue")

    verify_page(page, title: monthly_details_title)
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: first_selected_month_name), with: "500"
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: first_selected_month_name), with: "40"
    click_button I18n.t("activities.employment.hours_input.continue")

    # Both month forms share a heading; wait for the second month before Axe runs.
    expect(page).to have_selector(".month-indicator", text:
      [
        I18n.t(
          "activities.employment.hours_input.month_indicator",
          current: 2,
          total: 2
        ),
        second_selected_month_name
      ].join(" "),
      normalize_ws: true
    )
    verify_page(page, title: monthly_details_title)
    expect(page).to have_no_selector("[data-controller='activity-flow-header']")
    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: second_selected_month_name), with: "300"
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: second_selected_month_name), with: "20"
    click_button I18n.t("activities.employment.hours_input.continue")

    # Document upload page
    verify_page(
      page,
      title: I18n.t("activities.document_uploads.new.employment_or_unpaid.title", name: "Gainesville Wrecking"),
      skip_axe_rules: %w[heading-order]
    )
    click_button I18n.t("activities.document_uploads.new.continue")
    click_button I18n.t("activities.document_uploads.new.empty_confirmation.continue")

    # Review page
    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: "Gainesville Wrecking"))
    expect(page).to have_selector("h1 + p br", visible: :all)
    expect(page).to have_text(I18n.t("activities.employment.review.employment_focused.comment_prompt", agency_initials: I18n.t("shared.agency_acronym.sandbox")))
    expect(page).to have_content "Gainesville Wrecking"
    expect(page).to have_content "942 W Harlan Ave"
    expect(page).to have_content "Donny Spears"
    expect(page).to have_content "donny@gainesvillewrecking.com"
    expect(page).to have_content "$500"
    expect(page).to have_content "40"
    expect(page).to have_content "$300"
    expect(page).to have_content "20"
    expect(page).to have_no_content unselected_month_label

    # --- Step 2: Edit all employer info fields from the review page ---
    # The review page has multiple "Edit" links; target the one next to the employer info heading
    within(".activity-review-edit-header", text: I18n.t("activities.employment.review.employer_info")) do
      edit_link = find("a.usa-link", text: I18n.t("activities.hub.edit"), exact_text: true)
      expect(edit_link["aria-label"]).to eq(
        I18n.t("activities.employment.review.edit_employer", employer_name: "Gainesville Wrecking")
      )
      edit_link.click
    end

    verify_page(page, title: I18n.t("activities.employment_info.edit_title"))

    # Verify all fields are pre-populated with previously entered values
    expect(find_field(I18n.t("activities.employment_info.employer_name")).value).to eq "Gainesville Wrecking"
    expect(find_field(I18n.t("activities.employment_info.street_address")).value).to eq "942 W Harlan Ave"
    expect(find_field(I18n.t("activities.employment_info.city")).value).to eq "Gainesville"
    expect(find_field(I18n.t("activities.employment_info.zip_code")).value).to eq "32611"
    expect(find_field(I18n.t("activities.employment_info.contact_name")).value).to eq "Donny Spears"
    expect(find_field(I18n.t("activities.employment_info.contact_email")).value).to eq "donny@gainesvillewrecking.com"
    expect(find_field(I18n.t("activities.employment_info.contact_phone_number")).value).to eq "(415) 344-8009"

    fill_in I18n.t("activities.employment_info.employer_name"), with: "Updated Employer"
    fill_in I18n.t("activities.employment_info.street_address"), with: "123 New Street"
    fill_in I18n.t("activities.employment_info.city"), with: "Tampa"
    fill_in I18n.t("activities.employment_info.state"), with: "Texas"
    find(".usa-combo-box__list-option", text: "Texas (TX)").click
    fill_in I18n.t("activities.employment_info.zip_code"), with: "75001"
    fill_in I18n.t("activities.employment_info.contact_name"), with: "Jane Smith"
    fill_in I18n.t("activities.employment_info.contact_email"), with: "jane@updatedemployer.com"
    fill_in I18n.t("activities.employment_info.contact_phone_number"), with: "(555) 123-4567"
    click_button I18n.t("activities.hub.save")

    # Review page (creation flow — button should say "Save and add to my report")
    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: "Updated Employer"))
    expect(page).to have_button I18n.t("activities.employment.review.save")
    expect(page).to have_content "123 New Street"
    expect(page).to have_content "Jane Smith"
    expect(page).to have_content "jane@updatedemployer.com"
    expect(page).to have_content "(555) 123-4567"

    # --- Step 3: Edit a single month from the review page ---
    # Month edit links are inside the table; the employer edit link is outside the table
    month_edit_links = all("table a", text: I18n.t("activities.community_service.review.edit"))
    month_edit_links.first.click

    updated_monthly_details_title = I18n.t(
      "activities.employment.hours_input.heading",
      organization: "Updated Employer"
    )
    verify_page(page, title: updated_monthly_details_title)
    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: first_selected_month_name), with: "600"
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: first_selected_month_name), with: "45"
    click_button I18n.t("activities.hub.save")

    # Should go directly back to review, not to the next selected month
    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: "Updated Employer"))
    expect(page).to have_content "$600"
    expect(page).to have_content "45"

    # --- Step 4: Each selected month requires income or hours ---
    # Enter only income for the second selected month
    month_edit_links = all("table a", text: I18n.t("activities.community_service.review.edit"))
    month_edit_links.last.click

    verify_page(page, title: updated_monthly_details_title)
    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: second_selected_month_name), with: "300"
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: second_selected_month_name), with: ""
    click_button I18n.t("activities.hub.save")

    # Should succeed because one field was filled in
    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: "Updated Employer"))

    # Clear both fields for the first selected month
    month_edit_links = all("table a", text: I18n.t("activities.community_service.review.edit"))
    month_edit_links.first.click

    verify_page(page, title: updated_monthly_details_title)

    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: first_selected_month_name), with: ""
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: first_selected_month_name), with: "10"
    click_button I18n.t("activities.hub.save")

    verify_page(page, title: updated_monthly_details_title)
    # Each selected month requires income; hours are optional
    expect(page).to have_selector(
      'input[name="employment_activity_month[gross_income]"][required]'
    )
    expect(page).to have_selector(
      ".usa-alert--info",
      text: ActionView::Base.full_sanitizer.sanitize(I18n.t("activities.employment.hours_input.error_body_html", month_selection_url: ""))
    )
    expect(page).to have_no_selector(".usa-alert--error")
    reporting_for = find("div", text: I18n.t("activities.reporting_for.text_html", name: "Example Member"), exact_text: true)
    banner = find(".usa-alert--info")
    expect(banner.native.rect.y + banner.native.rect.height).to be <= reporting_for.native.rect.y
    expect(page).to have_link("edit the months you selected",
      href: edit_activities_flow_income_employment_month_selection_path(employment_id: flow.employment_activities.last))
    expect(page).to have_selector(
      'input[name="employment_activity_month[gross_income]"].usa-input--error'
    )
    expect(page).to have_selector(".usa-error-message", count: 1)
    expect(page).to have_selector(".usa-error-message", text: I18n.t("activities.employment.hours_input.field_error"), exact_text: true)

    # Zero income is valid when the only invalid field is hours.
    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: first_selected_month_name), with: "0"
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: first_selected_month_name), with: "-1"
    click_button I18n.t("activities.hub.save")
    expect(page).to have_selector('input[name="employment_activity_month[hours]"].usa-input--error')
    verify_page(page, title: updated_monthly_details_title)
    expect(page).to have_no_selector('input[name="employment_activity_month[gross_income]"].usa-input--error')
    expect(page).to have_no_selector(".usa-alert--info")
    expect(page).to have_no_selector(".usa-alert--error")
    expect(page).to have_selector("#employment_activity_month_hours:focus")
    expect(page).to have_no_text(I18n.t("activities.employment.hours_input.field_error"))

    # Fix it — set to valid values and save
    fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: first_selected_month_name), with: "200"
    fill_in I18n.t("activities.employment.hours_input.hours_label", month: first_selected_month_name), with: "10"
    click_button I18n.t("activities.hub.save")

    # Back to review, then finish adding jobs and return to the hub
    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: "Updated Employer"))
    click_button I18n.t("activities.employment.review.save")

    verify_page(page, title: I18n.t("activities.employment.add_your_work.add_jobs.header"))
    expect(page).to have_content(I18n.t("activities.employment.add_your_work.add_jobs.job_manual", name: "Updated Employer"))
    find("label[for='additional_jobs_false']").click
    click_button I18n.t("activities.employment.add_your_work.add_jobs.submit")
    verify_page(page, title: I18n.t("activities.activities.employment_focused_review.header"))

    agency = Rails.application.config.client_agencies["sandbox"]
    payload = JSON.parse(Transmitters::ActivityJsonTransmitter.new(flow.reload, agency).payload)
    expect(payload.dig("ce_report", "review_period")).to eq(
      "start_month" => first_selected_month.strftime("%Y-%m"),
      "end_month" => second_selected_month.strftime("%Y-%m")
    )
    employment = payload.dig("ce_report", "activities", "employment")
    expect(employment.keys).to eq([ first_selected_month, second_selected_month ].map { |month| month.strftime("%Y-%m") })
    expect(employment[first_selected_month.strftime("%Y-%m")].sole).to include(
      "employer_name" => "Updated Employer", "data_source" => "self_attested", "hours" => 10.0, "gross_income" => 200.0
    )
    expect(employment[second_selected_month.strftime("%Y-%m")].sole).to include("gross_income" => 300.0)
  end
end
