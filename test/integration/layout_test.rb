require File.expand_path(File.dirname(__FILE__) + '/../test_helper')

class LayoutTest < Redmine::IntegrationTest
  fixtures :projects, :trackers, :issue_statuses, :issues,
           :enumerations, :users,
           :projects_trackers,
           :roles,
           :member_roles,
           :members,
           :enabled_modules,
           :workflows,
           :issue_templates

  def test_issue_template_not_visible_when_module_off
    # module -> disabled
    log_user('admin', 'admin')
    post '/projects/ecookbook/modules',
         params: { enabled_module_names: ['issue_tracking'], commit: 'Save', id: 'ecookbook' }

    get '/projects/ecookbook/issues'
    assert_response :success
    assert_select 'h3', count: 0, text: I18n.t('issue_template')

    get '/projects/ecookbook/issues/new'
    assert_select 'div#template_area select#issue_template', 0
  end

  def test_issue_template_visible_when_module_on
    # module -> enabled
    log_user('admin', 'admin')
    post '/projects/ecookbook/modules',
         params: { enabled_module_names: %w[issue_tracking issue_templates],
                   commit: 'Save', id: 'ecookbook' }

    get '/projects/ecookbook/issues'
    assert_response :success
  end

  # The templates are managed on the project settings tab, not through the project menu or the
  # sidebar; the read-only lists of a reader lead to each other.
  def test_sidebar_of_the_issues_does_not_repeat_the_template_links
    Project.find('ecookbook').enabled_modules.create!(name: 'issue_templates')
    log_user('admin', 'admin')
    %w[/projects/ecookbook/issues /issues/1].each do |path|
      get path
      assert_response :success
      assert_select '#sidebar'
      assert_select '#sidebar a[href*="_templates"]', 0, path
      assert_select '#main-menu a[href*="_templates"]', 0, path
      assert_select '#main-menu a.settings[href="/projects/ecookbook/settings"]'
    end

    reset!
    Role.find(1).add_permission!(:show_issue_templates)
    log_user('jsmith', 'jsmith')
    get '/projects/ecookbook/issue_templates'
    assert_response :success
    %w[issue_templates note_templates].each do |list|
      assert_select %(#content .template_links a[href="/projects/ecookbook/#{list}"])
    end
    assert_select 'a.icon-template svg.icon-svg use[href*="#icon--list"]'
  end

  # Redmine 7: icons from the SVG sprite, no legacy raster stylesheet (decision of 2026-10-07)
  def test_plugin_screens_use_svg_sprite_icons
    Project.find('ecookbook').enabled_modules.create!(name: 'issue_templates')
    log_user('admin', 'admin')

    get '/admin'
    assert_select '#admin-menu a.icon-global_issue_templates svg.icon-svg use[href*="#icon--issue-note"]'

    get '/global_issue_templates'
    assert_response :success
    assert_select 'link[href*="legacy-icons-compat"]', 0
    assert_select '#content .contextual a.icon-add svg.icon-svg use[href*="#icon--add"]'

    get '/global_issue_templates/new'
    assert_select '#global_issue_template_project_ids a.collapsible.icon-collapsed svg.icon-svg use[href*="#icon--angle-right"]'

    get '/projects/ecookbook/settings/issue_templates'
    assert_response :success
    assert_select 'link[href*="legacy-icons-compat"]', 0
    assert_select 'h3.template_tracker svg.icon-svg use[href*="#icon--issue"]'
    assert_select '#tab-content-issue_templates a.icon-add svg.icon-svg use[href*="#icon--add"]'
    assert_select '#issue_templates_list a.icon-edit svg.icon-svg use[href*="#icon--edit"]'
    assert_select '#issue_templates_list a.icon-del svg.icon-svg use[href*="#icon--del"]'
    assert_select 'a.template_tooltip svg.icon-svg use[href*="#icon--zoom-in"]'

    get '/projects/ecookbook/issues/new'
    assert_response :success
    assert_select 'link[href*="legacy-icons-compat"]', 0
    assert_select '#template_area a#erase_template svg.icon-svg use[href*="#icon--clear-query"]'
    assert_select '#template_area a#revert_template svg.icon-svg use[href*="#icon--reload"]'
    assert_include 'confirmMessage: \'<svg', response.body

    with_settings(plugin_redmine_issue_templates: { 'enable_builtin_fields' => 'true' }) do
      get '/projects/ecookbook/issue_templates/new'
      assert_response :success
      assert_match(/icons: \{"help":"\\u003csvg/, response.body)
    end
  end

  def test_template_actions_on_the_issue_form_work_with_the_keyboard
    Project.find('ecookbook').enabled_modules.create!(name: 'issue_templates')
    log_user('admin', 'admin')

    get '/projects/ecookbook/issues/new'
    assert_response :success
    assert_select '#template_area a#erase_template[href="#"]', 'Clear subject and description text'
    assert_select '#template_area a#revert_template[href="#"]'
    assert_select '#template_area button#overwrite_yes[type=button]', 'Yes'
    assert_select '#template_area button#overwrite_no[type=button]', 'No'
  end

  # The script is large and only the pages with a template or an issue form use it
  def test_script_is_loaded_only_where_it_is_used
    Project.find('ecookbook').enabled_modules.create!(name: 'issue_templates')
    log_user('admin', 'admin')

    pages = { '/projects/ecookbook/issues' => 0, '/issues' => 0, '/projects/ecookbook' => 0,
              '/projects/ecookbook/issues/new' => 1, '/issues/1' => 1, '/projects/ecookbook/settings' => 1,
              '/projects/ecookbook/settings/issue_templates' => 1, '/projects/ecookbook/issue_templates/1' => 1,
              '/global_issue_templates' => 1 }
    pages.each do |page, count|
      get page
      assert_response :success
      assert_select 'script[type=module][src*="issue_templates"]', { count: count }, page
    end
  end

  def test_global_template_pages_belong_to_the_administration
    log_user('admin', 'admin')

    %w[/global_issue_templates /global_issue_templates/new /global_note_templates /global_note_templates/new].each do |path|
      get path
      assert_response :success
      assert_select '#sidebar #admin-menu a.selected', { text: 'Global Issue Templates' }, path
      assert_select '#main-menu a.issues', { count: 0 }, path
    end
  end

  def test_global_templates_in_a_project_link_only_for_an_administrator
    Project.find('ecookbook').enabled_modules.create!(name: 'issue_templates')
    Role.find(1).add_permission!(:show_issue_templates)
    GlobalNoteTemplate.create!(name: 'Global note', description: 'Text', tracker_id: 1, author_id: 1, enabled: true,
                               visibility: 'open', project_ids: [1])
    pages = { '/projects/ecookbook/issue_templates' => '/global_issue_templates/',
              '/projects/ecookbook/note_templates' => '/global_note_templates/' }

    log_user('jsmith', 'jsmith')
    pages.each do |page, link|
      get page
      assert_response :success
      assert_select 'td.template_title', { text: /global/i }, page
      assert_select "a[href^='#{link}']", { count: 0 }, page
    end

    # an administrator manages them on the settings tab
    reset!
    log_user('admin', 'admin')
    get '/projects/ecookbook/settings/issue_templates'
    pages.each_value do |link|
      assert_select "td.template_title a[href^='#{link}']", { minimum: 1 }, link
    end
  end
end
