# settings-tab

Run 2027-01-02T15:19:59.848Z against http://127.0.0.1:3000.

| screenshot | user | URL | shows |
|---|---|---|---|
| ![](settings-tab-manager-versions.png) | manager | `/projects/e2e-project/settings/versions` | For comparison: the Versions tab, the nearest core tab |
| ![](settings-tab-manager-tab.png) | manager | `/projects/e2e-project/settings/issue_templates` | The Issue templates tab after Versions and Issue categories: the project's issue and note templates with add, edit, delete and sort, the global templates for the project, and the optional settings collapsed below |
| ![](settings-tab-templater-tab.png) | templater | `/projects/e2e-project/settings` | Without edit_project the Settings menu item opens only the Issue templates tab |
| ![](settings-tab-templater-new.png) | templater | `/projects/e2e-project/issue_templates/new` | New issue template: breadcrumb Settings » Issue templates » Add template, Settings is the current menu item |
| ![](settings-tab-templater-created.png) | templater | `/projects/e2e-project/settings/issue_templates` | Saved: back on the tab with the new template listed |
| ![](settings-tab-templater-edit.png) | templater | `/projects/e2e-project/issue_templates/20` | Editing a template: breadcrumb Settings » Issue templates » name, Settings current |
| ![](settings-tab-templater-deleted.png) | templater | `/projects/e2e-project/settings/issue_templates` | Deleting a disabled template from its row on the tab: back on the tab, the template is gone |
| ![](settings-tab-templater-delete-disabled.png) | templater | `/projects/e2e-project/settings/issue_templates` | For an enabled template the Delete in its row is disabled, its tooltip says to disable the template first (as on the template page) |
| ![](settings-tab-templater-settings.png) | templater | `/projects/e2e-project/settings/issue_templates` | The optional settings unfolded under the lists |
| ![](settings-tab-reader-new-issue.png) | reader | `/projects/e2e-project/issues/new` | A member who may only use the templates chooses them on the new issue form; no Settings in the menu |
| ![](settings-tab-reader-list.png) | reader | `/projects/e2e-project/issue_templates` | The old list address stays the read-only list for a reader, without edit links or links into the settings |
| ![](settings-tab-outsider-refused.png) | outsider | `/projects/e2e-private/settings/issue_templates` | A non-member is refused the settings of a private project (403) |
| ![](settings-tab-admin-tab.png) | admin | `/projects/e2e-project/settings/issue_templates` | The administrator sees the same tab, with the global templates linking to Administration |
