import React from 'react';
import { afterEach, describe, expect, it } from 'vitest';
import { cleanup, render, screen } from '@testing-library/react';
import RenderSingleImage from '../../app/javascript/components/RenderSingleImage';
afterEach(cleanup);

const pdfUrl = '/rails/active_storage/blobs/redirect/abc123/short-notes.pdf';

describe('A column whose media is a PDF', () => {
  it('shows the PDF in an inline viewer, with a link to open it', () => {
    const { container } = render(
      <RenderSingleImage image={pdfUrl} link={pdfUrl} options={{ image_caption: '<p>Club newsletter</p>' }} />
    );
    const viewer = container.querySelector('.pdf-viewer iframe');
    expect(viewer).not.toBeNull();
    expect(viewer.getAttribute('src')).toBe(pdfUrl);
    expect(viewer.getAttribute('title')).toBe('Club newsletter');
    expect(screen.getByRole('link', { name: 'Open the PDF in a new tab' }).getAttribute('href')).toBe(pdfUrl);
    expect(container.querySelector('img')).toBeNull();
  });

  it('does not wrap the viewer in the column link', () => {
    const { container } = render(<RenderSingleImage image={pdfUrl} link="/somewhere" />);
    expect(container.querySelector('a iframe')).toBeNull();
    expect(container.querySelector('.pdf-viewer')).not.toBeNull();
  });

  it('still shows a picture as a picture', () => {
    const { container } = render(<RenderSingleImage image="/files/garden.jpg" />);
    expect(container.querySelector('img')).not.toBeNull();
    expect(container.querySelector('iframe')).toBeNull();
  });
});
