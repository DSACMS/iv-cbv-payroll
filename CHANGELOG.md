# Changelog

All notable changes to Emmy App are documented here. Each entry is classified
**MAJOR**, **MINOR**, or **PATCH** per the rubric in
[docs/versioning.md](./docs/versioning.md).

MAJOR entries mean states should expect to update training materials or
integrations, and are accompanied by a notification.

## 0.22.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Exit navigation is broken on the job selection screen [(#193)](https://github.com/CMS-Enterprise/emmy-app/pull/193) - Jake Wheeler [[FFS-5316]](https://jiraent.cms.gov/browse/FFS-5316)
- Rename "Job Training" to "Work Program" everywhere in our codebase [(#192)](https://github.com/CMS-Enterprise/emmy-app/pull/192) - krista-skylight [[FFS-4460]](https://jiraent.cms.gov/browse/FFS-4460)
- Add "Help" button and modal to Emmy CE header [(#170)](https://github.com/CMS-Enterprise/emmy-app/pull/170) - Chris [[FFS-5165]](https://jiraent.cms.gov/browse/FFS-5165)
- Update unpaid work field labels and build new month selection/details screens for Work program and Community service [(#191)](https://github.com/CMS-Enterprise/emmy-app/pull/191) - Daphne Gold [[FFS-5154]](https://jiraent.cms.gov/browse/FFS-5154)
- Update Argyle-related Mixpanel tracking to handle three new webhook events [(#165)](https://github.com/CMS-Enterprise/emmy-app/pull/165) - krista-skylight [[FFS-4435]](https://jiraent.cms.gov/browse/FFS-4435)
- change syncing to make it so that its possible to link to the multiple jobs page [(#189)](https://github.com/CMS-Enterprise/emmy-app/pull/189) - iannorriswork [[FFS-5041]](https://jiraent.cms.gov/browse/FFS-5041)
- Update Job screener radio option copy and default accordion state [(#176)](https://github.com/CMS-Enterprise/emmy-app/pull/176) - Jake Wheeler [[FFS-5152]](https://jiraent.cms.gov/browse/FFS-5152)
- add job selection report page [(#188)](https://github.com/CMS-Enterprise/emmy-app/pull/188) - iannorriswork [[FFS-5041]](https://jiraent.cms.gov/browse/FFS-5041)
- Update content on unpaid work and education routing screens for clarity [(#167)](https://github.com/CMS-Enterprise/emmy-app/pull/167) - Jake Wheeler [[FFS-5164]](https://jiraent.cms.gov/browse/FFS-5164)
- Same-term enrollment statuses split into separate enrollments after partially self-attested flow [(#144)](https://github.com/CMS-Enterprise/emmy-app/pull/144) - krista-skylight [[FFS-5147]](https://jiraent.cms.gov/browse/FFS-5147)
- Update Education screener helper text and radio option descriptions [(#162)](https://github.com/CMS-Enterprise/emmy-app/pull/162) - krista-skylight [[FFS-5148]](https://jiraent.cms.gov/browse/FFS-5148)
- Notify users when encrypted or unsafe uploads are rejected [(#140)](https://github.com/CMS-Enterprise/emmy-app/pull/140) - Chris [[FFS-4876]](https://jiraent.cms.gov/browse/FFS-4876)
- Add self-attest link and update helper text on NSC verify enrollment screen [(#166)](https://github.com/CMS-Enterprise/emmy-app/pull/166) - Chris [[FFS-5149]](https://jiraent.cms.gov/browse/FFS-5149)
- Link to submit feedback from the help modal [(#158)](https://github.com/CMS-Enterprise/emmy-app/pull/158) - krista-skylight [[FFS-3408]](https://jiraent.cms.gov/browse/FFS-3408)
- Fix inconsistent vertical spacing on Edit link [(#161)](https://github.com/CMS-Enterprise/emmy-app/pull/161) - Daphne Gold [[FFS-5064]](https://jiraent.cms.gov/browse/FFS-5064)
- Modify schemas in support of returning all eligible jobs f… [(#141)](https://github.com/CMS-Enterprise/emmy-app/pull/141) - iannorriswork [[FFS-5040]](https://jiraent.cms.gov/browse/FFS-5040)
- Implement navigation on new search results page [(#145)](https://github.com/CMS-Enterprise/emmy-app/pull/145) - krista-skylight [[FFS-4306]](https://jiraent.cms.gov/browse/FFS-4306)
- Show required-field asterisks only when the explanatory label is visible [(#139)](https://github.com/CMS-Enterprise/emmy-app/pull/139) - krista-skylight [[FFS-5144]](https://jiraent.cms.gov/browse/FFS-5144)

### Other/Maintenance (Not user facing)
- Bump webmock, selenium-webdriver, rubocop, net-ssh, lookbook, rack, net-sftp, grover
- Only skip host authorization for /health exactly [(#160)](https://github.com/CMS-Enterprise/emmy-app/pull/160) - sean-navapbc [[FFS-5119]](https://jiraent.cms.gov/browse/FFS-5119)
- Add Percy support and inline visual snapshots to our E2E test suite [(#172)](https://github.com/CMS-Enterprise/emmy-app/pull/172) - Daphne Gold [[FFS-4431]](https://jiraent.cms.gov/browse/FFS-4431)
- No ticket: remove dev dependencies from prod image [(#187)](https://github.com/CMS-Enterprise/emmy-app/pull/187) - Jake Wheeler
- fix: patch Ruby/JS dependencies for CVEs flagged by bundler-audit/npm audit [(#186)](https://github.com/CMS-Enterprise/emmy-app/pull/186) - github-actions[bot]
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#184)](https://github.com/CMS-Enterprise/emmy-app/pull/184) - github-actions[bot]
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#174)](https://github.com/CMS-Enterprise/emmy-app/pull/174) - github-actions[bot]
- No ticket: fix PR environment deployment & cleanup jobs [(#171)](https://github.com/CMS-Enterprise/emmy-app/pull/171) - Jake Wheeler
- No ticket: Fix reviewer lottery job [(#168)](https://github.com/CMS-Enterprise/emmy-app/pull/168) - Jake Wheeler
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#157)](https://github.com/CMS-Enterprise/emmy-app/pull/157) - github-actions[bot]
- add ben reviewer lottery [(#163)](https://github.com/CMS-Enterprise/emmy-app/pull/163) - krista-skylight

## 0.21.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Update Enrollment Details page content and accordion labeling [(#119)](https://github.com/CMS-Enterprise/emmy-app/pull/119) - iannorriswork [[FFS-5097]](https://jiraent.cms.gov/browse/FFS-5097)
-  [FFS-4676] add header links [(#122)](https://github.com/CMS-Enterprise/emmy-app/pull/122) - iannorriswork
- Add enrollment details sub-header and display all term-related information in term details table [(#120)](https://github.com/CMS-Enterprise/emmy-app/pull/120) - krista-skylight [[FFS-5105]](https://jiraent.cms.gov/browse/FFS-5105)
- Display "Enrolled" with certification date and self-attested labels in term details table for enrollment status Y [(#121)](https://github.com/CMS-Enterprise/emmy-app/pull/121) - krista-skylight [[FFS-5104]](https://jiraent.cms.gov/browse/FFS-5104)
- tweak to accommodate all employment cases not just one [(#123)](https://github.com/CMS-Enterprise/emmy-app/pull/123) - iannorriswork [[FFS-4969]](https://jiraent.cms.gov/browse/FFS-4969)
- Add helper text to job details pages for Emmy Employment flows [(#115)](https://github.com/CMS-Enterprise/emmy-app/pull/115) - Jake Wheeler [[FFS-4970]](https://jiraent.cms.gov/browse/FFS-4970)

### Other/Maintenance (Not user facing)
- Bump @scalar/api-reference, puppeteer, brakeman, webmock, vitest, bootsnap, vite, puppeteer, view_component, aws-sdk-s3, webmock, datadog, net-ssh, jsdom, vitest, postcss, autoprefixer, actions/setup-java
- fix: patch Ruby/JS dependencies for CVEs flagged by bundler-audit/npm audit [(#156)](https://github.com/CMS-Enterprise/emmy-app/pull/156) - github-actions[bot]
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#143)](https://github.com/CMS-Enterprise/emmy-app/pull/143) - github-actions[bot]
-  Replace Chrome’s incompatible wildcard cleanup with Capybara’s standard reset. [(#146)](https://github.com/CMS-Enterprise/emmy-app/pull/146) - krista-skylight
- fix: patch Ruby/JS dependencies for CVEs flagged by bundler-audit/npm audit [(#108)](https://github.com/CMS-Enterprise/emmy-app/pull/108) - github-actions[bot]
- fix: refresh container OS and Node security updates [(#99)](https://github.com/CMS-Enterprise/emmy-app/pull/99) - github-actions[bot]
- No ticket: Improve CE variant selection in launcher [(#125)](https://github.com/CMS-Enterprise/emmy-app/pull/125) - Jake Wheeler
- tweak prior query to optimize [(#126)](https://github.com/CMS-Enterprise/emmy-app/pull/126) - iannorriswork [[FFS-5117]](https://jiraent.cms.gov/browse/FFS-5117)

## 0.20.0

### User facing changes to Emmy Income + Emmy CE
- No ticket: Improve CE variant selection in launcher [(#125)](https://github.com/CMS-Enterprise/emmy-app/pull/125) - Jake Wheeler
- Add helper text to job details pages for Emmy Employment flows [(#115)](https://github.com/CMS-Enterprise/emmy-app/pull/115) - Jake Wheeler [[FFS-4970]](https://jiraent.cms.gov/browse/FFS-4970)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Add enrollment details sub-header and display all term-related information in term details table [(#120)](https://github.com/CMS-Enterprise/emmy-app/pull/120) - krista-skylight [[FFS-5105]](https://jiraent.cms.gov/browse/FFS-5105)
- Display "Enrolled" with certification date and self-attested labels in term details table for enrollment status Y [(#121)](https://github.com/CMS-Enterprise/emmy-app/pull/121) - krista-skylight [[FFS-5104]](https://jiraent.cms.gov/browse/FFS-5104)

### Other/Maintenance (Not user facing)
- Bump puppeteer, view_component, aws-sdk-s3, webmock, datadog, net-ssh, jsdom, vitest, postcss, autoprefixer, actions/setup-java
- fix: patch Ruby/JS dependencies for CVEs flagged by bundler-audit/npm audit [(#108)](https://github.com/CMS-Enterprise/emmy-app/pull/108) - github-actions[bot]
- fix: refresh container OS and Node security updates [(#99)](https://github.com/CMS-Enterprise/emmy-app/pull/99) - github-actions[bot]
- tweak prior query to optimize [(#126)](https://github.com/CMS-Enterprise/emmy-app/pull/126) - iannorriswork [[FFS-5117]](https://jiraent.cms.gov/browse/FFS-5117)
- tweak to accommodate all employment cases not just one [(#123)](https://github.com/CMS-Enterprise/emmy-app/pull/123) - iannorriswork [[FFS-4969]](https://jiraent.cms.gov/browse/FFS-4969)

## 0.19.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Update Education Review page to surface enrollment certification status and self-attested labels [(#117)](https://github.com/CMS-Enterprise/emmy-app/pull/117) - krista-skylight [[FFS-5103]](https://jiraent.cms.gov/browse/FFS-5103)
- Add seasonal worker guidance accordion (FFS-4969) [(#116)](https://github.com/CMS-Enterprise/emmy-app/pull/116) - iannorriswork
- Sev1: PDF 508 compliance issues [(#102)](https://github.com/CMS-Enterprise/emmy-app/pull/102) - krista-skylight [[FFS-4894]](https://jiraent.cms.gov/browse/FFS-4894)
- Implement backend logic for routing to validated flow for non-enrolled NSC status learners and to expand accordion based on prior enrollment history in current term [(#107)](https://github.com/CMS-Enterprise/emmy-app/pull/107) - krista-skylight [[FFS-5096]](https://jiraent.cms.gov/browse/FFS-5096)
- Update content on job screener page [(#113)](https://github.com/CMS-Enterprise/emmy-app/pull/113) - krista-skylight [[FFS-4968]](https://jiraent.cms.gov/browse/FFS-4968)

### Other/Maintenance (Not user facing)
- Upgrade ruby 3.4.12 -> 3.4.13 [(#118)](https://github.com/CMS-Enterprise/emmy-app/pull/118) - sean-navapbc
- Set additionalProperties to false throughout the JSON API [(#110)](https://github.com/CMS-Enterprise/emmy-app/pull/110) - krista-skylight [[FFS-5065]](https://jiraent.cms.gov/browse/FFS-5065)

## 0.18.2

### User facing changes to Emmy Income + Emmy CE
- Fix security issue in switch_locale_link (Open Redirect) [(#106)](https://github.com/CMS-Enterprise/emmy-app/pull/106) - iannorriswork [[FFS-5117]](https://jiraent.cms.gov/browse/FFS-5117)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Set employment_type for manual Emmy Employment work [(#105)](https://github.com/CMS-Enterprise/emmy-app/pull/105) - Jake Wheeler [[FFS-5094]](https://jiraent.cms.gov/browse/FFS-5094)

### Other/Maintenance (Not user facing)
- Speed up deploys by doing App and Solid Queue in parallel [(#112)](https://github.com/CMS-Enterprise/emmy-app/pull/112) - Tom Dooner

## 0.18.1

### User facing changes to Emmy Income + Emmy CE
- Clarify that red asterisks indicate required form fields [(#96)](https://github.com/CMS-Enterprise/emmy-app/pull/96) - Jake Wheeler [[FFS-5102]](https://jiraent.cms.gov/browse/FFS-5102)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Add unique aria-labels to CE flow Add/Edit links for better accessibility [(#78)](https://github.com/CMS-Enterprise/emmy-app/pull/78) - Chris [[FFS-4888]](https://jiraent.cms.gov/browse/FFS-4888)
- Revert FFS-5057 (splitting of employer_address into line1/line2/city/state/postal_code) [(#104)](https://github.com/CMS-Enterprise/emmy-app/pull/104) - Chris [[FFS-5116]](https://jiraent.cms.gov/browse/FFS-5116)
- Update spanish employer search copy [(#101)](https://github.com/CMS-Enterprise/emmy-app/pull/101) - iannorriswork [[FFS-5049]](https://jiraent.cms.gov/browse/FFS-5049)

### Other/Maintenance (Not user facing)
- Bump i18n-tasks

## 0.18.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Combined JSON + documents delivery for activity flows [(#79)](https://github.com/CMS-Enterprise/emmy-app/pull/79) - Chris [[FFS-5081]](https://jiraent.cms.gov/browse/FFS-5081)
- Implement new employer consent modal [(#76)](https://github.com/CMS-Enterprise/emmy-app/pull/76) - krista-skylight [[FFS-4485]](https://jiraent.cms.gov/browse/FFS-4485)
- Update more documentation references to CMS-Enterprise repo [(#67)](https://github.com/CMS-Enterprise/emmy-app/pull/67) - Tom Dooner [[FFS-4721]](https://jiraent.cms.gov/browse/FFS-4721)
- Allow single-digit months in DateFormatter.parse_month_year - Update … [(#82)](https://github.com/CMS-Enterprise/emmy-app/pull/82) - iannorriswork [[FFS-5074]](https://jiraent.cms.gov/browse/FFS-5074)
- Add confirmation modal on document upload pages to Emmy CE flow [(#72)](https://github.com/CMS-Enterprise/emmy-app/pull/72) - krista-skylight [[FFS-4809]](https://jiraent.cms.gov/browse/FFS-4809)
- Update PDF for the NSC partially self-attested flow [(#73)](https://github.com/CMS-Enterprise/emmy-app/pull/73) - Jake Wheeler [[FFS-5025]](https://jiraent.cms.gov/browse/FFS-5025)

### Other/Maintenance (Not user facing)
- Bump @scalar/api-reference, go_modules, tornado, rspec-rails, prettier, parallel_tests, sass, vite, vcr, postcss-import, puma, selenium-webdriver, soupsieve, net-ssh
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#97)](https://github.com/CMS-Enterprise/emmy-app/pull/97) - github-actions[bot]
- Remove currentEnrollmentStatus filtering in NSC data fetching [(#83)](https://github.com/CMS-Enterprise/emmy-app/pull/83) - iannorriswork [[FFS-4967]](https://jiraent.cms.gov/browse/FFS-4967)
- Split employer_address into separate line1, line2, city, state, and postal_code fields [(#69)](https://github.com/CMS-Enterprise/emmy-app/pull/69) - Chris [[FFS-5057]](https://jiraent.cms.gov/browse/FFS-5057)
- Instrument Mixpanel events for the shared hub-and-spoke pages in Emmy CE [(#70)](https://github.com/CMS-Enterprise/emmy-app/pull/70) - Chris [[FFS-4641]](https://jiraent.cms.gov/browse/FFS-4641)

## 0.17.1

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Update document upload for the NSC partially self-attested flow [(#62)](https://github.com/CMS-Enterprise/emmy-app/pull/62) - Daphne Gold [[FFS-5026]](https://jiraent.cms.gov/browse/FFS-5026)
- Configure Louisiana activity report delivery [(#71)](https://github.com/CMS-Enterprise/emmy-app/pull/71) - Tom Dooner [[FFS-5083]](https://jiraent.cms.gov/browse/FFS-5083)

### Other/Maintenance (Not user facing)
- Instrument Mixpanel events for the Employment Data-Backed flow in Emmy CE [(#66)](https://github.com/CMS-Enterprise/emmy-app/pull/66) - Jake Wheeler [[FFS-4640]](https://jiraent.cms.gov/browse/FFS-4640)

## 0.17.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Fix 500 error on "Add more jobs?" page [(#63)](https://github.com/CMS-Enterprise/emmy-app/pull/63) - Krista Chan [[FFS-5067]](https://jiraent.cms.gov/browse/FFS-5067)
- Keep consent errors visible on Review and Submit [(#2309)](https://github.com/DSACMS/iv-cbv-payroll/pull/2309) - Jake Wheeler [[FFS-5048]](https://jiraent.cms.gov/browse/FFS-5048)
- Add individual id to report [(#2314)](https://github.com/DSACMS/iv-cbv-payroll/pull/2314) - Chris [[FFS-5050]](https://jiraent.cms.gov/browse/FFS-5050)
- Update JSON for the NSC partially self-attested flow [(#2331)](https://github.com/DSACMS/iv-cbv-payroll/pull/2331) - Daphne Gold [[FFS-5024]](https://jiraent.cms.gov/browse/FFS-5024)
- Fix button width on employment month-selection screen [(#2311)](https://github.com/DSACMS/iv-cbv-payroll/pull/2311) - krista-skylight [[FFS-5021]](https://jiraent.cms.gov/browse/FFS-5021)
- Collect missing details in the NSC partially self-attested flow [(#2315)](https://github.com/DSACMS/iv-cbv-payroll/pull/2315) - Daphne Gold [[FFS-5023]](https://jiraent.cms.gov/browse/FFS-5023)
- 1 day of half-time+ enrollment in a month doesn't route users to Review and Submit [(#2297)](https://github.com/DSACMS/iv-cbv-payroll/pull/2297) - Chris [[FFS-5039]](https://jiraent.cms.gov/browse/FFS-5039)
- Cleanup API protocol to make new fields communicated more clearly in specs [(#2310)](https://github.com/DSACMS/iv-cbv-payroll/pull/2310) - iannorriswork [[FFS-5065]](https://jiraent.cms.gov/browse/FFS-5065)
- Display single month in blue sub-header  [(#2300)](https://github.com/DSACMS/iv-cbv-payroll/pull/2300) - krista-skylight [[FFS-5037]](https://jiraent.cms.gov/browse/FFS-5037)
- Fix partially self-attested Education flow Doc Upload "Back" button [(#2295)](https://github.com/DSACMS/iv-cbv-payroll/pull/2295) - Jake Wheeler [[FFS-4877]](https://jiraent.cms.gov/browse/FFS-4877)
- Emmy Employment in-kind work routes to unpaid work flow [(#2294)](https://github.com/DSACMS/iv-cbv-payroll/pull/2294) - krista-skylight [[FFS-5042]](https://jiraent.cms.gov/browse/FFS-5042)

### Other/Maintenance (Not user facing)
- Bump css_parser, sass, datadog, aws-sdk-s3, @rails/actioncable, csv, @scalar/api-reference, vitest, solid_queue, jsdom, sass
- Switch development repository to CMS-Enterprise/emmy-app [(#61)](https://github.com/DSACMS/iv-cbv-payroll/pull/61) - Tom Dooner [[FFS-4721]](https://jiraent.cms.gov/browse/FFS-4721)
- Correct API metadata and self-attested employment documentation for LA [(#2316)](https://github.com/DSACMS/iv-cbv-payroll/pull/2316) - krista-skylight [[FFS-5013]](https://jiraent.cms.gov/browse/FFS-5013)
- Cut over Nava deploy permissions to CMS-Enterprise/emmy-app repo [(#2330)](https://github.com/DSACMS/iv-cbv-payroll/pull/2330) - Tom Dooner [[FFS-4721]](https://jiraent.cms.gov/browse/FFS-4721)
- Upgrade ruby 3.4.9 -> 3.4.12 [(#2329)](https://github.com/DSACMS/iv-cbv-payroll/pull/2329) - Tom Dooner
- Bump rails 8.1.4 -> 8.1.4.1 for vulnerability scan [(#2296)](https://github.com/DSACMS/iv-cbv-payroll/pull/2296) - github-actions[bot]
- Add analytics for the Education Type Selection and "Other" pages [(#2304)](https://github.com/DSACMS/iv-cbv-payroll/pull/2304) - Jake Wheeler [[FFS-4793]](https://jiraent.cms.gov/browse/FFS-4793)
- Update FDSH OAuth token URL to the new one [(#2313)](https://github.com/DSACMS/iv-cbv-payroll/pull/2313) - Tom Dooner
- Instrument Mixpanel events for the Education Data-Backed flow in Emmy CE [(#2289)](https://github.com/DSACMS/iv-cbv-payroll/pull/2289) - Jake Wheeler [[FFS-4639]](https://jiraent.cms.gov/browse/FFS-4639)

## 0.16.0

### User facing changes to Emmy Income + Emmy CE
- Include individual_id in JSON report webhooks when supplied during invitation creation [(#2302)](https://github.com/DSACMS/iv-cbv-payroll/pull/2302) - Chris [[FFS-5050]](https://jiraent.cms.gov/browse/FFS-5050)
- Update employer search alerting [(#2293)](https://github.com/DSACMS/iv-cbv-payroll/pull/2293) - Daphne Gold [[FFS-4946]](https://jiraent.cms.gov/browse/FFS-4946)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Hide “Enrolled” status on the NSC enrollment review page [(#2299)](https://github.com/DSACMS/iv-cbv-payroll/pull/2299) - Daphne Gold [[FFS-5020]](https://jiraent.cms.gov/browse/FFS-5020)
- Self-attested work program review has weird month sorting [(#2291)](https://github.com/DSACMS/iv-cbv-payroll/pull/2291) - krista-skylight [[FFS-5034]](https://jiraent.cms.gov/browse/FFS-5034)

### Other/Maintenance (Not user facing)
- Add mixpanel events to community service [(#2287)](https://github.com/DSACMS/iv-cbv-payroll/pull/2287) - Chris [[FFS-4637]](https://jiraent.cms.gov/browse/FFS-4637)
- Instrument Mixpanel events for the Work Program Self-Attested flow in Emmy CE [(#2286)](https://github.com/DSACMS/iv-cbv-payroll/pull/2286) - krista-skylight [[FFS-4638]](https://jiraent.cms.gov/browse/FFS-4638)
- Advanced launcher updates for Y (enrolled) [(#2298)](https://github.com/DSACMS/iv-cbv-payroll/pull/2298) - Daphne Gold
- Add documentation for CMS API environments [(#2288)](https://github.com/DSACMS/iv-cbv-payroll/pull/2288) - Tom Dooner [[FFS-5030]](https://jiraent.cms.gov/browse/FFS-5030)
- Clarify JSON API metadata documentation [(#2292)](https://github.com/DSACMS/iv-cbv-payroll/pull/2292) - Tom Dooner [[FFS-5032]](https://jiraent.cms.gov/browse/FFS-5032)

## 0.15.0

### User facing changes to Emmy Income + Emmy CE
- Update review and submit page alerting [(#2284)](https://github.com/DSACMS/iv-cbv-payroll/pull/2284) - Daphne Gold [[FFS-4947]](https://jiraent.cms.gov/browse/FFS-4947)
- Add manual expiration of tokenized links [(#2234)](https://github.com/DSACMS/iv-cbv-payroll/pull/2234) - Chris [[FFS-4827]](https://jiraent.cms.gov/browse/FFS-4827)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Education term entry validation update [(#2267)](https://github.com/DSACMS/iv-cbv-payroll/pull/2267) - Jake Wheeler [[FFS-4952]](https://jiraent.cms.gov/browse/FFS-4952)
- Update employment flow validation UI [(#2262)](https://github.com/DSACMS/iv-cbv-payroll/pull/2262) - Jake Wheeler [[FFS-4950]](https://jiraent.cms.gov/browse/FFS-4950)
- Fix monthly details table for payroll connected jobs in Emmy Employment [(#2278)](https://github.com/DSACMS/iv-cbv-payroll/pull/2278) - Chris [[FFS-4953]](https://jiraent.cms.gov/browse/FFS-4953)
- CS/WP month entry validation update [(#2266)](https://github.com/DSACMS/iv-cbv-payroll/pull/2266) - krista-skylight [[FFS-4951]](https://jiraent.cms.gov/browse/FFS-4951)
- implement review and submit [(#2250)](https://github.com/DSACMS/iv-cbv-payroll/pull/2250) - Chris [[FFS-4937]](https://jiraent.cms.gov/browse/FFS-4937)
- Remove gross income from unpaid work [(#2264)](https://github.com/DSACMS/iv-cbv-payroll/pull/2264) - Chris [[FFS-4975]](https://jiraent.cms.gov/browse/FFS-4975)
- Month selection input screens error handling [(#2260)](https://github.com/DSACMS/iv-cbv-payroll/pull/2260) - krista-skylight [[FFS-4945]](https://jiraent.cms.gov/browse/FFS-4945)
- Self-attestation validation updates [(#2259)](https://github.com/DSACMS/iv-cbv-payroll/pull/2259) - Jake Wheeler [[FFS-4949]](https://jiraent.cms.gov/browse/FFS-4949)
- Update activity hub alerting [(#2261)](https://github.com/DSACMS/iv-cbv-payroll/pull/2261) - Daphne Gold [[FFS-4948]](https://jiraent.cms.gov/browse/FFS-4948)
- Update Employment screener alert banner [(#2252)](https://github.com/DSACMS/iv-cbv-payroll/pull/2252) - Jake Wheeler [[FFS-4943]](https://jiraent.cms.gov/browse/FFS-4943)
- Remove nsc_withdrawn field and regroup NSC enrollment statuses [(#2254)](https://github.com/DSACMS/iv-cbv-payroll/pull/2254) - krista-skylight [[FFS-5014]](https://jiraent.cms.gov/browse/FFS-5014)
- Implement Enrollment details page [(#2248)](https://github.com/DSACMS/iv-cbv-payroll/pull/2248) - krista-skylight [[FFS-4936]](https://jiraent.cms.gov/browse/FFS-4936)
- Update Education screener alert banner [(#2258)](https://github.com/DSACMS/iv-cbv-payroll/pull/2258) - Daphne Gold [[FFS-4944]](https://jiraent.cms.gov/browse/FFS-4944)
- One-time use CE and Employment links [(#2230)](https://github.com/DSACMS/iv-cbv-payroll/pull/2230) - krista-skylight [[FFS-4962]](https://jiraent.cms.gov/browse/FFS-4962)
- Update legal agreement checkbox content on review and submit page [(#2235)](https://github.com/DSACMS/iv-cbv-payroll/pull/2235) - Jake Wheeler [[FFS-4957]](https://jiraent.cms.gov/browse/FFS-4957)
- Set employment_type to null for self-attested employment entries [(#2257)](https://github.com/DSACMS/iv-cbv-payroll/pull/2257) - Daphne Gold [[FFS-4961]](https://jiraent.cms.gov/browse/FFS-4961)

### Other/Maintenance (Not user facing)
- Bump net-sftp, postcss, @scalar/api-reference, bootsnap, rubocop, autoprefixer, view_component, github.com/go-jose/go-jose/v4, pip
- Add launcher case for "Enrollment-only" and improve docs [(#2228)](https://github.com/DSACMS/iv-cbv-payroll/pull/2228) - Tom Dooner
- Remove unused Webpack tooling [(#2285)](https://github.com/DSACMS/iv-cbv-payroll/pull/2285) - Daphne Gold
- fix: patch Ruby/JS dependencies for CVEs flagged by bundler-audit/npm audit [(#2279)](https://github.com/DSACMS/iv-cbv-payroll/pull/2279) - github-actions[bot]
- Fix false pass in npm audit check [(#2280)](https://github.com/DSACMS/iv-cbv-payroll/pull/2280) - Daphne Gold
- readme update [(#2263)](https://github.com/DSACMS/iv-cbv-payroll/pull/2263) - Nočnica Mellifera [[FFS-4927]](https://jiraent.cms.gov/browse/FFS-4927)

## 0.14.0

### User facing changes to Emmy Income + Emmy CE
- No ticket: fix for json package bump regression [(#2253)](https://github.com/DSACMS/iv-cbv-payroll/pull/2253) - Tim Miller

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Enrollment details de-dupe records [(#2247)](https://github.com/DSACMS/iv-cbv-payroll/pull/2247) - Daphne Gold [[FFS-4935]](https://jiraent.cms.gov/browse/FFS-4935)
- Implement .gov banner in CMS infra [(#2229)](https://github.com/DSACMS/iv-cbv-payroll/pull/2229) - Jake Wheeler [[FFS-4833]](https://jiraent.cms.gov/browse/FFS-4833)
- Add agency/CMS branding to header/footer [(#2217)](https://github.com/DSACMS/iv-cbv-payroll/pull/2217) - Chris [[FFS-4924]](https://jiraent.cms.gov/browse/FFS-4924)
- update copy unpaid only v2 [(#2203)](https://github.com/DSACMS/iv-cbv-payroll/pull/2203) - Chris [[FFS-4863]](https://jiraent.cms.gov/browse/FFS-4863)
- Add dismissible unpaid work alert [(#2218)](https://github.com/DSACMS/iv-cbv-payroll/pull/2218) - Tom Dooner [[FFS-4930]](https://jiraent.cms.gov/browse/FFS-4930)
- Update Review and submit page static content [(#2231)](https://github.com/DSACMS/iv-cbv-payroll/pull/2231) - Daphne Gold [[FFS-4934]](https://jiraent.cms.gov/browse/FFS-4934)
- Implement CE completion screen copy updates [(#2227)](https://github.com/DSACMS/iv-cbv-payroll/pull/2227) - Daphne Gold [[FFS-4873]](https://jiraent.cms.gov/browse/FFS-4873)
- Persist schoolCertifiedOnDate and withdrawn status [(#2225)](https://github.com/DSACMS/iv-cbv-payroll/pull/2225) - krista-skylight [[FFS-4974]](https://jiraent.cms.gov/browse/FFS-4974)
- Redact CE flow data (ActivityFlow, Household, Identity, activities) parallel to Income flow [(#2204)](https://github.com/DSACMS/iv-cbv-payroll/pull/2204) - krista-skylight [[FFS-4829]](https://jiraent.cms.gov/browse/FFS-4829)
- Add "Common questions" section and content to Activity Hub [(#2220)](https://github.com/DSACMS/iv-cbv-payroll/pull/2220) - Jake Wheeler [[FFS-4931]](https://jiraent.cms.gov/browse/FFS-4931)
- Update Activity Hub heading elements [(#2222)](https://github.com/DSACMS/iv-cbv-payroll/pull/2222) - Daphne Gold [[FFS-4929]](https://jiraent.cms.gov/browse/FFS-4929)
- Disable progress indicator across pages [(#2219)](https://github.com/DSACMS/iv-cbv-payroll/pull/2219) - Daphne Gold [[FFS-4928]](https://jiraent.cms.gov/browse/FFS-4928)
- Add expired invitation page for CE flows [(#2216)](https://github.com/DSACMS/iv-cbv-payroll/pull/2216) - krista-skylight [[FFS-4923]](https://jiraent.cms.gov/browse/FFS-4923)
- Consolidate maintenance under ENABLED_ALERTS [(#2211)](https://github.com/DSACMS/iv-cbv-payroll/pull/2211) - Tom Dooner [[FFS-4942]](https://jiraent.cms.gov/browse/FFS-4942)
- Add the full-site technical difficulties alert [(#2210)](https://github.com/DSACMS/iv-cbv-payroll/pull/2210) - Tom Dooner [[FFS-4940]](https://jiraent.cms.gov/browse/FFS-4940)
- Show alerts for delayed payroll synchronizations [(#2209)](https://github.com/DSACMS/iv-cbv-payroll/pull/2209) - Tom Dooner [[FFS-4938]](https://jiraent.cms.gov/browse/FFS-4938)
- Add the aggregator outage alert [(#2207)](https://github.com/DSACMS/iv-cbv-payroll/pull/2207) - Tom Dooner [[FFS-4939]](https://jiraent.cms.gov/browse/FFS-4939)
- Replace the site alert flag with ENABLED_ALERTS [(#2206)](https://github.com/DSACMS/iv-cbv-payroll/pull/2206) - Tom Dooner [[FFS-4941]](https://jiraent.cms.gov/browse/FFS-4941)
- Tweak OpenAPI documentation [(#2215)](https://github.com/DSACMS/iv-cbv-payroll/pull/2215) - Tom Dooner
- CE flow invitation expiration [(#2187)](https://github.com/DSACMS/iv-cbv-payroll/pull/2187) - Jake Wheeler [[FFS-4828]](https://jiraent.cms.gov/browse/FFS-4828)
- Update Education "Other" page to route to unpaid work [(#2184)](https://github.com/DSACMS/iv-cbv-payroll/pull/2184) - Chris [[FFS-4915]](https://jiraent.cms.gov/browse/FFS-4915)
- Add webhooks to OpenAPI documentation [(#2212)](https://github.com/DSACMS/iv-cbv-payroll/pull/2212) - Tom Dooner

### Other/Maintenance (Not user facing)
- Bump net-ssh, webmock, pry, webpack, vite, postcss, jsdom, sass, newrelic_rpm, net-sftp, fast-uri, json, certifi, github.com/klauspost/compress
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#2233)](https://github.com/DSACMS/iv-cbv-payroll/pull/2233) - github-actions[bot]
- fix: patch Ruby/JS dependencies for CVEs flagged by bundler-audit/npm audit [(#2232)](https://github.com/DSACMS/iv-cbv-payroll/pull/2232) - github-actions[bot]

## 0.12.0

### User facing changes to Emmy Income + Emmy CE
- Readable error alerts and inline errors [(#2178)](https://github.com/DSACMS/iv-cbv-payroll/pull/2178) - Chris [[FFS-4893]](https://jiraent.cms.gov/browse/FFS-4893)
- Tables have an associated accessible name [(#2180)](https://github.com/DSACMS/iv-cbv-payroll/pull/2180) - Jake Wheeler [[FFS-4891]](https://jiraent.cms.gov/browse/FFS-4891)
- Use `aria-describedby` for form hint text [(#2183)](https://github.com/DSACMS/iv-cbv-payroll/pull/2183) - Daphne Gold [[FFS-4890]](https://jiraent.cms.gov/browse/FFS-4890)
- Required form fields should be identifiable [(#2165)](https://github.com/DSACMS/iv-cbv-payroll/pull/2165) - Jake Wheeler [[FFS-4892]](https://jiraent.cms.gov/browse/FFS-4892)
- Employer search assitive tech tab reading [(#2163)](https://github.com/DSACMS/iv-cbv-payroll/pull/2163) - Chris [[FFS-4889]](https://jiraent.cms.gov/browse/FFS-4889)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Add unpaid-only community engagement reporting [(#2157)](https://github.com/DSACMS/iv-cbv-payroll/pull/2157) - Tom Dooner [[FFS-4860]](https://jiraent.cms.gov/browse/FFS-4860)
- Update Education Review, Review and Submit, PDF [(#2179)](https://github.com/DSACMS/iv-cbv-payroll/pull/2179) - Daphne Gold [[FFS-4871]](https://jiraent.cms.gov/browse/FFS-4871)
- Update upload supporting docs page [(#2154)](https://github.com/DSACMS/iv-cbv-payroll/pull/2154) - krista-skylight [[FFS-4870]](https://jiraent.cms.gov/browse/FFS-4870)
- Ensure "Reporting for (name)" header appears throughout Emmy CE and Employment flows [(#2161)](https://github.com/DSACMS/iv-cbv-payroll/pull/2161) - Jake Wheeler [[FFS-4862]](https://jiraent.cms.gov/browse/FFS-4862)
- Create 'Add a term' for education activity [(#2164)](https://github.com/DSACMS/iv-cbv-payroll/pull/2164) - Daphne Gold [[FFS-4868]](https://jiraent.cms.gov/browse/FFS-4868)
- Make gross_income required [(#2160)](https://github.com/DSACMS/iv-cbv-payroll/pull/2160) - Chris [[FFS-4895]](https://jiraent.cms.gov/browse/FFS-4895)

### Other/Maintenance (Not user facing)
- Bump @scalar/api-reference, net-imap, faraday, selenium-webdriver, webpack, vitest, postcss, axe-core-rspec, prettier, vite, css_parser, rails, postcss-nesting, aws-sdk-s3, test-prof, vitest, net-ssh, happy-dom
- Remove remnants of pre-populated activities [(#2188)](https://github.com/DSACMS/iv-cbv-payroll/pull/2188) - Tom Dooner
- Add OpenAI Codex to the PR template [(#2189)](https://github.com/DSACMS/iv-cbv-payroll/pull/2189) - Tom Dooner
- Close SFTP session connection [(#2191)](https://github.com/DSACMS/iv-cbv-payroll/pull/2191) - Jake Wheeler
- Align schema column order with Rails 8.1.4 [(#2186)](https://github.com/DSACMS/iv-cbv-payroll/pull/2186) - Daphne Gold
- Add monitoring and alerting for CMS Data Services Hub connectivity failures (e.g. NSC API errors, cert expiry). [(#2075)](https://github.com/DSACMS/iv-cbv-payroll/pull/2075) - krista-skylight
- Update reviewer lottery [(#2185)](https://github.com/DSACMS/iv-cbv-payroll/pull/2185) - Daphne Gold
- Commit schema update [(#2182)](https://github.com/DSACMS/iv-cbv-payroll/pull/2182) - Daphne Gold
- Update schema to match implementation [(#2181)](https://github.com/DSACMS/iv-cbv-payroll/pull/2181) - Chris [[FFS-4896]](https://jiraent.cms.gov/browse/FFS-4896)
- Add education_type field to 3 places [(#2158)](https://github.com/DSACMS/iv-cbv-payroll/pull/2158) - krista-skylight [[FFS-4903]](https://jiraent.cms.gov/browse/FFS-4903)
- fix: patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#2162)](https://github.com/DSACMS/iv-cbv-payroll/pull/2162) - github-actions[bot]

## 0.11.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Update "Success" page for Employment-focused ActivityFlow [(#2156)](https://github.com/DSACMS/iv-cbv-payroll/pull/2156) - Jake Wheeler [[FFS-4857]](https://jiraent.cms.gov/browse/FFS-4857)
- custom submit page [(#2147)](https://github.com/DSACMS/iv-cbv-payroll/pull/2147) - Chris [[FFS-4864]](https://jiraent.cms.gov/browse/FFS-4864)
- add report variant to json [(#2159)](https://github.com/DSACMS/iv-cbv-payroll/pull/2159) - Chris [[FFS-4856]](https://jiraent.cms.gov/browse/FFS-4856)
- Add report_variant to CeReport [(#2155)](https://github.com/DSACMS/iv-cbv-payroll/pull/2155) - Chris [[FFS-4856]](https://jiraent.cms.gov/browse/FFS-4856)
- Update Education self-attestation flow school info page [(#2153)](https://github.com/DSACMS/iv-cbv-payroll/pull/2153) - Daphne Gold [[FFS-4867]](https://jiraent.cms.gov/browse/FFS-4867)
- Update copy on shared Employment-focused ActivityFlow pages [(#2133)](https://github.com/DSACMS/iv-cbv-payroll/pull/2133) - krista-skylight [[FFS-4865]](https://jiraent.cms.gov/browse/FFS-4865)
- Add another job page [(#2132)](https://github.com/DSACMS/iv-cbv-payroll/pull/2132) - Chris [[FFS-4861]](https://jiraent.cms.gov/browse/FFS-4861)
- Document Education JSON transmissions [(#2148)](https://github.com/DSACMS/iv-cbv-payroll/pull/2148) - Daphne Gold [[FFS-4919]](https://jiraent.cms.gov/browse/FFS-4919)

### Other/Maintenance (Not user facing)
- Bump json, pg, newrelic_rpm, brakeman, sass, vite, pip, @scalar/api-reference, postcss-nesting, aws-sdk-s3, jsdom
- v2 api docs [(#2149)](https://github.com/DSACMS/iv-cbv-payroll/pull/2149) - Chris [[FFS-4887]](https://jiraent.cms.gov/browse/FFS-4887)
- Fix markdownlint for your-agency.gov links [(#2150)](https://github.com/DSACMS/iv-cbv-payroll/pull/2150) - Tom Dooner
- [No ticket] Run dependabot on mondays [(#2151)](https://github.com/DSACMS/iv-cbv-payroll/pull/2151) - Chris
- Update documentation about release process [(#2134)](https://github.com/DSACMS/iv-cbv-payroll/pull/2134) - Nočnica Mellifera [[FFS-4720]](https://jiraent.cms.gov/browse/FFS-4720)
- Update documentation to remove Emmy API references [(#2073)](https://github.com/DSACMS/iv-cbv-payroll/pull/2073) - Nočnica Mellifera [[FFS-4708]](https://jiraent.cms.gov/browse/FFS-4708)
- Add Rspec style preference to AGENTS.md [(#2135)](https://github.com/DSACMS/iv-cbv-payroll/pull/2135) - Tom Dooner

## 0.10.0

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Add employment activities to ActivityJsonTransmitter [(#2130)](https://github.com/DSACMS/iv-cbv-payroll/pull/2130) - Tom Dooner [[FFS-4770]](https://jiraent.cms.gov/browse/FFS-4770)
- Add employment-focused entry page [(#2129)](https://github.com/DSACMS/iv-cbv-payroll/pull/2129) - Chris [[FFS-4859]](https://jiraent.cms.gov/browse/FFS-4859)
- Add education activities to ActivityJsonTransmitter [(#2131)](https://github.com/DSACMS/iv-cbv-payroll/pull/2131) - Daphne Gold [[FFS-4769]](https://jiraent.cms.gov/browse/FFS-4769)
- Update CE timeout page [(#2124)](https://github.com/DSACMS/iv-cbv-payroll/pull/2124) - Jake Wheeler [[FFS-4848]](https://jiraent.cms.gov/browse/FFS-4848)
- Add employment-focused Tokenized API endpoint [(#2112)](https://github.com/DSACMS/iv-cbv-payroll/pull/2112) - Chris [[FFS-4858]](https://jiraent.cms.gov/browse/FFS-4858)
- Update doc upload and review pages for unpaid/in-kind work in Emmy CE manual reporting flow [(#2125)](https://github.com/DSACMS/iv-cbv-payroll/pull/2125) - Daphne Gold [[FFS-4808]](https://jiraent.cms.gov/browse/FFS-4808)
- Update API Docs generation to occur on DSACMS/iv-cbv-payroll [(#2123)](https://github.com/DSACMS/iv-cbv-payroll/pull/2123) - Tom Dooner [[FFS-4389]](https://jiraent.cms.gov/browse/FFS-4389)
- Generate and publish OpenAPI developer documentation [(#2107)](https://github.com/DSACMS/iv-cbv-payroll/pull/2107) - Tom Dooner [[FFS-4389]](https://jiraent.cms.gov/browse/FFS-4389)

### Other/Maintenance (Not user facing)
- Bump vitest
- Update readme to keep testing flow up to date [(#2128)](https://github.com/DSACMS/iv-cbv-payroll/pull/2128) - iannorriswork
- No ticket: Update PR template to include new test deployment job link [(#2127)](https://github.com/DSACMS/iv-cbv-payroll/pull/2127) - Jake Wheeler
- Add Mixpanel events for employment month selection page [(#2126)](https://github.com/DSACMS/iv-cbv-payroll/pull/2126) - Daphne Gold [[FFS-4850]](https://jiraent.cms.gov/browse/FFS-4850)

## 0.9.0

### User facing changes to Emmy Income + Emmy CE
- Handle employer search timeouts gracefully [(#2101)](https://github.com/DSACMS/iv-cbv-payroll/pull/2101) - Jake Wheeler [[FFS-4849]](https://jiraent.cms.gov/browse/FFS-4849)
- No ticket: add asset to allow PDF to render [(#2100)](https://github.com/DSACMS/iv-cbv-payroll/pull/2100) - Tim Miller
- Update Argyle FLOW_ID to new account's flow [(#2079)](https://github.com/DSACMS/iv-cbv-payroll/pull/2079) - Tom Dooner [[FFS-4843]](https://jiraent.cms.gov/browse/FFS-4843)
- Set the default CBV invitation link expiration to 75 days for the Louisiana (LA) agency [(#2082)](https://github.com/DSACMS/iv-cbv-payroll/pull/2082) - Jake Wheeler [[FFS-4830]](https://jiraent.cms.gov/browse/FFS-4830)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Update month selection and monthly details pages for unpaid/in-kind work in Emmy CE manual reporting flow [(#2111)](https://github.com/DSACMS/iv-cbv-payroll/pull/2111) - Daphne Gold [[FFS-4807]](https://jiraent.cms.gov/browse/FFS-4807)
- Add an environment variable to disable NSC in a given environment, forcing the Education flow to self-attestation only. [(#2047)](https://github.com/DSACMS/iv-cbv-payroll/pull/2047) - krista-skylight [[FFS-4713]](https://jiraent.cms.gov/browse/FFS-4713)
- Add headers to outbound document API [(#2102)](https://github.com/DSACMS/iv-cbv-payroll/pull/2102) - Daphne Gold [[FFS-4847]](https://jiraent.cms.gov/browse/FFS-4847)
- update v2 with latest [(#2105)](https://github.com/DSACMS/iv-cbv-payroll/pull/2105) - Chris [[FFS-4853]](https://jiraent.cms.gov/browse/FFS-4853)
- Remove prefilled activities [(#2070)](https://github.com/DSACMS/iv-cbv-payroll/pull/2070) - Chris [[FFS-4798]](https://jiraent.cms.gov/browse/FFS-4798)
- File type and max size settings for LA [(#2098)](https://github.com/DSACMS/iv-cbv-payroll/pull/2098) - Daphne Gold [[FFS-4846]](https://jiraent.cms.gov/browse/FFS-4846)
- Create v2 Invitations API separate endpoints [(#2078)](https://github.com/DSACMS/iv-cbv-payroll/pull/2078) - Chris [[FFS-4797]](https://jiraent.cms.gov/browse/FFS-4797)
- Create Aggregators::Sdk::NscFdshService for FDSH NSC test connection [(#2058)](https://github.com/DSACMS/iv-cbv-payroll/pull/2058) - Tom Dooner [[FFS-4711]](https://jiraent.cms.gov/browse/FFS-4711)
- Change content on employment information page for unpaid/in-kind work in Emmy CE manual reporting flow [(#2081)](https://github.com/DSACMS/iv-cbv-payroll/pull/2081) - Daphne Gold [[FFS-4805]](https://jiraent.cms.gov/browse/FFS-4805)

### Other/Maintenance (Not user facing)
- Bump vite, sass, @rails/actioncable, newrelic_rpm, parallel_tests, aws-sdk-s3, datadog, prettier, rubocop, autoprefixer, webpack, jsdom, vitest, datadog, prettier, faraday, go.opentelemetry.io/otel/sdk, aws-sdk-s3
- Create employment activity flow data model [(#2106)](https://github.com/DSACMS/iv-cbv-payroll/pull/2106) - Chris [[FFS-4855]](https://jiraent.cms.gov/browse/FFS-4855)
- Fix redaction for Argyle accounts linked previously [(#2097)](https://github.com/DSACMS/iv-cbv-payroll/pull/2097) - Tom Dooner [[FFS-4843]](https://jiraent.cms.gov/browse/FFS-4843)
- Fix Axe failures in E2E tests from Turbo navigation [(#2099)](https://github.com/DSACMS/iv-cbv-payroll/pull/2099) - Tim Miller
- Update markdown link checker to retry on 429 status [(#2108)](https://github.com/DSACMS/iv-cbv-payroll/pull/2108) - Tom Dooner
- Patch Dockerfile for OS-level CVEs flagged by Trivy/Anchore [(#2109)](https://github.com/DSACMS/iv-cbv-payroll/pull/2109) - github-actions[bot]
- No ticket: update AI attestation template [(#2103)](https://github.com/DSACMS/iv-cbv-payroll/pull/2103) - Tim Miller
- Add scripts to enable site alert and maintenance mode [(#2094)](https://github.com/DSACMS/iv-cbv-payroll/pull/2094) - Tom Dooner [[FFS-4841]](https://jiraent.cms.gov/browse/FFS-4841)
- Release 0.8.0 [(#2096)](https://github.com/DSACMS/iv-cbv-payroll/pull/2096) - Tom Dooner

## 0.8.0

### User facing changes to Emmy Income + Emmy CE
- Update Argyle FLOW_ID to new account's flow [(#2079)](https://github.com/DSACMS/iv-cbv-payroll/pull/2079) - Tom Dooner [[FFS-4843]](https://jiraent.cms.gov/browse/FFS-4843)
- Set the default CBV invitation link expiration to 75 days for the Louisiana (LA) agency [(#2082)](https://github.com/DSACMS/iv-cbv-payroll/pull/2082) - Jake Wheeler [[FFS-4830]](https://jiraent.cms.gov/browse/FFS-4830)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Change content on employment information page for unpaid/in-kind work in Emmy CE manual reporting flow [(#2081)](https://github.com/DSACMS/iv-cbv-payroll/pull/2081) - Daphne Gold [[FFS-4805]](https://jiraent.cms.gov/browse/FFS-4805)

### Other/Maintenance (Not user facing)
- Bump aws-sdk-s3

## 0.7.0

### User facing changes to Emmy Income + Emmy CE
- Alternate text for images [(#2050)](https://github.com/DSACMS/iv-cbv-payroll/pull/2050) - Chris [[FFS-4819]](https://jiraent.cms.gov/browse/FFS-4819)
- Make alerts accessible [(#2055)](https://github.com/DSACMS/iv-cbv-payroll/pull/2055) - Chris [[FFS-4818]](https://jiraent.cms.gov/browse/FFS-4818)

### Emmy Income only user facing changes
- No changes, nothing to review!

### Emmy CE only user facing changes
- Update monthly details pages for paid work in Emmy CE manual reporting flow [(#2077)](https://github.com/DSACMS/iv-cbv-payroll/pull/2077) - Daphne Gold [[FFS-4822]](https://jiraent.cms.gov/browse/FFS-4822)
- Implement Education "Other" page (and its radio button) [(#2076)](https://github.com/DSACMS/iv-cbv-payroll/pull/2076) - krista-skylight [[FFS-4792]](https://jiraent.cms.gov/browse/FFS-4792)

### Other/Maintenance (Not user facing)
- Trigger AI workflows when draft PRs are ready for review [(#2080)](https://github.com/DSACMS/iv-cbv-payroll/pull/2080) - Daphne Gold
- No ticket: v0.6.0 version bump [(#2074)](https://github.com/DSACMS/iv-cbv-payroll/pull/2074) - Tim Miller

## 0.6.0

### Emmy Income only user facing changes
- No changes!

### Emmy CE only user facing changes
- Add month selection page to Emmy CE Employment flow [(#2071)](https://github.com/DSACMS/iv-cbv-payroll/pull/2071) - Daphne Gold [[FFS-4804]](https://jiraent.cms.gov/browse/FFS-4804)
- Implement Education type selection screen [(#2057)](https://github.com/DSACMS/iv-cbv-payroll/pull/2057) - krista-skylight [[FFS-4791]](https://jiraent.cms.gov/browse/FFS-4791)
- Create ActivityJsonTransmitter (with the 2 self-attested activity types) [(#2031)](https://github.com/DSACMS/iv-cbv-payroll/pull/2031) - Ben Calegari [[FFS-4768]](https://jiraent.cms.gov/browse/FFS-4768)
- FFS-4803: Update content on "Choose how you want to add your work" page on Emmy CE Employment flow, Update helper text on employment information page for paid work in Emmy CE manual reporting flow [(#2052)](https://github.com/DSACMS/iv-cbv-payroll/pull/2052) - Daphne Gold [[FFS-4802]](https://jiraent.cms.gov/browse/FFS-4802)

### Other/Maintenance (Not user facing)
- Create v2 invitations api [(#2033)](https://github.com/DSACMS/iv-cbv-payroll/pull/2033) - Chris [[FFS-4796]](https://jiraent.cms.gov/browse/FFS-4796)
- Bump aws-sdk-s3, vite, happy-dom, autoprefixer, postcss, sass, net-imap, selenium-webdriver, mission_control-jobs, css_parser
- fix: app/analytics/requirements.txt to reduce vulnerabilities [(#2072)](https://github.com/DSACMS/iv-cbv-payroll/pull/2072) - Tim Miller
- Remove bencalegari from reviewer lottery [(#2056)](https://github.com/DSACMS/iv-cbv-payroll/pull/2056) - krista-skylight
- Add environment selection to deploy script [(#2049)](https://github.com/DSACMS/iv-cbv-payroll/pull/2049) - Tom Dooner [[FFS-4794]](https://jiraent.cms.gov/browse/FFS-4794)

## 0.5.0

### Emmy Income only user facing changes
- No changes!

### Emmy CE only user facing changes
- CE PDF Implementation [(#2035)](https://github.com/DSACMS/iv-cbv-payroll/pull/2035) - Daphne Gold [[FFS-4718]](https://jiraent.cms.gov/browse/FFS-4718)
- Remove help link [(#2043)](https://github.com/DSACMS/iv-cbv-payroll/pull/2043) - Chris [[FFS-4642]](https://jiraent.cms.gov/browse/FFS-4642)
- Hide language selector [(#2029)](https://github.com/DSACMS/iv-cbv-payroll/pull/2029) - Chris [[FFS-4642]](https://jiraent.cms.gov/browse/FFS-4642)

### Other/Maintenance (Not user facing)
- Bump rubocop, google.golang.org/grpc, vitest, sass, tornado, google.golang.org/grpc, postcss-selector-parser, postcss-cli, lookbook, webpack, rails_semantic_logger, bootsnap, mixpanel-ruby
- Stop logging full validation error messages (PII risk) in Employment Self-Attested Mixpanel events [(#2034)](https://github.com/DSACMS/iv-cbv-payroll/pull/2034) - krista-skylight [[FFS-4717]](https://jiraent.cms.gov/browse/FFS-4717)
- Remove chromedriver dependency [(#2030)](https://github.com/DSACMS/iv-cbv-payroll/pull/2030) - Chris [[FFS-4289]](https://jiraent.cms.gov/browse/FFS-4289)
- Security audit: remove api token to streamline what the behavior actually would be [(#2016)](https://github.com/DSACMS/iv-cbv-payroll/pull/2016) - iannorriswork
- No consent pdf showing [(#2013)](https://github.com/DSACMS/iv-cbv-payroll/pull/2013) - Chris [[FFS-4596]](https://jiraent.cms.gov/browse/FFS-4596)
- No matching employments error should not crash pdf [(#2015)](https://github.com/DSACMS/iv-cbv-payroll/pull/2015) - Chris [[FFS-4525]](https://jiraent.cms.gov/browse/FFS-4525)

## 0.4.0

### Emmy Income only user facing changes
- Redact LALDH `case_number` [(#1998)](https://github.com/DSACMS/iv-cbv-payroll/pull/1998) - Tom Dooner [[FFS-4665]](https://jiraent.cms.gov/browse/FFS-4665)

### Emmy CE only user facing changes
- Manual employment entry incorrectly requires both income AND hours [(#2010)](https://github.com/DSACMS/iv-cbv-payroll/pull/2010) - krista-skylight [[FFS-4709]](https://jiraent.cms.gov/browse/FFS-4709)
- Update credit hours conversion to 1:13 [(#2011)](https://github.com/DSACMS/iv-cbv-payroll/pull/2011) - Daphne Gold [[FFS-4706]](https://jiraent.cms.gov/browse/FFS-4706)
- Add "Choose how you want to add your work" page to Emmy CE Employment flow [(#1997)](https://github.com/DSACMS/iv-cbv-payroll/pull/1997) - Ben Calegari [[FFS-4705]](https://jiraent.cms.gov/browse/FFS-4705)
- CE timeout screen header and copy incorrectly reference "Report My Income" instead of Emmy [(#1996)](https://github.com/DSACMS/iv-cbv-payroll/pull/1996) - Daphne Gold [[FFS-4643]](https://jiraent.cms.gov/browse/FFS-4643)

### Other/Maintenance (Not user facing)
- Bump newrelic_rpm, postcss-import, sass, happy-dom, pdf-reader, vite, @uswds/uswds, rack-mini-profiler, solid_queue
- Investigate and fix undefined method `identity` for an instance of `CbvFlow` [(#2009)](https://github.com/DSACMS/iv-cbv-payroll/pull/2009) - krista-skylight [[FFS-3788]](https://jiraent.cms.gov/browse/FFS-3788)
- Instrument Mixpanel events for the Education Self-Attested flow in Emmy CE [(#1995)](https://github.com/DSACMS/iv-cbv-payroll/pull/1995) - Tim Miller

## 0.2.0

### Emmy Income only user facing changes
- No changes!

### Emmy CE only user facing changes
- Add two more URLs for accenture iframe [(#1961)](https://github.com/DSACMS/iv-cbv-payroll/pull/1961) - Tom Dooner
- Upload supporting docs directly to S3 client-side [(#1955)](https://github.com/DSACMS/iv-cbv-payroll/pull/1955) - Ben Calegari [[FFS-4542]](https://jiraent.cms.gov/browse/FFS-4542)

### Other/Maintenance (Not user facing)
- Bump @rails/actioncable, happy-dom, rubocop, bootsnap, newrelic_rpm, datadog, redis, webpack, postcss, vite, hadolint/hadolint-action, jsdom, webpack-cli, solid_queue, aws-sdk-s3
- Fix documentation link checks [(#1965)](https://github.com/DSACMS/iv-cbv-payroll/pull/1965) - Tom Dooner
- Fix health check version contract [(#1964)](https://github.com/DSACMS/iv-cbv-payroll/pull/1964) - Daphne Gold
- Bump npm (fast-uri, nanoid) and system packages (libheif1) for vuln scans [(#1960)](https://github.com/DSACMS/iv-cbv-payroll/pull/1960) - Tom Dooner
- Bump json gem 2.21.1 -> 2.21.2 [(#1959)](https://github.com/DSACMS/iv-cbv-payroll/pull/1959) - github-actions[bot]
- Local Replication Guide [(#1928)](https://github.com/DSACMS/iv-cbv-payroll/pull/1928) - Nočnica Mellifera
- Adopt semantic versioning at 0.1.0 [(#1941)](https://github.com/DSACMS/iv-cbv-payroll/pull/1941) - Nočnica Mellifera
- Disable rack-mini-profiler in Sandbox, UAT, Production [by 8/18] [(#1954)](https://github.com/DSACMS/iv-cbv-payroll/pull/1954) - Daphne Gold [[FFS-4623]](https://jiraent.cms.gov/browse/FFS-4623)

## 0.1.0

First versioned release. Establishes the version line for Emmy App; no
functional change to the application.

- **MINOR** — Adopt semantic versioning with interface changes promoted to
  MAJOR. Rubric documented in [docs/versioning.md](./docs/versioning.md).
- **MINOR** — `GET /health` now reports the semantic version as `version` and
  the deployed image tag as `ref`.

### Before this release

Releases were published from `main` and tagged `deploy/prod/<timestamp>`, with
notes generated by `app/bin/will-deploy`. Those tags remain in the repository as
deploy markers; see the GitHub releases page for history prior to 0.1.0.
