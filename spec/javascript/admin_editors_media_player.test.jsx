import { describe, it, expect, beforeAll, beforeEach } from "vitest";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

// utilities.js is a plain script on every page. Clicking a video link made
// from a VideoImage tag opens the player over the page, and adds the player
// first on a screen that has none (the column editor's preview).
describe("Video links and the media player", () => {
  beforeAll(() => {
    const source = readFileSync(resolve(__dirname, "../../app/assets/javascripts/views/shared/utilities.js"), "utf8");
    // Run it as the browser does, so its functions are globals.
    window.eval(source);
  });

  beforeEach(() => {
    document.body.innerHTML = '<p><a href="/files/little-child.mp4" data-media-player="video/mp4" target="_blank" rel="noopener">Little Child</a></p>';
  });

  function click(element) {
    const event = new MouseEvent("click", { bubbles: true, cancelable: true, button: 0 });
    element.dispatchEvent(event);
    return event;
  }

  it("opens the player instead of following the link, adding the player when the page has none", () => {
    expect(document.getElementById("videoPlayer")).toBe(null);

    const event = click(document.querySelector("a"));

    expect(event.defaultPrevented).toBe(true);
    const videoPlayer = document.getElementById("videoPlayer");
    expect(videoPlayer.style.display).toBe("block");
    expect(document.getElementById("videoElement").getAttribute("src")).toBe("/files/little-child.mp4");
  });

  it("shows a PDF in the viewer", () => {
    document.body.innerHTML = '<a href="/files/notes.pdf" data-media-player="application/pdf">Notes</a>';

    click(document.querySelector("a"));

    expect(document.getElementById("pdfElement").getAttribute("src")).toBe("/files/notes.pdf");
    expect(document.getElementById("videoElement").style.display).toBe("none");
  });

  it("leaves other links alone", () => {
    document.body.innerHTML = '<a href="/about">About</a>';

    expect(click(document.querySelector("a")).defaultPrevented).toBe(false);
  });
});
