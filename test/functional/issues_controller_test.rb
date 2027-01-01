require File.expand_path(File.dirname(__FILE__) + '/../test_helper')
require 'issues_controller'

# Test for view hooks.
class IssuesControllerTest < Redmine::ControllerTest
  fixtures :projects,
           :users,
           :roles,
           :members,
           :member_roles,
           :issues,
           :issue_statuses,
           :versions,
           :trackers,
           :projects_trackers,
           :issue_categories,
           :enabled_modules,
           :enumerations,
           :attachments,
           :workflows,
           :custom_fields,
           :custom_values,
           :custom_fields_trackers,
           :time_entries,
           :journals,
           :journal_details,
           :issue_templates,
           :note_templates

  def setup
    User.current = nil
    enabled_module = EnabledModule.new
    enabled_module.project_id = 1
    enabled_module.name = 'issue_templates'
    enabled_module.save
    roles = Role.all
    roles.each do |role|
      role.permissions << :show_issue_templates
      # with redmine_view_issue_description installed (GEOxyz) opening an issue needs this permission
      role.permissions << :view_issue_description if Redmine::AccessControl.permission(:view_issue_description)
      role.remove_permission! :edit_issue_templates
      role.save
    end
    @request.session[:user_id] = 2
    @project = Project.find(1)
  end

  def test_index_without_project
    get :index
    assert_response :success
    assert_select 'h3', count: 0, text: I18n.t('issue_template')
  end

  def test_index
    get :index, params: { project_id: @project.id }
    assert_response :success
    assert_select 'div#template_area select#issue_template', false,
                  'Action index should not contain template select pulldown.'
    assert_select 'h3', count: 0, text: I18n.t('issue_template')
    assert_select 'a', { href: "/projects/#{@project}/issue_templates/new" }, false
  end

  def test_index_with_edit_permission
    Role.find(1).add_permission! :edit_issue_templates
    get :index, params: { project_id: @project.id }
    assert_select 'h3', count: 0, text: I18n.t('issue_template')
    assert_select "a[href='#{new_project_issue_template_path(@project)}']", 0
  end

  def test_new
    get :new, params: { project_id: 1 }
    assert_response :success
    assert_select 'div#template_area select#issue_template'
  end

  # NOTE: When copy, template area should not be displayed.
  def test_copy
    get :new, params: { project_id: 1, copy_from: 1 }
    assert_response :success
    assert_select 'div#template_area', false
  end

  def test_new_without_project
    get :new
    assert_response :success
    assert_select 'div#template_area select#issue_template', true
  end

  def test_show_offers_note_templates_with_show_permission
    get :show, params: { id: 1 }
    assert_response :success
    assert_select 'div#template_issue_notes'
  end

  # The note template list needs show_issue_templates; without it there is no link that ends in a 403.
  def test_show_offers_no_note_templates_without_show_permission
    Role.find(1).remove_permission! :show_issue_templates
    get :show, params: { id: 1 }
    assert_response :success
    assert_select 'div#template_issue_notes', 0
    assert_select 'div[id^=template_journal_]', 0
  end

  # The URLs are written into a script: '&' must stay '&', or project_id never reaches the server.
  def test_new_after_tracker_change_writes_unescaped_template_urls
    post :new, params: { project_id: 1, issue: { tracker_id: 1 }, form_update_triggered_by: 'issue_tracker_id' }, xhr: true
    assert_response :success
    assert_include 'load?is_triggered_by=issue_tracker_id&project_id=1', response.body
    assert_not_include '&amp;project_id', response.body
  end

  # A quote in a tracker name must not end the JavaScript string of the template dialog title.
  def test_new_escapes_the_tracker_name_in_the_template_script
    Tracker.find(1).update_column(:name, "Bug's </script>")
    get :new, params: { project_id: 1, issue: { tracker_id: 1 } }
    assert_response :success
    assert_include "templateListTitle = 'Issue template: Bug\\'s <\\/script>'", response.body
  end
end
