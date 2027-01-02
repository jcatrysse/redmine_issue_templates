# project-issue-templates

Run 2027-01-02T15:18:31.092Z against http://127.0.0.1:3000.

| screenshot | user | URL | shows |
|---|---|---|---|
| ![](project-issue-templates-list.png) | manager | `/projects/e2e-project/settings/issue_templates` | The old list address opens the settings tab: the project's templates per tracker, with the global templates for this project below |
| ![](project-issue-templates-issue-list.png) | manager | `/projects/e2e-project/issues` | The templates are under Settings, not in the project menu; the sidebar of the issue list does not repeat them |
| ![](project-issue-templates-create-invalid.png) | manager | `/projects/e2e-project/issue_templates` | Creating a template without a name is refused with a validation message |
| ![](project-issue-templates-created.png) | manager | `/projects/e2e-project/settings/issue_templates` | The new template is saved, back on the settings tab |
| ![](project-issue-templates-updated.png) | manager | `/projects/e2e-project/issue_templates/19` | Editing saves the new description; the template is now disabled |
| ![](project-issue-templates-copy.png) | manager | `/projects/e2e-project/issue_templates/new?copy_from=19` | Copy opens a new template form filled from the template, named copy_of_... |
| ![](project-issue-templates-deleted.png) | manager | `/projects/e2e-project/settings/issue_templates` | A disabled template is deleted after confirmation |
| ![](project-issue-templates-delete-enabled-disabled.png) | manager | `/projects/e2e-project/issue_templates/2` | For an enabled template the Delete link is disabled (its tooltip says only disabled templates can be deleted) |
| ![](project-issue-templates-delete-enabled-refused.png) | manager | `/projects/e2e-project/settings/issue_templates` | Sending the delete anyway is refused: the enabled template stays, the error says to disable it first |
| ![](project-issue-templates-orphaned.png) | manager | `/projects/e2e-project/settings/issue_templates` | The orphaned templates list (templates of trackers no longer in the project): none here |
| ![](project-issue-templates-cross-project-404.png) | manager | `/projects/e2e-project/issue_templates/5` | A template of another project is not reachable through this project's URL (404) |
| ![](project-issue-templates-reporter-refused.png) | reporter | `/projects/e2e-project/issue_templates` | Without show_issue_templates the template list is refused (403) |
| ![](project-issue-templates-reporter-issue-list.png) | reporter | `/projects/e2e-project/issues` | Without the permission the project menu has no templates |
| ![](project-issue-templates-outsider-refused.png) | outsider | `/projects/e2e-private/issue_templates` | A non-member is refused the private project's templates (403) |
