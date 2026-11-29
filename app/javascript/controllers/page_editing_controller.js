import { Controller } from '@hotwired/stimulus';

// Editing a page from the public site. Right-clicking shows a small menu with
// "Edit": a picture opens the media library on it, a column opens that
// column, the space around a section opens that section, and anywhere else
// (such as beside the buttons) opens the page. Each section's handle also has
// ✎ Edit, and the bar has "Page and sections". The editor opens in an overlay
// over the page (see "The editor overlay" below); it closes on Save or
// Cancel, and after a save the page reloads, where it was, to show it.
// Shift + right-click gives the browser's own menu.
export default class extends Controller {
  static values = { editor: String, image: String, sections: String, duplicate: String, open: String };

  connect() {
    this.addSectionHandles();
    this.showNote();
    this.close = this.close.bind(this);
    this.finished = this.finished.bind(this);
    this.escape = event => { if (event.key === 'Escape') this.close(); };
    document.addEventListener('click', this.close);
    document.addEventListener('scroll', this.close, true);
    document.addEventListener('keydown', this.escape);
    window.addEventListener('message', this.finished);
    // Opened from Review and publish on a section or column: its editor first.
    if (this.openValue) {
      const address = new URL(window.location.href);
      address.searchParams.delete('edit_cell');
      address.searchParams.delete('edit_section');
      window.history.replaceState(window.history.state, '', address);
      this.openEditor({ title: 'Editor', url: this.openValue });
    }
  }

  disconnect() {
    document.removeEventListener('click', this.close);
    document.removeEventListener('scroll', this.close, true);
    document.removeEventListener('keydown', this.escape);
    window.removeEventListener('message', this.finished);
    this.close();
    this.overlay?.remove();
  }

  target(element, y) {
    const image = element.closest('img');
    if (image && element.closest('#contents')) {
      return { label: 'Edit image', title: 'Media', url: `${this.imageValue}?src=${encodeURIComponent(image.currentSrc || image.src)}`, outline: image };
    }
    const section = element.closest('[data-section-id]');
    const sectionChoice = section && this.sectionChoice(section);
    const cell = element.closest('[data-cell-id]');
    if (cell) {
      // Columns stretch to the height of their row, so the white space above
      // and below a row's content lies inside them: that space is the section.
      if (section && y !== null && this.outsideContent(section, y)) return sectionChoice;
      return { label: 'Edit column', title: `Column in ${section?.dataset.sectionName || 'this section'}`, url: `${this.editorValue}?cell=${cell.dataset.cellId}`, outline: cell };
    }
    if (sectionChoice) return sectionChoice;
    return this.pageChoice();
  }

  sectionChoice(section) {
    return { label: 'Edit section', title: `Section ${section.dataset.sectionName || ''}`.trim(), url: `${this.editorValue}?section=${section.dataset.sectionId}`, outline: section };
  }

  pageChoice() {
    return { label: 'Edit page', title: 'Page and sections', url: this.editorValue, outline: null };
  }

  editPage(event) {
    event?.stopPropagation();
    this.openEditor(this.pageChoice());
  }

  // Whether a point is above the first or below the last content of a row.
  outsideContent(section, y) {
    const boxes = Array.from(section.querySelectorAll('[data-cell-id] *'))
      .filter(node => !node.children.length || /^(IMG|VIDEO|IFRAME|TABLE|UL|OL|P|H[1-6]|BLOCKQUOTE|PRE|FIGURE)$/.test(node.tagName))
      .map(node => node.getBoundingClientRect())
      .filter(box => box.height > 0 && box.width > 0);
    if (!boxes.length) return false;
    const top = Math.min(...boxes.map(box => box.top));
    const bottom = Math.max(...boxes.map(box => box.bottom));
    return y < top || y > bottom;
  }

