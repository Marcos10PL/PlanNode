import { VALIDATION_MAX, VALIDATION_MAX_HTML } from "@/const";
import { describe, expect, it } from "vitest";
import {
  createTaskCommentSchema,
  createTaskSchema,
  CreateTaskSchema,
  updateTaskSchema,
} from "./task";

const validTask: CreateTaskSchema = {
  title: "Write tests",
  description: "<p>details</p>",
  status: "todo",
  priority: "medium",
  assigneeId: null,
  dueDate: null,
};

const parseTask = (patch: Record<string, unknown>) =>
  createTaskSchema().safeParse({ ...validTask, ...patch });

describe("createTaskSchema", () => {
  it("accepts a valid task", () => {
    expect(parseTask({}).success).toBe(true);
  });

  it("trims the title and rejects a blank one", () => {
    const trimmed = parseTask({ title: "  hello  " });
    expect(trimmed.success && trimmed.data.title).toBe("hello");
    expect(parseTask({ title: "   " }).success).toBe(false);
  });

  it("enforces the title length limit", () => {
    expect(
      parseTask({ title: "a".repeat(VALIDATION_MAX.TASK_TITLE) }).success,
    ).toBe(true);
    expect(
      parseTask({ title: "a".repeat(VALIDATION_MAX.TASK_TITLE + 1) }).success,
    ).toBe(false);
  });

  it("limits the description by visible text, not by markup", () => {
    const atLimit = `<p><strong>${"a".repeat(VALIDATION_MAX.TASK_DESCRIPTION)}</strong></p>`;
    const overLimit = `<p>${"a".repeat(VALIDATION_MAX.TASK_DESCRIPTION + 1)}</p>`;

    expect(parseTask({ description: atLimit }).success).toBe(true);
    expect(parseTask({ description: overLimit }).success).toBe(false);
  });

  it("caps the stored html size", () => {
    const tooMuchMarkup = "<b></b>".repeat(
      Math.ceil(VALIDATION_MAX_HTML.TASK_DESCRIPTION / 7) + 1,
    );
    expect(parseTask({ description: tooMuchMarkup }).success).toBe(false);
  });
});

describe("updateTaskSchema", () => {
  it("accepts a partial update but still validates what is present", () => {
    expect(updateTaskSchema().safeParse({ status: "done" }).success).toBe(true);
    expect(updateTaskSchema().safeParse({ title: "" }).success).toBe(false);
  });
});

describe("createTaskCommentSchema", () => {
  const parse = (content: string) =>
    createTaskCommentSchema().safeParse({ content }).success;

  it("rejects comments with no text", () => {
    expect(parse("<p></p>")).toBe(false);
    expect(parse("<p>   </p>")).toBe(false);
  });

  it("enforces the text length limit", () => {
    expect(parse(`<p>${"a".repeat(VALIDATION_MAX.TASK_COMMENT)}</p>`)).toBe(
      true,
    );
    expect(parse(`<p>${"a".repeat(VALIDATION_MAX.TASK_COMMENT + 1)}</p>`)).toBe(
      false,
    );
  });

  it("caps the stored html size", () => {
    const tooMuchMarkup = `<p>x</p>${"<b></b>".repeat(
      Math.ceil(VALIDATION_MAX_HTML.TASK_COMMENT / 7) + 1,
    )}`;
    expect(parse(tooMuchMarkup)).toBe(false);
  });
});
