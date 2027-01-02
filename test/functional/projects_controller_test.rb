require File.expand_path(File.dirname(__FILE__) + '/../test_helper')
require 'projects_controller'

class ProjectsControllerTest < Redmine::ControllerTest
  fixtures :projects, :users, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules,
           :issue_templates, :note_templates, :note_visible_roles,
           :global_issue_templates, :global_issue_templates_projects, :global_note_templates
  def setup
    # as project admin
    @request.session[:user_id] = 2
    Role.find(1).add_permission! :show_issue_templates
    # Enabled Template module
    @project = Project.find(1)
    @project.enabled_modules << EnabledModule.new(name: 'issue_templates')
    @project.save!
  end

  # The templates are managed on the settings tab, the way core's versions and categories are.
  def test_the_project_menu_has_no_item_for_the_templates
    get :show, params: { id: 1 }
    assert_response :success
    assert_select '#main-menu a.issue-templates', 0
    assert_select '#main-menu a[href*="_templates"]', 0

    @request.session[:user_id] = 1
    get :show, params: { id: 1 }
    assert_select '#main-menu a[href*="_templates"]', 0
  end

  def test_a_member_who_may_only_edit_templates_gets_settings_with_only_their_tab
    developer_may(:edit_issue_templates)

    get :show, params: { id: 1 }
    assert_select '#main-menu a.settings[href=?]', '/projects/ecookbook/settings'

    get :settings, params: { id: 1 }
    assert_response :success
    assert_select 'div.tabs a[id^=tab-]', 1
    assert_select 'div.tabs a#tab-issue_templates', text: 'Issue templates'
    assert_select '#tab-content-issue_templates' do
      assert_select 'a.icon-add[href=?]', '/projects/ecookbook/issue_templates/new'
      assert_select 'a.icon-add[href=?]', '/projects/ecookbook/note_templates/new'
      assert_select '#issue_templates_list a.icon-edit[href=?]', '/projects/ecookbook/issue_templates/1'
      # template 2 is disabled and can be deleted; template 1 is enabled, its Delete is shown disabled
      assert_select '#issue_templates_list a.icon-del[href=?][data-method=delete]', '/projects/ecookbook/issue_templates/2'
      assert_select '#issue_templates_list a.icon-del[href=?]', '/projects/ecookbook/issue_templates/1', 0
      assert_select '#issue_templates_list a.icon-del[disabled]:not([href])[title=?]', I18n.t(:enabled_template_cannot_destroy)
      # open to everybody: note template 4
      assert_select '#note_templates_list a.icon-edit[href=?]', '/projects/ecookbook/note_templates/4'
      assert_select '#note_templates_list a.icon-del[href=?]', '/projects/ecookbook/note_templates/4', 0
      assert_select '#note_templates_list a.icon-del[disabled]:not([href])[title=?]', I18n.t(:enabled_template_cannot_destroy)
      assert_select '#issue_templates_list span.sort-handle'
      assert_select 'form#issue_templates_settings', 0
    end
  end

  def test_a_member_who_may_only_manage_the_template_settings_gets_only_the_settings_form
    developer_may(:manage_issue_templates)

    get :settings, params: { id: 1 }
    assert_response :success
    assert_select 'div.tabs a[id^=tab-]', 1
    assert_select '#tab-content-issue_templates' do
      assert_select 'form#issue_templates_settings[action^=?]', '/projects/ecookbook/issue_templates_settings/edit?setting_id='
      assert_select '#issue_templates_list', 0
      assert_select '#note_templates_list', 0
      assert_select 'a.icon-add', 0
    end
  end

  def test_a_member_who_may_only_read_templates_gets_no_settings
    developer_may(:show_issue_templates)

    get :show, params: { id: 1 }
    assert_select '#main-menu a.settings', 0
    get :settings, params: { id: 1 }
    assert_response :forbidden
  end

  # Core shows Settings by the role alone, whatever the modules, as it does for manage_versions
  # without issue tracking; the tab needs the module.
  def test_no_tab_without_the_module
    developer_may(:edit_issue_templates, :manage_issue_templates)
    @project.enabled_modules.where(name: 'issue_templates').delete_all

    get :settings, params: { id: 1 }
    assert_select 'div.tabs a#tab-issue_templates', 0
    assert_select '#tab-content-issue_templates', 0
  end

  def test_no_settings_in_a_closed_project
    developer_may(:edit_issue_templates, :manage_issue_templates)
    @project.close

    get :settings, params: { id: 1 }
    assert_response :forbidden
  end

  def test_no_settings_for_a_non_member_or_an_anonymous_user
    Role.non_member.add_permission! :show_issue_templates
    Role.anonymous.add_permission! :show_issue_templates
    @request.session[:user_id] = User.generate!.id
    get :show, params: { id: 1 }
    assert_select '#main-menu a.settings', 0
    get :settings, params: { id: 1 }
    assert_response :forbidden

    @request.session[:user_id] = nil
    get :show, params: { id: 1 }
    assert_select '#main-menu a.settings', 0
    get :settings, params: { id: 1 }
    assert_response :redirect
    assert_match %r{/login}, response.location
  end

  def test_the_tab_follows_the_categories_of_an_administrator
    @request.session[:user_id] = 1
    get :settings, params: { id: 1, tab: 'issue_templates' }
    assert_response :success
    tabs = css_select('div.tabs a[id^=tab-]').map { |tab| tab['id'] }
    assert_equal tabs.index('tab-categories') + 1, tabs.index('tab-issue_templates')
    assert_select '#tab-content-issue_templates form#issue_templates_settings'
    # section headings below the h2 of the settings page, the global templates included
    assert_select '#tab-content-issue_templates h2', 0
    assert_select '#tab-content-issue_templates h3', text: 'Global Issue Templates'
  end

  # An administrator sees every note template, the personal ones of other users included.
  def test_the_tab_lists_every_note_template_to_an_administrator
    @request.session[:user_id] = 1
    get :settings, params: { id: 1, tab: 'issue_templates' }
    [1, 2, 3, 4, 5].each do |id|
      assert_select '#note_templates_list tr.note_template td.template_title a[href=?]', "/projects/ecookbook/note_templates/#{id}", 1
    end
  end

  def test_global_templates_on_the_tab_link_to_the_administration_only_for_an_administrator
    developer_may(:edit_issue_templates)
    get :settings, params: { id: 1 }
    assert_select '#issue_templates_list td.template_title', text: /global/i
    assert_select '#tab-content-issue_templates a[href^="/global_issue_templates"]', 0

    @request.session[:user_id] = 1
    get :settings, params: { id: 1, tab: 'issue_templates' }
    assert_select '#issue_templates_list td.template_title a[href^="/global_issue_templates/"]'
  end

  private

  # dlopper, a Developer in eCookbook, with only these permissions
  def developer_may(*permissions)
    Role.find(2).update!(permissions: permissions)
    @request.session[:user_id] = 3
  end
end
