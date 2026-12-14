require "rails_helper"

RSpec.describe "applicant attribute report label coverage" do # rubocop:disable RSpec/DescribeClass
  let(:client_agencies) { Rails.application.config.client_agencies }
  let(:label_keys) do
    client_agencies.client_agency_ids.flat_map do |agency_id|
      report_fields = "ClientAgency::#{agency_id.camelize}::ReportFields".safe_constantize
      agency_rendered = report_fields&.agency_rendered_applicant_attributes || []

      %i[v1 v2].flat_map do |version|
        (client_agencies[agency_id].applicant_attribute_names(version: version) - agency_rendered).map do |attribute|
          "cbv.applicant_informations.#{agency_id}.fields.#{attribute}.super_one_html"
        end
      end
    end.uniq
  end

  it "checks the client-provided attributes of every agency and API version" do
    expect(label_keys).to include(
      "cbv.applicant_informations.la_ldh.fields.date_of_birth.super_one_html",
      "cbv.applicant_informations.la_ldh.fields.first_name.super_one_html",
      "cbv.applicant_informations.sandbox.fields.individual_id.super_one_html"
    )
  end

  it "skips attributes an agency renders in its own report fields" do
    expect(label_keys).not_to include(
      "cbv.applicant_informations.la_ldh.fields.doc_id.super_one_html",
      "cbv.applicant_informations.la_ldh.fields.individual_id.super_one_html"
    )
  end

  it "defines an English income report label for every client-provided applicant attribute" do
    expect(label_keys.reject { |key| I18n.exists?(key, :en) }).to be_empty
  end
end
