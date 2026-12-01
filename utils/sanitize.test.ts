import { describe, expect, it } from "vitest";
import { sanitizeHtml } from "./sanitize";

describe("sanitizeHtml", () => {
  it("keeps the allowed formatting tags", () => {
    const html = "<p><strong>b</strong> <em>i</em></p><ul><li>one</li></ul>";
    expect(sanitizeHtml(html)).toBe(html);
  });

  it("removes script tags and their content", () => {
    expect(sanitizeHtml("<p>ok</p><script>alert(1)</script>")).toBe("<p>ok</p>");
  });

  it("removes event handler attributes", () => {
    expect(sanitizeHtml('<p onclick="alert(1)">x</p>')).toBe("<p>x</p>");
  });

  it("drops the href of javascript: links but keeps the text", () => {
    expect(sanitizeHtml('<a href="javascript:alert(1)">x</a>')).toBe(
      "<a>x</a>",
    );
  });

  it("keeps ordinary links", () => {
    const html = '<a href="https://example.com">x</a>';
    expect(sanitizeHtml(html)).toBe(html);
  });

  it("removes images entirely, including their handlers", () => {
    expect(sanitizeHtml("<img src=x onerror=alert(1)>")).toBe("");
  });
});
