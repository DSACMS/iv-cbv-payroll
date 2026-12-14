class ClientAgency::LaLdh::ReportFields < ClientAgency::ReportFields
  def self.agency_rendered_applicant_attributes
    %i[doc_id individual_id]
  end

  def self.caseworker_fields_for(cbv_flow)
    [
      [ ".pdf.caseworker.doc_id", format_string(ClientAgency::LaLdh::Configuration.doc_id(cbv_flow)) ],
      [ ".pdf.caseworker.individual_id", format_string(ClientAgency::LaLdh::Configuration.individual_id(cbv_flow)) ]
    ] + super
  end
end
