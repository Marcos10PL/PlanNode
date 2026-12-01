import { describe, expect, it } from "vitest";
import { inviteMemberSchema, updateMemberRoleSchema } from "./workspace";

// the owner role is only ever set by the database, never through these forms
describe("roles that can be assigned", () => {
  it("allows inviting an admin, member or guest", () => {
    for (const role of ["admin", "member", "guest"]) {
      expect(
        inviteMemberSchema().safeParse({ email: "ann@example.com", role })
          .success,
      ).toBe(true);
    }
  });

  it("never allows inviting an owner", () => {
    expect(
      inviteMemberSchema().safeParse({
        email: "ann@example.com",
        role: "owner",
      }).success,
    ).toBe(false);
  });

  it("never allows promoting a member to owner", () => {
    expect(updateMemberRoleSchema().safeParse({ role: "owner" }).success).toBe(
      false,
    );
  });
});