  open(event) {
    if (event.shiftKey) return;
    // Links and form fields inside the page keep their own menu only with Shift.
    event.preventDefault();
    this.close();
    // The section's floating handle sits over the top of its first column:
    // right-clicking it means the part of the page underneath.
    let element = event.target;
    if (element.closest?.('.page-edit-section-handle')) {
      element = document.elementsFromPoint(event.clientX, event.clientY)
        .find(each => !each.closest('.page-edit-section-handle')) || element;
    }
    const choice = this.target(element, event.clientY);
    const menu = document.createElement('div');
    menu.className = 'page-edit-menu';
    menu.setAttribute('role', 'menu');
    // The part under the pointer first; on a column, its section as well
    // (and the column when the pointer was in the space around it).
    const section = element.closest?.('[data-section-id]');
    const cell = element.closest?.('[data-cell-id]');
    const choices = [ choice ];
    if (cell && section) {
      const cellChoice = this.target(cell, null);
      const sectionChoice = this.sectionChoice(section);
      [ cellChoice, sectionChoice ].forEach(other => {
        if (!choices.some(existing => existing.url === other.url)) choices.push(other);
      });
    }
    const items = choices.map(each => {
      const item = document.createElement('button');
      item.type = 'button';
      item.className = 'page-edit-menu-item';
      item.setAttribute('role', 'menuitem');
      item.textContent = each.label;
      item.addEventListener('click', clickEvent => {
        clickEvent.stopPropagation();
        this.close();
        this.openEditor(each);
      });
      menu.append(item);
      return item;
    });
    const item = items[0];
    // Duplicating: the section under the pointer, or its whole group.
    if (section && this.duplicateValue) {
      const extra = [ { label: 'Duplicate section…', group: false } ];
      if (section.dataset.sectionGroup) extra.push({ label: `Duplicate group “${section.dataset.sectionGroup}”…`, group: true });
      extra.forEach(choiceForCopy => {
        const copyItem = document.createElement('button');
        copyItem.type = 'button';
        copyItem.className = 'page-edit-menu-item';
        copyItem.setAttribute('role', 'menuitem');
        copyItem.textContent = choiceForCopy.label;
        copyItem.addEventListener('click', clickEvent => {
          clickEvent.stopPropagation();
          this.close();
          this.askDuplicate(section, choiceForCopy.group);
        });
        menu.append(copyItem);
      });
    }
    const hint = document.createElement('div');
    hint.className = 'page-edit-menu-hint';
    hint.textContent = 'Shift + right-click: browser menu';
    menu.append(hint);
    document.body.append(menu);
    const width = menu.offsetWidth;
    const height = menu.offsetHeight;
    menu.style.left = `${Math.min(event.clientX, window.innerWidth - width - 8)}px`;
    menu.style.top = `${Math.min(event.clientY, window.innerHeight - height - 8)}px`;
    this.menu = menu;
    if (choice.outline) {
      this.outlined = choice.outline;
      this.outlined.classList.add('page-edit-target');
    }
    item.focus();
  }

  close() {
    this.menu?.remove();
    this.menu = null;
    this.outlined?.classList.remove('page-edit-target');
    this.outlined = null;
  }

  // Moving sections ----------------------------------------------------------
  // Each section gets a handle (shown when pointed at): drag it to move the
  // section up or down, or use its arrows. The new order is saved as drafts
  // and the page reloads to show it.

  // A section can be drawn as more than one block; they move together.
  blocks(id) {
    return Array.from(this.element.querySelectorAll(`[data-section-id="${id}"]`));
  }

  sectionIds() {
    const ids = Array.from(this.element.querySelectorAll('[data-section-id]'), block => block.dataset.sectionId);
    return ids.filter((id, index) => ids.indexOf(id) === index);
  }

  // The sections that move as one (marked by the server): a section with a
  // "Show More" button and the sections it opens, or one section group.
  // Moving one used to split a project from its hidden part, so its Show More
  // ended up far from the heading it belonged to.
  unit(id) {
    const unit = this.blocks(id)[0]?.dataset.sectionUnit;
    if (!unit) return [ id ];
    return this.sectionIds().filter(sectionId => this.blocks(sectionId)[0].dataset.sectionUnit === unit);
  }

  unitBlocks(id) {
    return this.unit(id).flatMap(sectionId => this.blocks(sectionId));
  }

  // The units in page order, each named by its first section.
  units() {
    const seen = new Set();
    return this.sectionIds().filter(id => {
      if (seen.has(id)) return false;
      this.unit(id).forEach(member => seen.add(member));
      return true;
    });
  }

