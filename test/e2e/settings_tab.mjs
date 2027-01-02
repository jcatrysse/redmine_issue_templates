// The "Issue templates" tab of the project settings: found through the Settings menu item,
// next to Versions and Categories for a manager; the only tab for a member who may edit or
// manage the templates without edit_project; new, edit, cancel, delete and the optional
// settings start from it and return to it, with a breadcrumb like core's. No project menu item,
// no tab for a member who may only use the templates, refused to a non-member.
import { e2e } from '../../.codex/e2e/lib.mjs';

const P = 'e2e-project';
const t = await e2e('settings-tab');
const fail = msg => t.problems.push(msg);
const flash = async (kind, re, what) => {
  const text = await t.page.locator(`#flash_${kind}, #errorExplanation`).first().innerText().catch(() => '');
  if (!re.test(text)) fail(`${what}: expected ${kind} ${re}, got ${JSON.stringify(text)}`);
};
const tabs = () => t.page.locator('#content div.tabs:not(.jstTabs) > ul > li > a').allInnerTexts();
const onTab = async what => {
  const url = new URL(t.page.url());
  if (!/\/projects\/e2e-project\/settings(\/issue_templates)?$/.test(url.pathname) ||
      (url.pathname.endsWith('/settings') && url.searchParams.get('tab') !== 'issue_templates')) fail(`${what}: not back on the tab (${url.pathname}${url.search})`);
  if (!(await t.page.locator('#tab-issue_templates.selected').count())) fail(`${what}: the tab is not selected`);
  if (!(await t.page.locator('#main-menu a.settings.selected').count())) fail(`${what}: Settings is not the current menu item`);
};
const breadcrumb = async (re, what, settings = true) => {
  const h2 = (await t.page.locator('#content h2').first().innerText()).replace(/\s+/g, ' ');
  if (!re.test(h2)) fail(`${what}: breadcrumb is ${JSON.stringify(h2)}`);
  if (settings && !(await t.page.locator('#main-menu a.settings.selected').count())) fail(`${what}: Settings is not the current menu item`);
};

// a manager (every permission): the tab sits after Categories, next to Versions
await t.login('manager');
t.page.on('dialog', d => d.accept());
await t.go(`/projects/${P}`);
if (await t.page.locator('#main-menu a.issue-templates').count()) fail('the project menu still has the templates');
await t.page.click('#main-menu a.settings');
await t.settle();
let names = await tabs();
const at = names.indexOf('Issue templates');
if (at < 0 || names[at - 1] !== 'Issue categories' || names[at - 2] !== 'Versions') fail(`manager tabs: ${names}`);
await t.page.click('#tab-versions');
await t.shot('manager-versions', 'For comparison: the Versions tab, the nearest core tab');
await t.page.click('#tab-issue_templates');
await t.settle();
await onTab('manager tab');
for (const name of ['E2E bug report', 'E2E feature request', 'E2E open note', 'E2E global template']) {
  if (!(await t.page.locator('#tab-content-issue_templates', { hasText: name }).count())) fail(`the tab misses ${name}`);
}
if (await t.page.locator('#tab-content-issue_templates a[href^="/global_issue_templates/"]').count()) fail('a non-administrator gets the link to the global templates');
await t.shot('manager-tab', 'The Issue templates tab after Versions and Issue categories: the project\'s issue and note templates with add, edit, delete and sort, the global templates for the project, and the optional settings collapsed below');

// a member who may edit and manage the templates, without edit_project
await t.login('templater');
t.page.on('dialog', d => d.accept());
await t.go(`/projects/${P}`);
if (await t.page.locator('#main-menu a.issue-templates').count()) fail('templater: the project menu still has the templates');
await t.page.click('#main-menu a.settings');
await t.settle();
names = await tabs();
if (names.length && JSON.stringify(names) !== JSON.stringify(['Issue templates'])) fail(`templater tabs: ${names}`);
if (!(await t.page.locator('#tab-content-issue_templates').isVisible())) fail('templater: the tab content is not shown');
await t.shot('templater-tab', 'Without edit_project the Settings menu item opens only the Issue templates tab');

