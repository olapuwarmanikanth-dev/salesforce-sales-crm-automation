import { reduceErrors } from "c/ldsUtils";

describe("reduceErrors", () => {
  it("reads Apex, UI API and JS error shapes", () => {
    expect(reduceErrors({ body: { message: "Apex said no" } })).toEqual([
      "Apex said no"
    ]);
    expect(
      reduceErrors({ body: [{ message: "a" }, { message: "b" }] })
    ).toEqual(["a", "b"]);
    expect(reduceErrors(new Error("js error"))).toEqual(["js error"]);
    expect(reduceErrors([{ statusText: "Bad Request" }, null])).toEqual([
      "Bad Request"
    ]);
    expect(reduceErrors({})).toEqual(["Unknown error"]);
  });
});
