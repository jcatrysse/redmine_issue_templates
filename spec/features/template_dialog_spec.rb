# frozen_string_literal: true

require_relative '../spec_helper'
require_relative '../rails_helper'
require_relative '../support/login_helper'

RSpec.configure do |c|
  c.include LoginHelper
end

feature 'Dialogs to choose a template', js: true do
  fixtures :projects, :users, :roles, :members, :member_roles, :issues, :issue_statuses,
           :trackers, :projects_trackers, :enabled_modules, :enumerations

  given(:role) { Role.find(1) }
  given!(:enabled_module) { FactoryBot.create(:enabled_module) }
  given(:window) { page.driver.browser.manage.window }

  before do
    User.find_by(login: 'jsmith').update(mail: 'jsmith@badge.example.com', password: 'password')
    assign_template_priv(role, add_permission: :show_issue_templates)
    # redmine_view_issue_description shows an issue only to roles with its own permission
    assign_template_priv(role, add_permission: :view_issue_description) if Redmine::Plugin.installed?(:redmine_view_issue_description)
    log_user('jsmith', 'password')
  end

  after do
    window.resize_to(1280, 800)
    page.execute_script 'window.close();'
  end

  # What a person can click: in the window, with nothing on top. Scrolls to it the way a person can.
  def reachable?(css)
    page.evaluate_script(<<~JS)
      (() => {
        const element = document.querySelector(#{css.to_json});
        for (let box = element.parentElement; box; box = box.parentElement) {
          if (!/auto|scroll/.test(getComputedStyle(box).overflowY)) continue;
          box.scrollTop += element.getBoundingClientRect().top - box.getBoundingClientRect().top - 60;
        }
        const rect = element.getBoundingClientRect();
        const top = document.elementFromPoint(rect.left + rect.width / 2, rect.top + rect.height / 2);
        return top !== null && (element.contains(top) || top.contains(element) && top.tagName === 'TD');
      })()
    JS
  end

  context 'with more issue templates than fit' do
    before do
      1.upto(16) do |i|
        FactoryBot.create(:issue_template, project_id: 1, tracker_id: 1, title: "Template #{i} with a rather long name",
                                           issue_title: "Subject #{i}", description: "Description #{i}")
      end
    end

    scenario 'Every template can be applied on a phone' do
      window.resize_to(400, 800)
      open_template_dialog
      apply = '#filtered_templates_list tbody tr:%s .template-update-link'
      expect(reachable?(format(apply, 'first-child'))).to be true
      expect(reachable?(format(apply, 'last-child'))).to be true

      find(format(apply, 'last-child')).click
      expect(page).to have_field('issue_description', with: /Description \d+/)
    end

    scenario 'The message about an applied template covers no field' do
      window.resize_to(400, 800)
      visit new_project_issue_path(Project.find('ecookbook'))
      find('#issue_template option', text: 'Template 16 with').select_option
      expect(page).to have_css('#template_status-area .flash_message', visible: :all)

      covered = page.evaluate_script(<<~JS)
        (() => {
          const message = document.querySelector('.flash_message').getBoundingClientRect();
          const fields = [...document.querySelectorAll('#issue-form :is(input, select, textarea)')];
          return fields.filter(field => field.checkVisibility({ checkVisibilityCSS: true })).filter(field => {
            const box = field.getBoundingClientRect();
            return box.top < message.bottom && box.bottom > message.top && box.left < message.right && box.right > message.left;
          }).map(field => field.id);
        })()
      JS
      expect(covered).to eq []
    end

    scenario 'The last template can be applied on a desktop' do
      open_template_dialog
      expect(reachable?('#filtered_templates_list tbody tr:last-child .template-update-link')).to be true
    end

    scenario 'Escape closes the dialog and leaves the form alone' do
      open_template_dialog
      find('body').send_keys(:escape)
      expect(page).to have_no_css('#issue_template_dialog .popup')
      expect(page).to have_field('issue_description', with: '')
    end

    def open_template_dialog
      visit new_project_issue_path(Project.find('ecookbook'))
      find('#link_template_dialog').click
      expect(page).to have_css('#filtered_templates_list tbody tr', count: 16)
    end
  end

  context 'with a note template' do
    before do
      NoteTemplate.create!(project_id: 1, tracker_id: 1, author_id: 2, name: 'Note template with a rather long name',
                           description: 'Note text', enabled: true, visibility: :open)
      visit issue_path(Issue.find(1))
    end

    scenario 'Escape closes the dialog' do
      open_note_dialog
      find('body').send_keys(:escape)
      expect(page).to have_no_css('#template_issue_notes_dialog .popup')
    end

    scenario 'Closing the dialog leaves the page where it was' do
      ['.close', :escape].each do |how|
        open_note_dialog
        position = page.evaluate_script('window.scrollY')
        expect(position).to be_positive
        how == :escape ? find('body').send_keys(how) : find("#template_issue_notes_dialog #{how}").click
        expect(page).to have_no_css('#template_issue_notes_dialog .popup')
        expect(page.evaluate_script('window.scrollY')).to eq position
        visit issue_path(Issue.find(1))
      end
    end

    scenario 'A note template can be applied on a phone' do
      window.resize_to(400, 800)
      open_note_dialog
      expect(reachable?('#template_issue_notes_dialog .template-update-link')).to be true
    end

    def open_note_dialog
      first('#content .contextual a.icon-edit').click
      find('#link_template_issue_notes_dialog').click
      expect(page).to have_css('#template_issue_notes_dialog .template-update-link')
    end
  end
end
