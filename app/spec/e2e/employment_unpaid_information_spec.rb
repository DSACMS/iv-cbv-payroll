require "rails_helper"

RSpec.describe "Unpaid employment information", :js, type: :feature do
  include E2e::TestHelpers
  include_context "activity_hub"

  it "preserves unpaid work through validation, upload, review, and editing" do # rubocop:disable RSpec/MultipleExpectations,RSpec/ExampleLength
    invitation = create(:activity_flow_invitation, client_agency_id: "sandbox")
    visit activities_flow_start_path(token: invitation.auth_token, reporting_window_months: 3)
    click_link I18n.t("activities.entries.show.continue")
    verify_page(page, title: I18n.t("activities.hub.title"))
    flow = ActivityFlow.last
    flow.update!(created_at: Time.zone.local(2026, 1, 26))
    flow.set_required_month_count!(2)
    within("[data-activity-type='employment']") do
      click_button I18n.t("activities.hub.add")
    end
    verify_page(page, title: I18n.t("activities.employment.add_your_work.show.header"))
    choose I18n.t("activities.employment.add_your_work.show.options.unpaid.label"), allow_label_click: true
    click_button I18n.t("continue")
    title = I18n.t("activities.employment_info.unpaid_or_in_kind.title")
    verify_page(page, title: title)
    %w[employer_name street_address street_address_line_2 city state zip_code contact_name contact_email contact_phone_number].each do |field|
      expect(page).to have_selector("label[for='employment_activity_#{field}'] strong")
    end

    accordion_title = I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.title")
    accordion_content = I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.item_1")
    expect(page).to have_no_text(accordion_content)
    click_button accordion_title
    expect(page).to have_text(accordion_content)
    take_percy_snapshot("Unpaid work - work details with guidance expanded")
    click_button accordion_title
    expect(page).to have_no_text(accordion_content)
    expect(page).to have_no_field(I18n.t("activities.employment_info.self_employed"))

    click_button I18n.t("activities.employment_info.continue")
    expect(page).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.employer_name_error"))
    verify_page(page, title: title)
    fill_in I18n.t("activities.employment_info.unpaid_or_in_kind.employer_name"), with: "Example work"
    fill_in I18n.t("activities.employment_info.unpaid_or_in_kind.contact_name"), with: "Example contact"
    click_button I18n.t("activities.employment_info.continue")
    verify_page(page, title: I18n.t("activities.employment.month_selections.edit.unpaid_or_in_kind_title", employer_name: "Example work"))
    expect(page).to have_text(I18n.t("activities.employment.month_selections.edit.unpaid_or_in_kind_description"))
    take_percy_snapshot("Employment - select reporting months")

    activity = EmploymentActivity.last
    first_month, _second_month, third_month = activity.activity_flow.reporting_months
    [ first_month, third_month ].each do |month|
      find("label", text: I18n.l(month, format: :month_year), exact_text: true).click
    end
    click_button I18n.t("activities.employment.month_selections.edit.continue")

    monthly_title = I18n.t("activities.employment.hours_input.unpaid_or_in_kind.heading", organization: "Example work")
    expect(page).to have_selector(".month-indicator",
      text: [ I18n.t("activities.employment.hours_input.month_indicator", current: 1, total: 2), I18n.l(first_month, format: :month) ].join(" "),
      normalize_ws: true
    )
    verify_page(page, title: monthly_title)
    expect(page).to have_text(I18n.t("activities.employment.hours_input.unpaid_or_in_kind.hours_hint"))
    expect(page).to have_no_selector('input[name="employment_activity_month[gross_income]"]')
    expect(page).to have_no_selector('input[type="checkbox"]')
    expect(page).to have_no_selector(".usa-alert--info")
    expect(page).to have_selector('input[name="employment_activity_month[hours]"][required]')
    expect(page).to have_no_selector(".usa-hint--required")
    expect(page).to have_no_text(I18n.t("us_form_with.required_fields_notice_html", asterisk: "*"))
    take_percy_snapshot("Unpaid work - monthly hours")

    fill_in I18n.t("activities.employment.hours_input.unpaid_or_in_kind.hours_label"), with: "0"
    click_button I18n.t("activities.employment.hours_input.continue")
    verify_page(page, title: monthly_title)
    error = ActionView::Base.full_sanitizer.sanitize(
      I18n.t(
        "activities.employment.hours_input.unpaid_or_in_kind.error_body_html",
        month_selection_url: edit_activities_flow_income_employment_month_selection_path(employment_id: activity)
      )
    )
    expect(page).to have_selector(".usa-alert--info", text: error)
    expect(page).to have_no_selector(".usa-alert--error")
    expect(page).to have_selector(".usa-error-message", text: I18n.t("activities.employment.hours_input.unpaid_or_in_kind.field_error"), exact_text: true)
    banner = find(".usa-alert--info")
    month_indicator = find(".month-indicator")
    expect(banner.native.rect.y + banner.native.rect.height).to be <= month_indicator.native.rect.y
    take_percy_snapshot("Unpaid work - invalid hours")
    within(".usa-alert--info") do
      click_link "edit the months you selected"
    end
    verify_page(page, title: I18n.t("activities.employment.month_selections.edit.unpaid_or_in_kind_title", employer_name: "Example work"))
    expect(page).to have_field(I18n.l(first_month, format: :month_year), checked: true, visible: :all)
    click_button I18n.t("activities.employment.month_selections.edit.continue")
    verify_page(page, title: monthly_title)

    fill_in I18n.t("activities.employment.hours_input.unpaid_or_in_kind.hours_label"), with: "12"
    click_button I18n.t("activities.employment.hours_input.continue")
    # Both month forms have the same heading. Wait for the new month before
    # verify_page checks accessibility so Axe does not run during the Turbo visit.
    expect(page).to have_selector(".month-indicator",
      text: [ I18n.t("activities.employment.hours_input.month_indicator", current: 2, total: 2), I18n.l(third_month, format: :month) ].join(" "),
      normalize_ws: true
    )
    verify_page(page, title: monthly_title)
    fill_in I18n.t("activities.employment.hours_input.unpaid_or_in_kind.hours_label"), with: "8"
    click_button I18n.t("activities.employment.hours_input.continue")
    verify_page(page, title: I18n.t("activities.document_uploads.new.title", name: "Example work"))
    take_percy_snapshot("Document upload - supporting document guidance")
    click_button I18n.t("activities.document_uploads.new.continue")
    click_button I18n.t("activities.document_uploads.new.empty_confirmation.continue")

    verify_page(page, title: I18n.t("activities.employment.review.unpaid_title", employer_name: "Example work"))
    expect(page).to have_selector("h2", text: I18n.t("activities.employment.review.unpaid_or_in_kind.work_hours"))
    expect(page).to have_text(I18n.l(first_month, format: :month_year))
    expect(page).to have_text(I18n.l(third_month, format: :month_year))
    expect(page).to have_no_text(I18n.t("activities.employment.review.gross_income"))

    expect(activity).to be_unpaid_or_in_kind
    visit edit_activities_flow_income_employment_path(id: activity)
    verify_page(page, title: title)
    expect(page).to have_field(I18n.t("activities.employment_info.unpaid_or_in_kind.contact_name"), with: "Example contact")
  end
end
