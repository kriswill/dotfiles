import { emailName, middleEllipsis } from "../accounts";

it("names an account by its email without the domain", () => {
  expect(emailName("dotfiles-claude@mini.home.lan")).toBe("dotfiles-claude");
  // An agent's address carries its parent's id, which is not part of its name.
  expect(emailName("hermes-mini+0759aebc-1234@cognee.agent")).toBe("hermes-mini");
  expect(emailName("kris+news@example.com")).toBe("kris+news");
  expect(emailName("no-domain")).toBe("no-domain");
  expect(emailName("")).toBeNull();
  expect(emailName(null)).toBeNull();
});

it("shortens from the middle, keeping both ends readable", () => {
  expect(middleEllipsis("dotfiles-claude", 15)).toBe("dotfiles-claude");
  expect(middleEllipsis("coordinator-wowdps", 12)).toBe("coord…wowdps");
  expect(middleEllipsis("coordinator-worker-wowdps", 14)).toHaveLength(14);
  expect(middleEllipsis("coordinator-worker-wowdps", 14)).toBe("coordi…-wowdps");
  expect(middleEllipsis("abc", 2)).toBe("abc");
});
