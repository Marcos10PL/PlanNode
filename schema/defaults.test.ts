import { describe, expect, it } from "vitest";
import { htmlContentField } from "./defaults";

describe("htmlContentField", () => {
  const field = htmlContentField(5, 30);

  it("checks the visible text length", () => {
    expect(field.safeParse("<p>abcde</p>").success).toBe(true);
    expect(field.safeParse("<p>abcdef</p>").success).toBe(false);
  });

  it("checks the raw html size separately", () => {
    expect(field.safeParse(`<p>ab</p>${"<b></b>".repeat(10)}`).success).toBe(
      false,
    );
  });
});
