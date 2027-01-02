require File.expand_path('../test_helper', __dir__)
require 'minitest/autorun'

class NoteTemplatesControllerTest < Redmine::ControllerTest
  fixtures :projects, :enabled_modules,
           :users, :roles,
           :members, :member_roles,
           :trackers, :projects_trackers,
           :note_templates, :note_visible_roles,
           :global_note_templates

  def setup
    @request.session[:user_id] = 2  # jsmith
    @request.env['HTTP_REFERER'] = '/'
    # Enabled Template module
    @project = Project.find(1)
    @project.enabled_modules << EnabledModule.new(name: 'issue_templates')
    @project.save!

    # Set default permission: show template
    Role.find(1).add_permission! :show_issue_templates
  end

  def test_index_with_non_existing_project_should_be_not_found
    # set non existing project
    get :index, params: { project_id: 100 }
    assert_response :not_found
  end

  def test_index_without_show_permission_should_be_forbidden
    Role.find(1).remove_permission! :show_issue_templates
    get :index, params: { project_id: 1 }
    assert_response :forbidden
  end

  def test_index_with_normal_should_be_success
    get :index, params: { project_id: 1 }
    assert_response :success
  end

  def test_browser_titles_name_the_page
    get :index, params: { project_id: 1 }
    assert_select 'head title', text: 'Template for note - eCookbook - Redmine'
    get :show, params: { id: 1, project_id: 1 }
    assert_select 'head title', text: 'note template 1 - Template for note - eCookbook - Redmine'

    Role.find(1).add_permission! :edit_issue_templates
    get :new, params: { project_id: 1 }
    assert_select 'head title', text: 'Add template - Issue templates - Settings - eCookbook - Redmine'
    get :show, params: { id: 1, project_id: 1 }
    assert_select 'head title', text: 'note template 1 - Issue templates - Settings - eCookbook - Redmine'
  end

  # The list of an administrator is on the settings tab (ProjectsControllerTest).
  def test_index_sends_whoever_manages_the_templates_to_the_settings_tab
    @request.session[:user_id] = 1  # admin
    get :index, params: { project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'

    @request.session[:user_id] = 2
    Role.find(1).add_permission! :edit_issue_templates
    get :index, params: { project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
  end

  def test_editor_pages_belong_to_the_settings_tab
    Role.find(1).add_permission! :edit_issue_templates

    get :show, params: { id: 1, project_id: 1 }
    assert_select 'h2', text: 'Settings » Issue templates » note template 1'
    assert_select 'h2 a[href=?]', '/projects/ecookbook/settings/issue_templates'
    assert_select '#main-menu a.settings.selected'
    assert_select '#edit-note_template a[href=?]', '/projects/ecookbook/settings/issue_templates', text: 'Cancel'

    get :new, params: { project_id: 1 }
    assert_select 'h2', text: 'Settings » Issue templates » Add template'
    assert_select '#main-menu a.settings.selected'
    assert_select '#issue_template-form a[href=?]', '/projects/ecookbook/settings/issue_templates', text: 'Cancel'
  end

  def test_reader_pages_lead_back_to_the_read_only_list
    get :show, params: { id: 1, project_id: 1 }
    assert_select 'h2', text: 'Template for note » note template 1'
    assert_select 'h2 a[href=?]', '/projects/ecookbook/note_templates'
    assert_select '#main-menu a.issues.selected'
  end

  def test_index_should_appear_note_templates_with_open_visibility
    ids = NoteTemplate.reorder(id: :asc).where(project_id: 1).open.pluck(:id)
    assert_equal [4], ids

    get :index, params: { project_id: 1 }
    assert_response :success

    assert_select 'table.template_list tbody tr.note_template' do
      ids.each do |id|
        assert_select 'td a[href=?]', "/projects/ecookbook/note_templates/#{id}", count: 2
      end
    end
  end

  def test_index_with_author_logged_in_should_appear_note_templates_with_mine_visibility
    user_id = 3 # dlopper
    @request.session[:user_id] = user_id
    Role.find(2).add_permission! :show_issue_templates

    ids = NoteTemplate.reorder(id: :asc).where(project_id: 1).mine_condition(user_id).pluck(:id)
    assert_equal [5], ids

    get :index, params: { project_id: 1 }
    assert_response :success

    assert_select 'table.template_list tbody tr.note_template' do
      ids.each do |id|
        assert_select 'td a[href=?]', "/projects/ecookbook/note_templates/#{id}", count: 2
      end
    end
  end

  def test_index_should_appear_note_templates_with_roles_visibility
    ids = NoteTemplate.reorder(id: :asc).where(project_id: 1).where(visibility: :roles).pluck(:id)
    assert_equal [2, 3], ids
    NoteTemplate.find(3).update_column(:author_id, 1)

    @request.session[:user_id] = 2  # jsmith
    Role.find(1).add_permission! :show_issue_templates

    get :index, params: { project_id: 1 }
    assert_response :success

    assert_select 'table.template_list tbody tr.note_template' do
      assert_select 'td a[href=?]', '/projects/ecookbook/note_templates/2', count: 2
      assert_select 'td a[href=?]', "/projects/ecookbook/note_templates/3", count: 0
    end

    @request.session[:user_id] = 3  # dlopper
    Role.find(2).add_permission! :show_issue_templates

    get :index, params: { project_id: 1 }
    assert_response :success

    assert_select 'table.template_list tbody tr.note_template' do
      assert_select 'td a[href=?]', '/projects/ecookbook/note_templates/2', count: 2
      assert_select 'td a[href=?]', '/projects/ecookbook/note_templates/3', count: 2
    end
  end

  def test_template_of_another_project_is_not_found_through_this_project
    Role.find(1).add_permission! :edit_issue_templates
    # Project 2 is private; jsmith's role there (Developer) has no template permission.
    template = NoteTemplate.create!(project_id: 2, tracker_id: 1, author_id: 1, name: 'Private note template',
                                    description: 'Secret', visibility: 'open', enabled: false)

    get :show, params: { project_id: 1, id: template.id }
    assert_response :not_found

    put :update, params: { project_id: 1, id: template.id, note_template: { description: 'Changed through project 1' } }
    assert_response :not_found
    assert_equal 'Secret', template.reload.description

    delete :destroy, params: { project_id: 1, id: template.id }
    assert_response :not_found
    assert NoteTemplate.exists?(template.id)
  end

  # For jsmith (role 1): 5 is personal of dlopper, 3 of admin is for role 2.
  def test_show_requires_the_template_to_be_visible
    NoteTemplate.find(3).update_column(:author_id, 1)
    [5, 3].each do |id|
      get :show, params: { project_id: 1, id: id }
      assert_response :not_found
    end

    [1, 2, 4].each do |id|
      get :show, params: { project_id: 1, id: id }
      assert_response :success
    end
  end

  def test_update_requires_the_template_to_be_visible
    Role.find(1).add_permission! :edit_issue_templates
    NoteTemplate.find(3).update_column(:author_id, 1)
    [5, 3].each do |id|
      put :update, params: { project_id: 1, id: id, note_template: { description: 'Changed' } }
      assert_response :not_found
      assert_not_equal 'Changed', NoteTemplate.find(id).description
    end

    put :update, params: { project_id: 1, id: 1, note_template: { description: 'Changed' } }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_equal 'Changed', NoteTemplate.find(1).description
  end

  def test_destroy_requires_the_template_to_be_visible
    Role.find(1).add_permission! :edit_issue_templates
    NoteTemplate.find(3).update_column(:author_id, 1)
    NoteTemplate.where(id: [1, 3, 5]).update_all(enabled: false)
    [5, 3].each do |id|
      delete :destroy, params: { project_id: 1, id: id }
      assert_response :not_found
      assert NoteTemplate.exists?(id)
    end

    delete :destroy, params: { project_id: 1, id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_not NoteTemplate.exists?(1)
  end

  def test_only_an_admin_can_manage_a_personal_template_of_another_user
    Role.find(1).add_permission! :edit_issue_templates
    get :show, params: { project_id: 1, id: 5 }
    assert_response :not_found

    @request.session[:user_id] = 1
    get :show, params: { project_id: 1, id: 5 }
    assert_response :success
    put :update, params: { project_id: 1, id: 5, note_template: { enabled: '0' } }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    delete :destroy, params: { project_id: 1, id: 5 }
    assert_not NoteTemplate.exists?(5)
  end

  def test_the_author_keeps_a_template_for_a_role_the_author_does_not_have
    Role.find(1).add_permission! :edit_issue_templates
    attributes = { name: 'For developers', description: 'Text', tracker_id: 1, visibility: 'roles', role_ids: [2] }
    post :create, params: { project_id: 1, note_template: attributes }
    template = NoteTemplate.find_by!(name: 'For developers')
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_equal [2], template.roles.ids

    get :show, params: { project_id: 1, id: template.id }
    assert_response :success

    put :update, params: { project_id: 1, id: template.id, note_template: { description: 'Changed', enabled: '0' } }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_equal ['Changed', [2]], [template.reload.description, template.roles.ids]

    delete :destroy, params: { project_id: 1, id: template.id }
    assert_not NoteTemplate.exists?(template.id)
  end

  def test_saving_another_authors_template_for_a_role_the_user_does_not_have_goes_to_the_list
    Role.find(1).add_permission! :edit_issue_templates
    NoteTemplate.find(2).update_column(:author_id, 1)
    put :update, params: { project_id: 1, id: 2, note_template: { visibility: 'roles', role_ids: [2] } }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
    assert_equal [2], NoteTemplate.find(2).roles.ids
  end

  def test_a_template_for_roles_without_a_role_names_the_field
    Role.find(1).add_permission! :edit_issue_templates
    post :create, params: { project_id: 1, note_template: { name: 'No role', description: 'Text', tracker_id: 1, visibility: 'roles' } }
    assert_response :success
    assert_select '#errorExplanation li', text: 'Role cannot be blank', count: 1
  end

  # on the settings tab, which the list sends them to (ProjectsControllerTest)
  def test_the_optional_settings_are_shown_only_to_who_may_manage_them
    get :index, params: { project_id: 1 }
    assert_select '.template_link_area', count: 2
    assert_select 'label', text: /Templates Optional Settings/, count: 0
    assert_select 'a[href=?]', '/projects/ecookbook/issue_templates_settings', count: 0

    Role.find(1).add_permission! :manage_issue_templates
    get :index, params: { project_id: 1 }
    assert_redirected_to '/projects/ecookbook/settings/issue_templates'
  end

  def test_the_global_note_templates_are_named_in_the_language_of_the_user
    GlobalNoteTemplate.find(1).projects << Project.find(1)
    { 'de' => 'Globale Notizvorlagen', 'es' => 'Plantillas de Notas Globales', 'fr' => 'Modèle de gabarit de note',
      'nl' => 'Globaal sjabloon voor notitie' }.each do |language, title|
      User.find(2).update_column(:language, language)
      get :index, params: { project_id: 1 }
      assert_select 'h3.issue_template', text: title
    end
  end

  def test_load_refuses_a_template_of_a_project_without_permission
    # Project 2 is private; jsmith's role there (Developer) has no template permission.
    template = NoteTemplate.create!(project_id: 2, tracker_id: 1, author_id: 1, name: 'Private note template',
                                    description: 'Secret', visibility: 'open', enabled: true)

    post :load, params: { note_template: { note_template_id: template.id } }
    assert_response :not_found
  end

  def test_load_returns_an_open_template_of_a_project_with_permission
    post :load, params: { note_template: { note_template_id: 4 } }
    assert_response :success
    assert_equal 'note template 4', JSON.parse(response.body)['note_template']['name']

    Role.find(1).remove_permission! :show_issue_templates
    post :load, params: { note_template: { note_template_id: 4 } }
    assert_response :not_found
  end

  def test_index_api_lists_note_templates
    @request.session[:user_id] = nil
    @request.headers['X-Redmine-API-Key'] = User.find(2).api_key
    with_settings(rest_api_enabled: '1') { get :index, params: { project_id: 1, format: 'json' } }
    assert_response :success
    template = JSON.parse(response.body)['note_templates'].detect { |t| t['id'] == 4 }
    assert_equal 'note template 4', template['name']
    assert_equal Tracker.find(1).name, template['tracker_name']
  end

  def test_index_api_lists_the_note_templates_the_user_can_see
    Role.find(2).add_permission! :show_issue_templates
    NoteTemplate.find(3).update_column(:author_id, 1)
    # 1 and 5 are personal (jsmith, dlopper), 2 is for the roles 1 and 2, 3 for role 2, 4 is open
    { 1 => [1, 2, 3, 4, 5], 2 => [1, 2, 4], 3 => [2, 3, 4, 5] }.each do |user_id, visible_ids|
      @request.session[:user_id] = nil
      @request.headers['X-Redmine-API-Key'] = User.find(user_id).api_key
      with_settings(rest_api_enabled: '1') { get :index, params: { project_id: 1, format: 'json' } }
      assert_response :success
      assert_equal visible_ids, JSON.parse(response.body)['note_templates'].map { |t| t['id'] }.sort
    end
  end

  def test_load_global_note_template_requires_it_to_be_offered_in_the_project
    template = GlobalNoteTemplate.find(1) # open, assigned to no project
    params = { note_template: { note_template_id: 1, template_type: 'global', project_id: 1 } }

    post :load, params: params
    assert_response :not_found

    template.projects << Project.find(1)
    post :load, params: params
    assert_response :success
    assert_equal 'global note template 1', JSON.parse(response.body)['note_template']['name']

    Role.find(1).remove_permission! :show_issue_templates
    post :load, params: params
    assert_response :not_found
  end

  def test_new_form_does_not_call_the_template_orphaned
    Role.find(1).add_permission! :edit_issue_templates
    get :new, params: { project_id: 1 }
    assert_response :success
    assert_not_include I18n.t(:orphaned_template), response.body
  end
end