  addSectionHandles() {
    if (!this.sectionsValue) return;
    const seen = new Set();
    this.element.querySelectorAll('[data-section-id]').forEach(block => {
      const id = block.dataset.sectionId;
      if (seen.has(id)) return;
      seen.add(id);
      const together = this.unit(id).length > 1 ? ' with its Show More group' : '';
      const handle = document.createElement('div');
      handle.className = 'page-edit-section-handle';
      handle.innerHTML = `
        <button type="button" data-edit="section" title="Edit this section" aria-label="Edit this section">✎ Edit</button>
        <span class="page-edit-drag" draggable="true" title="Drag to move this section${together}" aria-hidden="true">⠿ Move</span>
        <button type="button" data-move="up" title="Move this section up${together}" aria-label="Move this section up${together}">↑</button>
        <button type="button" data-move="down" title="Move this section down${together}" aria-label="Move this section down${together}">↓</button>`;
      handle.querySelector('[data-edit="section"]').addEventListener('click', event => { event.stopPropagation(); this.openEditor(this.sectionChoice(block)); });
      handle.querySelector('[data-move="up"]').addEventListener('click', event => { event.stopPropagation(); this.step(id, -1); });
      handle.querySelector('[data-move="down"]').addEventListener('click', event => { event.stopPropagation(); this.step(id, 1); });
      const grip = handle.querySelector('.page-edit-drag');
      grip.addEventListener('dragstart', event => this.dragStart(event, id));
      grip.addEventListener('dragend', () => this.dragEnd());
      block.prepend(handle);
    });
    this.element.addEventListener('dragover', event => this.dragOver(event));
    this.element.addEventListener('drop', event => this.drop(event));
  }

  step(id, direction) {
    const units = this.units();
    const own = this.unit(id)[0];
    const other = units[units.indexOf(own) + direction];
    if (!other) return this.flash(direction < 0 ? 'This section is already first.' : 'This section is already last.');
    this.place(id, other, direction > 0);
    this.saveOrder();
  }

  // Puts the moving group's blocks before or after another group's.
  place(id, targetId, after) {
    const moving = this.unitBlocks(id);
    const target = this.unitBlocks(targetId);
    if (after) target[target.length - 1].after(...moving);
    else target[0].before(...moving);
  }

  dragStart(event, id) {
    this.draggedSection = id;
    event.dataTransfer.effectAllowed = 'move';
    event.dataTransfer.setData('text/plain', id);
    this.unitBlocks(id).forEach(block => block.classList.add('page-edit-dragging'));
  }

  dropPlace(event) {
    if (!this.draggedSection) return null;
    const block = event.target.closest?.('[data-section-id]');
    if (!block || this.unit(this.draggedSection).includes(block.dataset.sectionId)) return null;
    const blocks = this.unitBlocks(block.dataset.sectionId);
    const top = blocks[0].getBoundingClientRect().top;
    const bottom = blocks[blocks.length - 1].getBoundingClientRect().bottom;
    return { id: block.dataset.sectionId, after: event.clientY > (top + bottom) / 2, blocks };
  }

  dragOver(event) {
    const place = this.dropPlace(event);
    if (!place) return;
    event.preventDefault();
    this.clearMarkers();
    if (place.after) place.blocks[place.blocks.length - 1].classList.add('page-edit-drop-after');
    else place.blocks[0].classList.add('page-edit-drop-before');
  }

  drop(event) {
    const place = this.dropPlace(event);
    if (!place) return;
    event.preventDefault();
    const id = this.draggedSection;
    this.dragEnd();
    this.place(id, place.id, place.after);
    this.saveOrder();
  }

  dragEnd() {
    this.element.querySelectorAll('.page-edit-dragging').forEach(block => block.classList.remove('page-edit-dragging'));
    this.clearMarkers();
    this.draggedSection = null;
  }

  clearMarkers() {
    this.element.querySelectorAll('.page-edit-drop-before, .page-edit-drop-after')
      .forEach(block => block.classList.remove('page-edit-drop-before', 'page-edit-drop-after'));
  }

  flash(message) {
    let note = document.querySelector('.page-edit-moving');
    if (!note) {
      note = document.createElement('div');
      note.className = 'page-edit-moving';
      note.setAttribute('role', 'status');
      document.body.append(note);
    }
    note.textContent = message;
    clearTimeout(this.flashTimer);
    this.flashTimer = setTimeout(() => note.remove(), 2500);
  }

