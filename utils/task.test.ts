import { TASK_STATUSES, TASK_URGENCY_BUCKETS } from "@/const";
import { TaskStatus } from "@/types/entities";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import {
  getNextStatus,
  getProjectProgress,
  getTaskUrgencyBucket,
  isTaskOverdue,
} from "./task";

// 2026-12-01 12:00 local time
const NOW = new Date(2026, 11, 1, 12, 0, 0);

beforeEach(() => {
  vi.useFakeTimers();
  vi.setSystemTime(NOW);
});

afterEach(() => {
  vi.useRealTimers();
});

describe("getNextStatus", () => {
  it("moves along the board order", () => {
    expect(getNextStatus(TASK_STATUSES.TODO)).toBe(TASK_STATUSES.IN_PROGRESS);
    expect(getNextStatus(TASK_STATUSES.IN_TESTS)).toBe(TASK_STATUSES.DONE);
  });

  it("wraps around after the last status", () => {
    expect(getNextStatus(TASK_STATUSES.CANCELLED)).toBe(TASK_STATUSES.TODO);
  });

  it("skips hidden (collapsed) statuses", () => {
    const hidden = new Set<TaskStatus>([TASK_STATUSES.IN_PROGRESS]);
    expect(getNextStatus(TASK_STATUSES.TODO, hidden)).toBe(
      TASK_STATUSES.IN_REVIEW,
    );
  });

  it("returns the current status when every other one is hidden", () => {
    const hidden = new Set<TaskStatus>(
      Object.values(TASK_STATUSES).filter(s => s !== TASK_STATUSES.TODO),
    );
    expect(getNextStatus(TASK_STATUSES.TODO, hidden)).toBe(TASK_STATUSES.TODO);
  });
});

describe("isTaskOverdue", () => {
  it("is false without a due date", () => {
    expect(isTaskOverdue({ dueDate: null, status: TASK_STATUSES.TODO })).toBe(
      false,
    );
  });

  it("is true for a past day", () => {
    expect(
      isTaskOverdue({ dueDate: "2026-11-30", status: TASK_STATUSES.TODO }),
    ).toBe(true);
  });

  it("stays false for the whole of the due day", () => {
    expect(
      isTaskOverdue({ dueDate: "2026-12-01", status: TASK_STATUSES.TODO }),
    ).toBe(false);
  });

  it("is false for a future day", () => {
    expect(
      isTaskOverdue({ dueDate: "2026-12-02", status: TASK_STATUSES.TODO }),
    ).toBe(false);
  });

  it("is false for done and cancelled tasks even when past due", () => {
    expect(
      isTaskOverdue({ dueDate: "2026-11-01", status: TASK_STATUSES.DONE }),
    ).toBe(false);
    expect(
      isTaskOverdue({ dueDate: "2026-11-01", status: TASK_STATUSES.CANCELLED }),
    ).toBe(false);
  });
});

describe("getTaskUrgencyBucket", () => {
  it("puts tasks without a due date in 'later'", () => {
    expect(getTaskUrgencyBucket(null)).toBe(TASK_URGENCY_BUCKETS.LATER);
  });

  it.each([
    ["2026-11-30", TASK_URGENCY_BUCKETS.OVERDUE],
    ["2026-12-01", TASK_URGENCY_BUCKETS.TODAY],
    ["2026-12-02", TASK_URGENCY_BUCKETS.THIS_WEEK],
    ["2026-12-08", TASK_URGENCY_BUCKETS.THIS_WEEK],
    ["2026-12-09", TASK_URGENCY_BUCKETS.LATER],
  ])("buckets %s as %s", (dueDate, expected) => {
    expect(getTaskUrgencyBucket(dueDate)).toBe(expected);
  });
});

describe("getProjectProgress", () => {
  it("returns a rounded percentage of done tasks", () => {
    expect(getProjectProgress(10, 5, 0)).toBe(50);
    expect(getProjectProgress(3, 1, 0)).toBe(33);
    expect(getProjectProgress(3, 2, 0)).toBe(67);
  });

  it("ignores cancelled tasks", () => {
    expect(getProjectProgress(10, 4, 2)).toBe(50);
  });

  it("returns 0 when there is nothing to count", () => {
    expect(getProjectProgress(0, 0, 0)).toBe(0);
    expect(getProjectProgress(5, 0, 5)).toBe(0);
  });

  it("returns 100 when everything is done", () => {
    expect(getProjectProgress(4, 4, 0)).toBe(100);
  });
});
