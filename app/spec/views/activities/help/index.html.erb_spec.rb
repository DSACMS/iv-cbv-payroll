require "rails_helper"

RSpec.describe "activities/help/index", type: :view do
  let(:content) { Capybara.string(rendered) }
  let(:feedback_section) { content.find("section[aria-labelledby='ce-help-feedback-heading']") }

  before { render }

  it "renders the title, prompt, and all four options" do
    expect(content).to have_selector("h2", text: I18n.t("activities.help.index.title"))
    expect(content).to have_content(I18n.t("activities.help.index.select_prompt"))
    expect(content).to have_link(I18n.t("activities.help.index.information_use"), href: activities_flow_help_topic_path(topic: "how_emmy_uses_information"))
    expect(content).to have_link(I18n.t("activities.help.index.dont_have_all_information"), href: activities_flow_help_topic_path(topic: "dont_have_all_information"))
    expect(content).to have_link(I18n.t("activities.help.index.dont_have_any_information"), href: activities_flow_help_topic_path(topic: "dont_have_any_information"))
    expect(content).to have_link(I18n.t("activities.help.index.running_into_issues"), href: activities_flow_help_topic_path(topic: "running_into_issues"))
  end

  it "separates feedback from the options with a heading and description" do
    expect(feedback_section).to have_selector("h3", text: I18n.t("help.index.feedback_heading"))
    expect(feedback_section).to have_content(I18n.t("help.index.feedback_description"))
  end

  it "renders an outlined feedback link with its icon and opens it in a new tab" do
    expect(feedback_section).to have_selector("a.usa-button--outline.width-full[target='_blank']", text: I18n.t("shared.footer.feedback"))
    expect(feedback_section).to have_selector("svg[aria-hidden='true']")
  end
end