  async saveOrder() {
    this.flash('Saving the new order…');
    try {
      const token = document.querySelector('meta[name="csrf-token"]')?.content;
      const response = await fetch(this.sectionsValue, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': token },
        body: JSON.stringify({ sections: this.sectionIds() })
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok) throw new Error(result.error || 'The new order could not be saved.');
      this.flash('Saved as a draft.');
    } catch (error) {
      this.flash(`${error.message} Reloading…`);
    }
    setTimeout(() => window.location.reload(), 500);
  }

  // Duplicating ---------------------------------------------------------------
  // A small box asks for the name: the copy's name for one section, or the new
  // group's name (put in front of each section's name) for a group. The copies
  // go at the end of the page, as drafts; the page reloads and scrolls to them.

  askDuplicate(section, wholeGroup) {
    this.dialog?.remove();
    const name = section.dataset.sectionName || 'section';
    const group = section.dataset.sectionGroup;
    const members = Array.from(this.element.querySelectorAll('[data-section-id]'))
      .filter(block => block.dataset.sectionGroup === group)
      .map(block => block.dataset.sectionName)
      .filter((value, index, list) => list.indexOf(value) === index);
    const dialog = document.createElement('dialog');
    dialog.className = 'page-edit-dialog';
    dialog.innerHTML = `
      <form method="dialog">
        <h2></h2>
        <label class="form-label"></label>
        <input class="form-control" required pattern="[A-Za-z0-9_\\-. ]+" title="Letters, numbers, spaces, dots, dashes and underscores">
        <p class="form-text page-edit-dialog-hint"></p>
        <p class="page-edit-dialog-error" role="alert"></p>
        <div class="page-edit-dialog-buttons">
          <button type="button" class="btn btn-outline-secondary" value="cancel">Cancel</button>
          <button type="submit" class="btn btn-primary">Duplicate</button>
        </div>
      </form>`;
    const input = dialog.querySelector('input');
    const hint = dialog.querySelector('.page-edit-dialog-hint');
    if (wholeGroup) {
      dialog.querySelector('h2').textContent = `Duplicate the group “${group}”`;
      dialog.querySelector('label').textContent = 'Name for the new group';
      input.value = `${group}-copy`;
      const preview = () => {
        const prefix = input.value.trim() || 'name';
        hint.textContent = `${members.length} sections, named ${members.slice(0, 3).map(member => `${prefix}-${member}`).join(', ')}${members.length > 3 ? ', …' : ''}. They go at the end of the page.`;
      };
      input.addEventListener('input', preview);
      preview();
    } else {
      dialog.querySelector('h2').textContent = `Duplicate the section “${name}”`;
      dialog.querySelector('label').textContent = 'Name for the copy';
      input.value = `${name}-copy`;
      hint.textContent = 'The copy and its columns go at the end of the page.';
    }
    dialog.querySelector('[value="cancel"]').addEventListener('click', () => dialog.close());
    dialog.addEventListener('close', () => dialog.remove());
    dialog.querySelector('form').addEventListener('submit', submitEvent => {
      submitEvent.preventDefault();
      if (!input.reportValidity()) return;
      this.duplicate(section, wholeGroup, input.value.trim(), dialog);
    });
    document.body.append(dialog);
    this.dialog = dialog;
    dialog.showModal();
    input.select();
  }

