import { Controller } from '@hotwired/stimulus';

// An editor shown in an overlay over its list (shared/_editor_dialog): the
// Media file details and the Menus item editor. The server renders the
// dialog when a record is chosen; this opens it over the page. Escape, the ✕
// and Close/Cancel go back to the list without the record, which closes it.
export default class extends Controller {
  static values = { closeUrl: String };

  connect() {
    if (!this.element.open) this.element.showModal();
    document.documentElement.classList.add('editor-dialog-open');
    this.cancelled = (event) => {
      event.preventDefault();
      this.close();
    };
    this.element.addEventListener('cancel', this.cancelled);
  }

  disconnect() {
    this.element.removeEventListener('cancel', this.cancelled);
    document.documentElement.classList.remove('editor-dialog-open');
  }

  close() {
    window.location.assign(this.closeUrlValue);
  }
}
