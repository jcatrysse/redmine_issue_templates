require File.expand_path('../test_helper', __dir__)
require 'minitest/autorun'

class IssueTemplatesControllerTest < Redmine::ControllerTest
  fixtures :projects, :users, :roles, :trackers, :members, :member_roles, :enabled_modules,
           :issue_templates,
           :projects_trackers,
           :global_issue_templates, :global_issue_templates_projects

  include Redmine::I18n

  def setup
    @request.session[:user_id] = 2
    @request.env['HTTP_REFERER'] = '/'
    # Enabled Template module
    @project = Project.find(1)
    @project.enabled_modules << EnabledModule.new(name: 'issue_templates')
    @project.save!

    # Set default permission: show template
    Role.find(1).add_permission! :show_issue_templates
  end

  def test_get_index_with_non_existing_project
    # set non existing project
    get :index, params: { project_id: 100 }
    assert_response 404
  end

  def test_get_index_without_show_permission
    Role.find(1).remove_permission! :show_issue_templates
    get :index, params: { project_id: 1 }
    assert_response 403
  end

  def test_get_index_with_normal
    get :index, params: { project_id: 1 }
    assert_response :success
  end

  def test_browser_titles_name_the_page
    get :index, params: { project_id: 1 }
    assert_select 'head title', text: 'Issue templates - eCookbook - Redmine'
    get :show, params: { id: 1, project_id: 1 }
    assert_select 'head title', text: 'title1 - Issue templates - eCookbook - Redmine'

    edit_permission
    get :new, params: { project_id: 1 }
    assert_select 'head title', text: 'Add template - Issue templates - Settings - eCookbook - Redmine'
    get :show, params: { id: 1, project_id: 1 }
    assert_select 'head title', text: 'title1 - Issue templates - Settings - eCookbook - Redmine'
  end

  def test_index_sends_whoever_manages_the_templates_to_the_settings_tab
    edit_permission
    get :index, params: { project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'

    Role.find(1).add_permission! :manage_issue_templates
    Role.find(1).remove_permission! :edit_issue_templates
    get :index, params: { project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
  end

  def test_index_is_the_read_only_list_for_readers
    get :index, params: { project_id: 1 }
    assert_response :success
    assert_select '#issue_templates_list table.template_list'
    assert_select '#issue_templates_list a.icon-edit', count: 0
    assert_select '#issue_templates_list a.icon-del', count: 0
    assert_select 'a[href=?]', '/projects/ecookbook/issue_templates/new', count: 0
    assert_select '#main-menu a.issues.selected'
  end

  def test_editor_pages_belong_to_the_settings_tab
    edit_permission

    get :show, params: { id: 1, project_id: 1 }
    assert_response :success
    assert_select 'h2' do
      assert_select 'a[href=?]', '/projects/ecookbook/settings', text: 'Settings'
      assert_select 'a[href=?]', '/projects/ecookbook/settings/issue_templates', text: 'Issue templates'
    end
    assert_select 'h2', text: 'Settings » Issue templates » title1'
    assert_select '#main-menu a.settings.selected'
    assert_select '#edit-issue_template a[href=?]', '/projects/ecookbook/settings/issue_templates', text: 'Cancel'

    get :new, params: { project_id: 1 }
    assert_select 'h2', text: 'Settings » Issue templates » Add template'
    assert_select '#main-menu a.settings.selected'
    assert_select '#issue_template-form a[href=?]', '/projects/ecookbook/settings/issue_templates', text: 'Cancel'
  end

  def test_reader_pages_lead_back_to_the_read_only_list
    get :show, params: { id: 1, project_id: 1 }
    assert_response :success
    assert_select 'h2', text: 'Issue templates » title1'
    assert_select 'h2 a[href=?]', '/projects/ecookbook/issue_templates'
    assert_select '#content a[href^=?]', '/projects/ecookbook/settings', count: 0
    assert_select '#main-menu a.issues.selected'
  end

  def test_edit_permission_alone_opens_the_templates_it_edits
    Role.find(1).remove_permission! :show_issue_templates
    edit_permission

    get :show, params: { id: 1, project_id: 1 }
    assert_response :success
    get :index, params: { project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    get :orphaned_templates, params: { project_id: 1 }
    assert_response :success
  end

  def test_show_with_non_existing_template
    get :show, params: { id: 100, project_id: 1 }
    assert_response 404
  end

  def test_show_offers_copy_only_to_who_may_create
    get :show, params: { id: 1, project_id: 1 }
    assert_response :success
    assert_select 'a.icon-copy', count: 0
    assert_select 'a.icon-add', count: 0

    Role.find(1).add_permission! :edit_issue_templates
    get :show, params: { id: 1, project_id: 1 }
    assert_select 'a.icon-copy[title=?][href=?]', 'Copy', '/projects/ecookbook/issue_templates/new?copy_from=1'
  end

  def test_show_return_json_hash
    get :load, params: { project_id: 1, template_id: 1 }
    assert_response :success
    assert_equal 'description1', json_response['issue_template']['description']
  end

  def test_show_return_json_hash_of_global
    get :load, params: { project_id: 1, template_id: 1, template_type: 'global' }
    assert_response :success
    assert_equal 'global description1', json_response['global_issue_template']['description']
  end

  def test_show_render_pulldown
    get :set_pulldown, params: { project_id: 1, issue_tracker_id: 1 }
    tracker = Tracker.find(1)
    assert_response :success
    assert_select "optgroup[label=#{tracker.name}]"
  end

  def test_new_template
    edit_permission

    get :new, params: { project_id: 1, author_id: 2 }
    assert_response :success
  end

  def test_create_template
    edit_permission

    num = IssueTemplate.count
    post :create, params: {
      issue_template: { title: 'newtitle', note: 'note',
                        description: 'description', tracker_id: 1, enabled: 1, author_id: 3 },
      project_id: 1
    }

    template = IssueTemplate.last
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'

    assert_equal(num + 1, IssueTemplate.count)

    assert_not_nil template
    assert_equal('newtitle', template.title)
    assert_equal('note', template.note)
    assert_equal('description', template.description)
    assert_equal(1, template.project.id)
    assert_equal(1, template.tracker.id)
    assert_equal(2, template.author.id)

    assert_nil(template.checklist_json)
    assert_equal([], template.checklist)
  end

  def test_create_template_with_empty_title
    edit_permission

    num = IssueTemplate.count

    # when title blank, validation bloks to save.
    post :create, params: { issue_template:
      { title: '', note: 'note', description: 'description', tracker_id: 1, enabled: 1, author_id: 1 }, project_id: 1 }

    assert_response :success
    assert_equal(num, IssueTemplate.count)

    # render :new
    assert_select 'h2', text: "#{l(:label_settings)} » #{l(:issue_templates)} » #{l(:label_new_templates)}"
    # Error message should be displayed.
    assert_select 'div#errorExplanation', { count: 1, text: /Template name cannot be blank/ }, @response.body.to_s
  end

  def test_preview_template
    edit_permission

    get :preview, params: { issue_template: { description: 'h1. Test data.' } }
    assert_select 'h1', /Test data\./, @response.body.to_s
  end

  def test_update_template
    edit_permission

    put :update, params: { id: 2,
                           issue_template: { description: 'Update Test template2' },
                           project_id: 1 }
    issue_template = IssueTemplate.find(2)
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_equal 'Update Test template2', issue_template.description
  end

  def test_update_template_with_empty_title
    edit_permission
    num = IssueTemplate.count

    # when title blank, validation bloks to save.
    put :update, params: { id: 2,
                           issue_template: { title: '' },
                           project_id: 1 }

    assert_response :success
    assert_equal(num, IssueTemplate.count)

    # render :show
    assert_select 'h2', text: /#{l(:issue_templates)} » titel2/
    assert_select 'div#edit-issue_template'
    # Error message should be displayed.
    assert_select 'div#errorExplanation', { count: 1, text: /Template name cannot be blank/ }, @response.body.to_s
  end

  def test_delete_template_fail_if_enabled
    edit_permission

    post :destroy, params: { id: 1, project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_match(/Only disabled template can be destroyed/, flash[:error])
    assert IssueTemplate.exists?(1)
  end

  def test_delete_template_success_if_disabled
    edit_permission

    template = IssueTemplate.find(1)
    template.enabled = false
    template.save
    post :destroy, params: { id: 1, project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_raise(ActiveRecord::RecordNotFound) { IssueTemplate.find(1) }
  end

  def test_edit_template_failed_with_project_id_and_safe_attributes
    edit_permission

    put :update, params: { id: 2,
                           issue_template: { description: 'Update Test template2',
                                             project_id: 2, author_id: 2 },
                           project_id: 1 }
    issue_template = IssueTemplate.find(2)
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_equal 'Update Test template2', issue_template.description
    assert_equal(1, issue_template.project.id)
    assert_equal(1, issue_template.author.id)
  end

  # as a reader: whoever manages the templates gets the settings tab instead
  def test_child_project_index
    child_project_setup
    reader_of_the_child_project

    get :index, params: { project_id: 1 }
    assert_response :success
    assert_select 'h2', text: l(:issue_template).to_s, count: 1
    assert !@response.body.match(%r{<h3>#{l(:label_inherited_templates)}</h3>})

    get :index, params: { project_id: 3 }
    assert_response :success
    assert_select 'h2', text: l(:issue_template).to_s, count: 1
    assert !@response.body.match(%r{<h3>#{l(:label_inherited_templates)}</h3>})
  end

  def test_child_project_index_with_inherit_templates
    child_project_setup
    reader_of_the_child_project

    setting = IssueTemplateSetting.find(3)
    setting.inherit_templates = true
    setting.save!

    get :index, params: { project_id: 3 }
    assert_response :success
    assert_select 'h2', text: l(:issue_template).to_s, count: 1
  end

  def test_child_project_render_pulldown_with_parent_template
    child_project_setup

    setting = IssueTemplateSetting.find(3)
    setting.inherit_templates = true
    setting.save!
    tracker = Tracker.find(1)
    get :set_pulldown, params: { project_id: 3, issue_tracker_id: 1 }
    assert_select "optgroup[label='#{tracker.name}']"
    assert_select 'option[value="1"]'
    assert_select 'option[class="global"]'
  end

  def test_template_of_another_project_is_not_found_through_this_project
    edit_permission
    # Template 6 belongs to project 3, where jsmith has no template permission.
    template = IssueTemplate.find(6)

    get :show, params: { project_id: 1, id: 6 }
    assert_response 404

    put :update, params: { project_id: 1, id: 6, issue_template: { description: 'Changed through project 1' } }
    assert_response 404
    assert_equal template.description, template.reload.description

    template.update_column(:enabled, false)
    delete :destroy, params: { project_id: 1, id: 6 }
    assert_response 404
    assert IssueTemplate.exists?(6)

    get :new, params: { project_id: 1, copy_from: 6 }
    assert_response 404
  end

  def test_new_copies_a_template_of_the_same_project
    edit_permission

    get :new, params: { project_id: 1, copy_from: 1 }
    assert_response :success
    assert_select 'input[name=?][value=?]', 'issue_template[title]', 'copy_of_title1'
  end

  def test_load_refuses_a_template_of_a_project_without_permission
    # Template 6 belongs to project 3, where jsmith has no template permission.
    post :load, params: { project_id: 1, template_id: 6 }
    assert_response 403
  end

  def test_load_returns_a_template_shared_with_a_subproject
    # jsmith may use templates in subproject 3 only; template 1 of project 1 is shared with subprojects.
    Role.find(1).remove_permission! :show_issue_templates
    Role.non_member.add_permission! :show_issue_templates
    Project.find(3).enabled_modules.create!(name: 'issue_templates')
    IssueTemplateSetting.find(3).update!(inherit_templates: true)

    post :load, params: { project_id: 3, template_id: 1 }
    assert_response :success
    assert_equal 'description1', json_response['issue_template']['description']

    # template 2 of project 1 is not shared
    post :load, params: { project_id: 3, template_id: 2 }
    assert_response 403

    # for subproject 4, where jsmith may not use templates
    post :load, params: { project_id: 4, template_id: 1 }
    assert_response 403

    # project 3 does not inherit templates any more
    IssueTemplateSetting.find(3).update!(inherit_templates: false)
    post :load, params: { project_id: 3, template_id: 1 }
    assert_response 403
  end

  def test_load_selectable_fields_requires_edit_permission_in_the_project
    get :load_selectable_fields, params: { project_id: 1, tracker_id: 1 }
    assert_response 403

    edit_permission
    get :load_selectable_fields, params: { project_id: 1, tracker_id: 1 }
    assert_response :success
  end

  def test_load_selectable_fields_without_project_requires_admin
    get :load_selectable_fields, params: { tracker_id: 1 }
    assert_response 403

    @request.session[:user_id] = 1
    get :load_selectable_fields, params: { tracker_id: 1 }
    assert_response :success
  end

  def test_pulldown_and_list_refuse_an_issue_project_without_permission
    # jsmith is a Developer in private project 2, without template permission there
    post :set_pulldown, params: { project_id: 1, issue_tracker_id: 1, issue_project_id: 2 }
    assert_response 403

    get :list_templates, params: { project_id: 1, issue_tracker_id: 1, issue_project_id: 2 }
    assert_response 403

    post :set_pulldown, params: { project_id: 1, issue_tracker_id: 1, issue_project_id: 1 }
    assert_response :success
  end

  def test_index_api_lists_inherited_templates
    child_project_setup
    IssueTemplateSetting.find(3).update!(inherit_templates: true)

    @request.session[:user_id] = nil
    @request.headers['X-Redmine-API-Key'] = User.find(1).api_key
    with_settings(rest_api_enabled: '1') { get :index, params: { project_id: 3, format: 'json' } }
    assert_response :success
    inherited = json_response['inherit_templates']
    assert_equal [1], inherited.map { |template| template['id'] }
    assert_equal Tracker.find(1).name, inherited.first['tracker_name']
  end

  def test_load_global_template_requires_it_to_be_offered_in_the_project
    # global template 1 is assigned to project 1, global template 2 to project 3 only
    post :load, params: { project_id: 1, template_id: 2, template_type: 'global' }
    assert_response 403

    # jsmith's role in project 2 has no template permission
    post :load, params: { project_id: 2, template_id: 1, template_type: 'global' }
    assert_response 403

    with_settings(plugin_redmine_issue_templates: { 'apply_global_template_to_all_projects' => 'true' }) do
      post :load, params: { project_id: 1, template_id: 2, template_type: 'global' }
      assert_response :success
    end
  end

  def test_list_templates_api_names_the_tracker_of_global_templates
    @request.session[:user_id] = nil
    @request.headers['X-Redmine-API-Key'] = User.find(2).api_key
    with_settings(rest_api_enabled: '1') do
      get :list_templates, params: { project_id: 1, issue_tracker_id: 1, format: 'json' }
    end
    assert_response :success
    global = json_response['global_issue_templates'].detect { |t| t['id'] == 1 }
    assert_equal Tracker.find(1).name, global['tracker_name']
  end

  # The orphaned-tracker note is for saved templates whose tracker is gone, not for a new one.
  def test_new_form_does_not_call_the_template_orphaned
    edit_permission
    get :new, params: { project_id: 1 }
    assert_response :success
    assert_not_include I18n.t(:orphaned_template), response.body

    IssueTemplate.find(1).update_column(:tracker_id, 999) # its tracker was deleted
    get :show, params: { project_id: 1, id: 1 }
    assert_include I18n.t(:orphaned_template), response.body
  end

  def json_response
    ActiveSupport::JSON.decode @response.body
  end

  def child_project_setup
    @project = Project.find(3)
    @project.enabled_modules << EnabledModule.new(name: 'issue_templates')
    @project.save!

    # do as Admin
    @request.session[:user_id] = 1
  end

  def edit_permission
    Role.find(1).add_permission! :edit_issue_templates
  end

  # jsmith, who is not a member of subproject 3, with the template permission of a reader there
  def reader_of_the_child_project
    @request.session[:user_id] = 2
    Role.non_member.add_permission! :show_issue_templates
  end
end