  async duplicate(section, wholeGroup, name, dialog) {
    const error = dialog.querySelector('.page-edit-dialog-error');
    const button = dialog.querySelector('[type="submit"]');
    button.disabled = true;
    error.textContent = '';
    try {
      const token = document.querySelector('meta[name="csrf-token"]')?.content;
      const response = await fetch(this.duplicateValue.replace('SECTION_ID', section.dataset.sectionId), {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': token },
        body: JSON.stringify({ section_name: name, group: wholeGroup ? 1 : 0 })
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok) throw new Error(result.error || 'The section could not be duplicated.');
      try {
        sessionStorage.setItem('page-editing-note', JSON.stringify({ id: result.sections?.[0]?.id, message: result.message }));
      } catch (_storageError) {
        // Without storage the page still reloads with the copies.
      }
      window.location.reload();
    } catch (failure) {
      error.textContent = failure.message;
      button.disabled = false;
    }
  }

  // After the reload: go back to where the page was, scroll to a copy just
  // made, and say what happened.
  showNote() {
    let note = null;
    try {
      note = JSON.parse(sessionStorage.getItem('page-editing-note') || 'null');
      sessionStorage.removeItem('page-editing-note');
    } catch (_error) {
      note = null;
    }
    if (!note) return;
    if (Number.isFinite(note.scroll) && note.path === window.location.pathname) window.scrollTo(0, note.scroll);
    const block = note.id && this.element.querySelector(`[data-section-id="${note.id}"]`);
    if (block) {
      block.scrollIntoView({ block: 'center' });
      block.classList.add('page-edit-target');
      setTimeout(() => block.classList.remove('page-edit-target'), 2500);
    }
    if (note.message) {
      this.flash(note.id ? `${note.message} Right-click it and choose Edit section to change the names.` : note.message);
      clearTimeout(this.flashTimer);
      this.flashTimer = setTimeout(() => document.querySelector('.page-edit-moving')?.remove(), 7000);
    }
  }

  // Reloads the page (or goes to its new address), remembering where it was
  // and what to say once it is back.
  reloadWith(note, path = window.location.pathname + window.location.search) {
    try {
      sessionStorage.setItem('page-editing-note', JSON.stringify({ ...note, scroll: window.scrollY, path: window.location.pathname }));
    } catch (_storageError) {
      // Without storage the page still reloads with the change.
    }
    if (path === window.location.pathname + window.location.search) window.location.reload();
    else window.location.href = path;
  }

  // The editor overlay ----------------------------------------------------------
  // A window over the page (most of the screen, the page dimmed around it)
  // holding the admin editor in a frame. The editor's Save and Cancel go to
  // the editor's "done" page, which sends a message here: Save reloads the
  // page to show the change, Cancel only closes. ✕ and Escape close it too,
  // reloading if anything was saved inside it (the frame loaded more than once).

  openEditor(choice) {
    this.overlay?.remove();
    const overlay = document.createElement('dialog');
    overlay.className = 'page-editor-overlay';
    overlay.setAttribute('aria-label', choice.title || 'Editor');
    overlay.innerHTML = `
      <div class="page-editor-overlay-header">
        <h2 class="page-editor-overlay-title"></h2>
        <button type="button" class="page-editor-overlay-close" aria-label="Close the editor and go back to the page" title="Close">✕</button>
      </div>
      <iframe class="page-editor-overlay-frame" title="Editor"></iframe>`;
    overlay.querySelector('.page-editor-overlay-title').textContent = choice.title || 'Editor';
    const frame = overlay.querySelector('iframe');
    frame.title = choice.title || 'Editor';
    // The address is set before the frame is on the page, so the only loads
    // counted are the editor's own pages (not an empty frame first).
    frame.src = choice.url;
    this.frameLoads = 0;
    frame.addEventListener('load', () => { this.frameLoads += 1; });
    overlay.querySelector('.page-editor-overlay-close').addEventListener('click', () => this.closeEditor());
    // Escape: close the same way as ✕ (the browser would close the dialog).
    overlay.addEventListener('cancel', cancelEvent => { cancelEvent.preventDefault(); this.closeEditor(); });
    document.body.append(overlay);
    document.documentElement.classList.add('page-editor-open');
    this.overlay = overlay;
    this.frame = frame;
    overlay.showModal();
  }

  closeEditor({ changed = this.frameLoads > 1 } = {}) {
    this.overlay?.close();
    this.overlay?.remove();
    this.overlay = null;
    this.frame = null;
    document.documentElement.classList.remove('page-editor-open');
    if (changed) this.reloadWith({});
  }

  // The editor's "done" page (app/views/admin/pages/editor_done.html.erb).
  finished(event) {
    if (!this.frame || event.source !== this.frame.contentWindow || event.origin !== window.location.origin) return;
    const details = event.data || {};
    if (details.type !== 'page-editor') return;
    if (details.action === 'canceled') {
      // Loads: the editor, then perhaps this done page; more means a save inside.
      this.closeEditor({ changed: this.frameLoads > 2 });
      return;
    }
    this.overlay?.close();
    this.reloadWith({ message: details.message }, details.path || undefined);
  }
}
