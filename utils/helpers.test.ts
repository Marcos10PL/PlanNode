import { afterEach, describe, expect, it, vi } from "vitest";
import {
  generateExpirationDate,
  getHtmlTextLength,
  isHtmlContentEmpty,
  isInternalPath,
  parseCookieValue,
} from "./helpers";

afterEach(() => {
  vi.useRealTimers();
});

describe("generateExpirationDate", () => {
  it("returns an ISO date the given number of days ahead", () => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date(2026, 11, 1, 12, 0, 0));

    expect(generateExpirationDate(7)).toBe(
      new Date(2026, 11, 8, 12, 0, 0).toISOString(),
    );
  });
});

describe("parseCookieValue", () => {
  it("parses valid JSON", () => {
    expect(parseCookieValue<string[]>('["todo","done"]', [])).toEqual([
      "todo",
      "done",
    ]);
  });

  it("returns the fallback for a missing value", () => {
    expect(parseCookieValue(undefined, "x")).toBe("x");
  });

  it("returns the fallback for malformed JSON", () => {
    expect(parseCookieValue("{not json", "fallback")).toBe("fallback");
  });
});

describe("html helpers", () => {
  it("treats markup without text as empty", () => {
    expect(isHtmlContentEmpty("<p></p>")).toBe(true);
    expect(isHtmlContentEmpty("<p>  </p><br>")).toBe(true);
    expect(isHtmlContentEmpty("<p>text</p>")).toBe(false);
  });

  it("counts only text, not tags", () => {
    expect(getHtmlTextLength("<p><strong>ab</strong>c</p>")).toBe(3);
  });
});

describe("isInternalPath", () => {
  it("accepts app-internal paths", () => {
    expect(isInternalPath("/app/projects")).toBe(true);
  });

  it("rejects external, protocol-relative and backslash urls", () => {
    expect(isInternalPath("https://evil.test")).toBe(false);
    expect(isInternalPath("//evil.test")).toBe(false);
    expect(isInternalPath("/" + String.fromCharCode(92) + "evil.test")).toBe(
      false,
    );
  });
});