await t.page.click('#tab-content-issue_templates a.icon-add[href$="/issue_templates/new"]');
await t.settle();
t.check('open new');
await breadcrumb(/^Settings » Issue templates » Add template/, 'new issue template');
await t.shot('templater-new', 'New issue template: breadcrumb Settings » Issue templates » Add template, Settings is the current menu item');
await t.page.click('#issue_template-form a:has-text("Cancel")');
await t.settle();
await onTab('cancel new');

const title = `E2E tab ${Date.now()}`;
await t.page.click('#tab-content-issue_templates a.icon-add[href$="/issue_templates/new"]');
await t.settle();
await t.page.selectOption('#issue_template_tracker_id', { label: 'Bug' });
await t.page.fill('#issue_template_description', 'Created from the settings tab');
await t.page.click('#issue_template-form input[type=submit]');
await t.settle();
t.check('create without title');
await flash('error', /Template name cannot be blank/, 'create without a title');
await breadcrumb(/^Settings » Issue templates » Add template/, 'refused create');
await t.page.fill('#issue_template_title', title);
await t.page.click('#issue_template-form input[type=submit]');
await t.settle();
t.check('create');
await flash('notice', /Successful creation/, 'create');
await onTab('after create');
if (!(await t.page.locator('#issue_templates_list td.template_title', { hasText: title }).count())) fail('the new template is not on the tab');
await t.shot('templater-created', 'Saved: back on the tab with the new template listed');

await t.page.click(`#issue_templates_list td.template_title a:has-text("${title}")`);
await t.settle();
t.check('open template');
await breadcrumb(new RegExp(`^Settings » Issue templates » ${title}`), 'edit issue template');
const browserTitle = await t.page.title();
if (!browserTitle.startsWith(`${title} - Issue templates - Settings`)) fail(`browser title: ${browserTitle}`);
await t.shot('templater-edit', 'Editing a template: breadcrumb Settings » Issue templates » name, Settings current');
await t.page.fill('#issue_template_description', 'Changed from the settings tab');
await t.page.uncheck('#issue_template_enabled');
await t.page.click('#edit-issue_template input[type=submit]');
await t.settle();
t.check('update');
await flash('notice', /Successful update/, 'update');
await onTab('after update');
await t.page.click(`#issue_templates_list td.template_title a:has-text("${title}")`);
await t.settle();
if (!(await t.page.locator('#issue_template_description').inputValue()).includes('Changed from the settings tab')) fail('update not saved');
await t.page.click('#edit-issue_template a:has-text("Cancel")');
await t.settle();
await onTab('cancel edit');

const row = t.page.locator('#issue_templates_list tr', { hasText: title });
await row.locator('a.icon-del').click();
await t.settle();
t.check('delete');
await flash('notice', /Successful deletion/, 'delete');
await onTab('after delete');
if (await t.page.locator('#issue_templates_list', { hasText: title }).count()) fail('deleted template still listed');
await t.shot('templater-deleted', 'Deleting a disabled template from its row on the tab: back on the tab, the template is gone');

const enabled = t.page.locator('#issue_templates_list tr', { hasText: 'E2E bug minimal' }).locator('a.icon-del');
if ((await enabled.getAttribute('disabled')) === null || (await enabled.getAttribute('href')) !== null) fail('Delete of an enabled template is not disabled');
if (!/disable this before deleting/.test(await enabled.getAttribute('title') || '')) fail('the disabled Delete does not say why');
await enabled.hover();
await enabled.click({ force: true });
await t.page.waitForTimeout(500);
t.check('delete enabled');
await onTab('disabled delete');
if (!(await t.page.locator('#issue_templates_list', { hasText: 'E2E bug minimal' }).count())) fail('the enabled template is gone');
await t.shot('templater-delete-disabled', 'For an enabled template the Delete in its row is disabled, its tooltip says to disable the template first (as on the template page)', { full: false });

const note = `E2E tab note ${Date.now()}`;
await t.page.click('#tab-content-issue_templates a.icon-add[href$="/note_templates/new"]');
await t.settle();
await breadcrumb(/^Settings » Issue templates » Add template/, 'new note template');
await t.page.fill('#note_template_name', note);
await t.page.selectOption('#note_template_tracker_id', { label: 'Bug' });
await t.page.fill('#note_template_description', 'Note from the settings tab');
await t.page.click('#content input[type=submit][name=commit]');
await t.settle();
t.check('create note');
await flash('notice', /Successful creation/, 'create note');
await onTab('after note create');
const noteRow = t.page.locator('#note_templates_list tr', { hasText: note });
await noteRow.locator('a.icon-del').click();
await t.settle();
await flash('notice', /Successful deletion/, 'delete note');
await onTab('after note delete');

