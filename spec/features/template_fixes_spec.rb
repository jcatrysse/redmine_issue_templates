# frozen_string_literal: true

require_relative '../spec_helper'
require_relative '../rails_helper'
require_relative '../support/login_helper'

RSpec.configure do |c|
  c.include LoginHelper
end

# Small bugs of the original plugin fixed on 2026-10-07 (Jan's decision redmine_issue_templates-n2-1).
feature 'Template fixes', js: true do
  fixtures :projects, :users, :roles, :members, :member_roles, :issues, :issue_statuses,
           :trackers, :projects_trackers, :enabled_modules, :enumerations

  given(:role) { Role.find(1) }
  given!(:enabled_module) { FactoryBot.create(:enabled_module) }
  given!(:template) do
    FactoryBot.create(:issue_template, project_id: 1, tracker_id: 1,
                                       title: 'Fix template', description: 'Fix description')
  end

  before do
    User.find_by(login: 'jsmith').update(mail: 'jsmith@badge.example.com', password: 'password')
    assign_template_priv(role, add_permission: :show_issue_templates)
    assign_template_priv(role, add_permission: :edit_issue_templates)
    log_user('jsmith', 'password')
  end

  after do
    page.driver.browser.manage.window.resize_to(1280, 800)
    page.execute_script 'window.close();'
  end

  # Upstream issue #50: after a validation error the form must keep what was sent, the default
  # template must not be applied on top of it again.
  scenario 'A refused new issue keeps its description without the default template twice' do
    template.update!(is_default: true)
    visit new_project_issue_path(Project.find('ecookbook'))
    expect(page).to have_field('issue_description', with: /Fix description/)
    # without a subject the server refuses the issue and renders the form again
    page.execute_script(<<~JS)
      document.getElementById('issue_subject').value = '';
      document.getElementById('issue_description').value = 'Typed text';
      document.getElementById('issue-form').submit();
    JS
    expect(page).to have_css('#errorExplanation')
    wait_for_loaded_template
    expect(page).to have_field('issue_description', with: 'Typed text')
  end

  # The page fetches the default template again after the error, and then has to leave it alone
  def wait_for_loaded_template
    page.evaluate_async_script(<<~JS)
      const done = arguments[0];
      new PerformanceObserver((list) => {
        if (list.getEntries().some(entry => entry.name.includes('/issue_templates/load'))) setTimeout(done, 0);
      }).observe({ type: 'resource', buffered: true });
    JS
  end

  scenario 'A template chosen after a refused new issue is still applied' do
    template.update!(is_default: true)
    FactoryBot.create(:issue_template, project_id: 1, tracker_id: 1,
                                       title: 'Other template', description: 'Other description')
    visit new_project_issue_path(Project.find('ecookbook'))
    expect(page).to have_field('issue_description', with: /Fix description/)
    page.execute_script(<<~JS)
      document.getElementById('issue_subject').value = '';
      document.getElementById('issue_description').value = 'Typed text';
      document.getElementById('issue-form').submit();
    JS
    expect(page).to have_css('#errorExplanation')
    select 'Other template', from: 'issue_template'
    expect(page).to have_field('issue_description', with: /Other description/)
  end

  # The built-in field generator offered a text box for dates: its formats listed 'data'.
  scenario 'The built-in field generator offers a date input for a date field' do
    Setting.send 'plugin_redmine_issue_templates=', 'enable_builtin_fields' => 'true'
    visit project_issue_template_path(Project.find('ecookbook'), template)
    select I18n.t(:field_start_date), from: 'field_selector'
    expect(page).to have_css('#json_generator input#issue_template_json_setting_field[type="date"]')
  end

  # The fields of a template were matched against the tracker it was loaded with; after another
  # tracker was chosen they still said which fields that tracker has.
  scenario 'The built-in fields are checked again against a newly chosen tracker' do
    Setting.send 'plugin_redmine_issue_templates=', 'enable_builtin_fields' => 'true'
    Tracker.find(2).update!(core_fields: Tracker::CORE_FIELDS - %w[start_date])
    template.update!(builtin_fields_json: { 'issue_start_date' => '2026-10-07' })
    visit project_issue_template_path(Project.find('ecookbook'), template)
    expect(page).to have_css('#fields_setting_display_area li', text: "#{I18n.t(:field_start_date)}: 2026-10-07")
    select 'Feature request', from: 'issue_template[tracker_id]'
    expect(page).to have_css('#fields_setting_display_area li',
                             text: I18n.t(:unavailable_fields_for_this_tracker))
    select 'Bug', from: 'issue_template[tracker_id]'
    expect(page).to have_css('#fields_setting_display_area li', text: "#{I18n.t(:field_start_date)}: 2026-10-07")
  end

  # Revert put the text back in the textarea but not in a CKEditor (redmine_ckeditor plugin): it
  # called jQuery's text() on a DOM node and the error was swallowed. CKEditor is stubbed here.
  scenario 'Revert puts the text from before the template back into CKEditor' do
    visit new_project_issue_path(Project.find('ecookbook'))
    fill_in 'issue_subject', with: 'My subject'
    fill_in 'issue_description', with: 'My text'
    page.execute_script(<<~JS)
      window.CKEDITOR = { instances: { issue_description: { data: null, setData(d) { this.data = d; } } } };
    JS
    select 'Fix template', from: 'issue_template'
    expect(page).to have_field('issue_description', with: /Fix description/)
    expect(page.evaluate_script('CKEDITOR.instances.issue_description.data')).to match(/Fix description/)
    find('#revert_template').click
    expect(page).to have_field('issue_description', with: 'My text')
    expect(page.evaluate_script('CKEDITOR.instances.issue_description.data')).to eq 'My text'
  end

  # The link is off while there was no subject to go back to
  scenario 'The message about an applied template names Revert only when that link works' do
    applied = '#template_status-area .flash_message'
    visit new_project_issue_path(Project.find('ecookbook'))
    select 'Fix template', from: 'issue_template'
    expect(page).to have_css(applied, exact_text: 'Issue template is applied.', visible: :all)
    expect(page).to have_css('#revert_template.disabled')

    visit new_project_issue_path(Project.find('ecookbook'))
    fill_in 'issue_subject', with: 'My subject'
    select 'Fix template', from: 'issue_template'
    expect(page).to have_css(applied, text: "You can revert with click 'Revert' link.", visible: :all)
    expect(page).to have_no_css('#revert_template.disabled')
  end

  # Firefox aborts the requests of a page that is left, and axios made an error of that
  scenario 'An aborted request is no error, one that times out or is refused still is' do
    visit new_project_issue_path(Project.find('ecookbook'))
    expect(page).to have_css('#issue_template option', text: 'Fix template')
    page.execute_script(<<~JS)
      window.failures = [];
      window.addEventListener('unhandledrejection', event => window.failures.push(event.reason.message));
      const send = XMLHttpRequest.prototype.send;
      const answers = [
        function (body) { send.call(this, body); this.abort(); },
        function () { this.dispatchEvent(new ProgressEvent('timeout')); },
        send
      ];
      XMLHttpRequest.prototype.send = function (body) { answers.shift().call(this, body); };
      const option = document.querySelector('#issue_template optgroup > option');
      option.value = '0';
      option.selected = true;
      answers.slice().forEach(() => option.parentElement.parentElement.dispatchEvent(new Event('change')));
    JS
    expect(page).to have_css('body') { page.evaluate_script('window.failures.length') == 2 }
    expect(page.evaluate_script('window.failures')).to eq ['timeout exceeded', 'Request failed with status code 404']
  end

  scenario 'The label of the description is in sight on a phone without the right to edit' do
    role.remove_permission! :edit_issue_templates
    note_template = NoteTemplate.create!(project_id: 1, tracker_id: 1, author_id: 2, name: 'Fix note',
                                         description: 'Note text', enabled: true, visibility: :open)
    page.driver.browser.manage.window.resize_to(400, 800)
    [project_issue_template_path(Project.find('ecookbook'), template),
     project_note_template_path(Project.find('ecookbook'), note_template)].each do |path|
      visit path
      label = find('fieldset.issue :is(label, strong)', exact_text: I18n.t(:issue_description))
      expect(label.evaluate_script('this.getBoundingClientRect().left')).to be >= 0
    end
  end

  # An icon of Redmine takes the color of the text; the background picture stayed dark on dark
  scenario 'The filter of the template dialog has an icon in the color of the text' do
    visit new_project_issue_path(Project.find('ecookbook'))
    find('#link_template_dialog').click
    expect(page).to have_css('.template_search_filter_field svg.icon-svg use[href*="#icon--search"]', visible: :all)
    expect(find('#template_search_filter').style('background-image')['background-image']).to eq 'none'
  end
end
