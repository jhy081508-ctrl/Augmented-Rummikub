// node scripts/server.cjs [luau-executable]
const { fixture, read } = require("./fixture.cjs");
const src = process.env.UI_SOURCE || "src";
const program = read("tests/server.luau")
  .replace(/-- INSERT DRESSING\s+return nil/, () => read(src + "/server/Dressing.luau"))
  .replace("-- INSERT SERVER", () => read(src + "/server/Main.server.luau"));
fixture(program, false, src);