// the optional settings, collapsed below the lists
if (await t.page.locator('#settings_help_message').isVisible()) fail('the optional settings are not collapsed');
await t.page.click('#issue_templates_optional_settings legend');
await t.page.fill('#settings_help_message', 'E2E help: pick the template that matches your report. (tab)');
await t.shot('templater-settings', 'The optional settings unfolded under the lists');
await t.page.click('#issue_templates_settings input[type=submit]');
await t.settle();
t.check('settings');
await flash('notice', /Successful update/, 'settings');
await onTab('after settings');
await t.page.click('#issue_templates_optional_settings legend');
if (!(await t.page.inputValue('#settings_help_message')).endsWith('(tab)')) fail('settings not saved');
await t.page.fill('#settings_help_message', 'E2E help: pick the template that matches your report.');
await t.page.click('#issue_templates_settings input[type=submit]');
await t.settle();
t.check('restore settings');

// the old addresses lead to the tab
await t.go(`/projects/${P}/issue_templates`);
await onTab('old list address');
await t.go(`/projects/${P}/note_templates`);
await onTab('old note list address');
await t.go(`/projects/${P}/issue_templates_settings`);
await onTab('old settings address');

// a member who may only use the templates: no Settings, the read-only list stays reachable
await t.login('reader');
await t.go(`/projects/${P}`);
if (await t.page.locator('#main-menu a.settings').count()) fail('reader gets the Settings menu item');
if (await t.page.locator('#main-menu a.issue-templates').count()) fail('reader: the project menu still has the templates');
await t.go(`/projects/${P}/settings/issue_templates`, { status: 403 });
await t.go(`/projects/${P}/issues/new`);
await t.page.waitForSelector('#template_area', { state: 'visible' });
await t.shot('reader-new-issue', 'A member who may only use the templates chooses them on the new issue form; no Settings in the menu', { full: false });
await t.go(`/projects/${P}/issue_templates`);
if (await t.page.locator('#content a[href*="/settings"], #content a.icon-add, #content a.icon-edit, #content a.icon-del').count()) fail('reader list offers a settings or edit link');
await t.shot('reader-list', 'The old list address stays the read-only list for a reader, without edit links or links into the settings');
await t.page.click('#content td.template_title a >> nth=0');
await t.settle();
await breadcrumb(/^Issue templates » /, 'reader template', false);
await t.page.click('#content h2 a');
await t.settle();
t.check('reader back');
if (!new URL(t.page.url()).pathname.endsWith('/issue_templates')) fail('reader breadcrumb does not lead back to the list');

// a member without the plugin's permissions, a non-member, an anonymous visitor
await t.login('reporter');
await t.go(`/projects/${P}`);
if (await t.page.locator('#main-menu a.settings').count()) fail('reporter gets the Settings menu item');
await t.go(`/projects/${P}/settings/issue_templates`, { status: 403 });
await t.login('outsider');
await t.go(`/projects/${P}`);
if (await t.page.locator('#main-menu a.settings').count()) fail('outsider gets the Settings menu item');
await t.go(`/projects/${P}/settings/issue_templates`, { status: 403 });
await t.go('/projects/e2e-private/settings/issue_templates', { status: 403 });
await t.shot('outsider-refused', 'A non-member is refused the settings of a private project (403)');
await t.anonymous();
await t.go(`/projects/${P}`);
if (await t.page.locator('#main-menu a.settings').count()) fail('anonymous gets the Settings menu item');

// the administrator also gets the link to the global templates
await t.login('admin');
await t.go(`/projects/${P}/settings/issue_templates`);
if (!(await t.page.locator('#tab-content-issue_templates a[href^="/global_issue_templates/"]').count())) fail('the administrator misses the link to the global templates');
await t.shot('admin-tab', 'The administrator sees the same tab, with the global templates linking to Administration');

await t.done();
