import { describe, it, expect, beforeEach, afterEach, vi } from "vitest";
import { handleVideoImageTag } from "../../app/javascript/components/imageProcessingUtilities.jsx";

// The media files the fake API knows, by name.
const mediaFiles = {
  "Fear to Faith - Video": { name: "Fear to Faith - Video", caption: "<p>Fear to Faith</p>", mime_type: "video/mp4", image_url: "/rails/active_storage/blobs/redirect/one/fear.mp4" },
  "Rescue Me - Video": { name: "Rescue Me - Video", caption: "", mime_type: "video/mp4", image_url: "/rails/active_storage/blobs/redirect/two/rescue.mp4" },
  "Liner Notes": { name: "Liner Notes", caption: "", mime_type: "application/pdf", image_url: "/rails/active_storage/blobs/redirect/three/notes.pdf" },
};

class FakeRequest {
  open(method, url) { this.url = url; }
  send() {
    const name = decodeURIComponent(this.url.split("q[name_eq]=")[1]);
    this.status = 200;
    this.responseText = JSON.stringify(mediaFiles[name] ? [mediaFiles[name]] : []);
  }
}

function linksIn(html) {
  const container = document.createElement("div");
  container.innerHTML = html;
  return Array.from(container.querySelectorAll("a"));
}

describe("VideoImage tags in text", () => {
  beforeEach(() => vi.stubGlobal("XMLHttpRequest", FakeRequest));
  afterEach(() => vi.unstubAllGlobals());

  it("turns every tag in the text into a link", () => {
    const html = handleVideoImageTag(
      '<ol><li>VideoImage:"Fear to Faith - Video"</li><li>VideoImage:&quot;Rescue Me - Video&quot;</li><li>VideoImage:"Liner Notes"</li></ol>'
    );
    const links = linksIn(html);

    expect(html).not.toContain("VideoImage");
    expect(links.map(link => link.textContent)).toEqual(["Fear to Faith", "Rescue Me - Video", "Liner Notes"]);
    // The link goes to the file itself (never "#", which jumped to the top of
    // the page), and names its type for the player.
    expect(links[0].getAttribute("href")).toBe("/rails/active_storage/blobs/redirect/one/fear.mp4");
    expect(links[0].dataset.mediaPlayer).toBe("video/mp4");
    expect(links[0].getAttribute("onclick")).toBe(null);
    expect(links[2].dataset.mediaPlayer).toBe("application/pdf");
  });

  it("uses the words after | as the link text", () => {
    const links = linksIn(handleVideoImageTag('<p>VideoImage:"Rescue Me - Video|Rescue Me &amp; Friends"</p>'));

    expect(links.map(link => link.textContent)).toEqual(["Rescue Me & Friends"]);
  });

  it("shows the words without a link when the file is not in Media", () => {
    const html = handleVideoImageTag('<p>VideoImage:"Do You Know Him"</p><p>VideoImage:"Gone|Gone song"</p>');

    expect(linksIn(html)).toEqual([]);
    expect(html).toBe("<p>Do You Know Him</p><p>Gone song</p>");
  });

  it("reads a tag whose name was saved with styling inside the quotes", () => {
    const html = handleVideoImageTag(
      '<p>VideoImage:"<span style="color: rgb(29, 36, 51);">Fear to Faith - Video</span>"</p>' +
      '<p>VideoImage:&quot;<span style="color: rgb(29, 36, 51);">Gone</span>&quot;</p>'
    );
    const links = linksIn(html);

    expect(html).not.toContain("color:");
    expect(links.map(link => link.textContent)).toEqual(["Fear to Faith"]);
    expect(html).toContain("<p>Gone</p>");
  });

  it("leaves text without tags as it is", () => {
    expect(handleVideoImageTag("<p>No videos here</p>")).toBe("<p>No videos here</p>");
    expect(handleVideoImageTag(null)).toBe(null);
  });
});
