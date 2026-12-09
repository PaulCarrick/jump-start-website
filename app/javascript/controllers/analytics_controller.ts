import { Controller } from '@hotwired/stimulus';

// Sends the site's visits and useful actions to Google Analytics through the
// Google tag (layouts/_google_tag.html.erb). It is attached to <body> only when
// the tag is on the page (production, public site, a Google tag ID in Settings).
//
// - Page views after Turbo navigations. Turbo swaps the page without a full
//   load, so the tag only sees the first one by itself. (Turn off "Page changes
//   based on browser history events" in the GA4 stream's enhanced measurement
//   so these are not counted twice.)
// - A finished contact form ("generate_lead"), named by the server in
//   data-analytics-event-value after the message is sent.
// - Clicks on email and phone links ("email_link_click", "phone_link_click").
// - Videos started and watched to the end ("video_start", "video_complete").
// - Clicks on anything an editor marks with data-analytics-event="name"
//   (and optionally data-analytics-label="..."), so page content can be
//   counted without code.

type AnalyticsParameters = Record<string, string | number | boolean | undefined>;

declare global {
  interface Window {
    gtag?: (...commandArguments: unknown[]) => void;
  }
}

// Page views after Turbo visits. This listener is added when the bundle loads,
// before the first turbo:load, which is the page the browser loaded itself and
// which the Google tag has already counted; every later one is a Turbo visit
// (fired once the new page is in place, not for cached previews). Without the
// Google tag on the page (admin screens, development) it sends nothing.
let firstLoadSeen = false;

document.addEventListener('turbo:load', () => {
  if (!firstLoadSeen) {
    firstLoadSeen = true;
    return;
  }
  sendAnalyticsEvent('page_view', {
    page_location: window.location.href,
    page_title: document.title
  });
});

function sendAnalyticsEvent(name: string, parameters: AnalyticsParameters = {}): void {
  if (typeof window.gtag !== 'function') return;
  const present = Object.fromEntries(Object.entries(parameters).filter(([, value]) => value !== undefined && value !== ''));
  window.gtag('event', name, present);
}

export default class extends Controller<HTMLElement> {
  static values = { event: String };

  declare readonly eventValue: string;
  declare readonly hasEventValue: boolean;

  private startedVideos = new WeakSet<HTMLMediaElement>();

  private readonly handleClick = (event: MouseEvent): void => this.trackClick(event);
  private readonly handlePlay = (event: Event): void => this.trackVideo(event, 'video_start');
  private readonly handleEnded = (event: Event): void => this.trackVideo(event, 'video_complete');

  connect(): void {
    this.element.addEventListener('click', this.handleClick);
    // Media events do not bubble, so they are caught on the way down.
    this.element.addEventListener('play', this.handlePlay, true);
    this.element.addEventListener('ended', this.handleEnded, true);

    if (this.hasEventValue && this.eventValue) {
      const name = this.eventName(this.eventValue);
      // Removed once sent, so Turbo's snapshot of this page cannot send it again.
      this.element.removeAttribute('data-analytics-event-value');
      if (name) this.send(name);
    }
  }

  disconnect(): void {
    this.element.removeEventListener('click', this.handleClick);
    this.element.removeEventListener('play', this.handlePlay, true);
    this.element.removeEventListener('ended', this.handleEnded, true);
  }

  private trackClick(event: MouseEvent): void {
    const target = event.target instanceof Element ? event.target : null;
    if (!target) return;

    const marked = target.closest<HTMLElement>('[data-analytics-event]');
    if (marked) {
      const name = this.eventName(marked.dataset.analyticsEvent);
      if (name) {
        this.send(name, { label: marked.dataset.analyticsLabel || this.labelOf(marked) });
      }
    }

    const link = target.closest<HTMLAnchorElement>('a[href]');
    if (!link) return;
    const address = link.getAttribute('href') || '';
    if (address.startsWith('mailto:')) {
      this.send('email_link_click', { link_text: this.labelOf(link) });
    } else if (address.startsWith('tel:')) {
      this.send('phone_link_click', { link_text: this.labelOf(link) });
    }
  }

  private trackVideo(event: Event, name: 'video_start' | 'video_complete'): void {
    const media = event.target;
    if (!(media instanceof HTMLVideoElement)) return;
    if (name === 'video_start') {
      if (this.startedVideos.has(media)) return;
      this.startedVideos.add(media);
    }
    this.send(name, {
      video_url: media.currentSrc || media.src,
      video_title: media.getAttribute('title') || media.getAttribute('aria-label') || undefined,
      video_duration: Number.isFinite(media.duration) ? Math.round(media.duration) : undefined
    });
  }

  // GA4 event names: letters, digits and underscores, starting with a letter,
  // up to 40 characters.
  private eventName(name: string | undefined): string | null {
    const cleaned = (name || '').trim();
    return /^[A-Za-z][A-Za-z0-9_]{0,39}$/.test(cleaned) ? cleaned : null;
  }

  private labelOf(element: HTMLElement): string {
    return (element.getAttribute('aria-label') || element.textContent || '').trim().slice(0, 100);
  }

  private send(name: string, parameters: AnalyticsParameters = {}): void {
    sendAnalyticsEvent(name, parameters);
  }
}
