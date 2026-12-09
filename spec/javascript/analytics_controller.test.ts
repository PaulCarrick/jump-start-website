import { describe, it, expect, beforeAll, beforeEach, afterAll, vi } from 'vitest';
import { Application } from '@hotwired/stimulus';
import AnalyticsController from '../../app/javascript/controllers/analytics_controller';

// The Google Analytics controller (layouts/_google_tag.html.erb puts it on <body>).
describe('analytics_controller', () => {
  let application: Application;
  const gtag = vi.fn();

  const settle = () => new Promise((resolve) => setTimeout(resolve, 0));

  beforeAll(() => {
    window.gtag = gtag;
    // Clicked links stay on the test page.
    document.addEventListener('click', (event) => event.preventDefault());
    application = Application.start();
    application.register('analytics', AnalyticsController);
  });

  afterAll(() => application.stop());

  beforeEach(() => gtag.mockClear());

  async function renderBody(html: string, attributes = 'data-controller="analytics"') {
    document.body.outerHTML = `<body ${attributes}>${html}</body>`;
    await settle();
  }

  it('counts a page view for each Turbo visit, not the first load', async () => {
    await renderBody('');
    document.dispatchEvent(new Event('turbo:load'));
    expect(gtag).not.toHaveBeenCalled();
    document.title = 'Garden';
    document.dispatchEvent(new Event('turbo:load'));
    expect(gtag).toHaveBeenCalledWith('event', 'page_view', expect.objectContaining({ page_title: 'Garden', page_location: window.location.href }));
  });

  it('sends the event the server names once, and only valid names', async () => {
    await renderBody('', 'data-controller="analytics" data-analytics-event-value="generate_lead"');
    expect(gtag).toHaveBeenCalledWith('event', 'generate_lead', {});
    expect(document.body.hasAttribute('data-analytics-event-value')).toBe(false);
    gtag.mockClear();
    await renderBody('', 'data-controller="analytics" data-analytics-event-value="bad name!"');
    expect(gtag).not.toHaveBeenCalled();
  });

  it('counts email and phone links and marked elements', async () => {
    await renderBody(`
      <a id="email" href="mailto:someone@example.com">Email me</a>
      <a id="phone" href="tel:5555551212">Call</a>
      <a id="marked" href="#" data-analytics-event="resume_download" data-analytics-label="Résumé"><span id="inside">Get it</span></a>
      <a id="plain" href="/home">Home</a>`);
    (document.getElementById('email') as HTMLElement).click();
    expect(gtag).toHaveBeenLastCalledWith('event', 'email_link_click', { link_text: 'Email me' });
    (document.getElementById('phone') as HTMLElement).click();
    expect(gtag).toHaveBeenLastCalledWith('event', 'phone_link_click', { link_text: 'Call' });
    (document.getElementById('inside') as HTMLElement).click();
    expect(gtag).toHaveBeenLastCalledWith('event', 'resume_download', { label: 'Résumé' });
    gtag.mockClear();
    (document.getElementById('plain') as HTMLElement).click();
    expect(gtag).not.toHaveBeenCalled();
  });

  it('counts a video started once and watched to the end', async () => {
    await renderBody('<video id="tutorial" title="Tutorial" src="/tutorial/jump-start-website-tutorial.mp4"></video>');
    const video = document.getElementById('tutorial') as HTMLVideoElement;
    video.dispatchEvent(new Event('play'));
    video.dispatchEvent(new Event('play'));
    video.dispatchEvent(new Event('ended'));
    const names = gtag.mock.calls.map((call) => call[1]);
    expect(names).toEqual(['video_start', 'video_complete']);
    expect(gtag.mock.calls[0][2]).toEqual(expect.objectContaining({ video_title: 'Tutorial' }));
  });

  it('sends nothing without the Google tag', async () => {
    window.gtag = undefined;
    await renderBody('<a id="email" href="mailto:someone@example.com">Email me</a>');
    expect(() => (document.getElementById('email') as HTMLElement).click()).not.toThrow();
    window.gtag = gtag;
  });
});
