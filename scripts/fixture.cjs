// Run the actual shipped modules against an offline fixture in a fresh directory.
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const cp = require("node:child_process");
const read = (file) => fs.readFileSync(file, "utf8").replaceAll("\r", "");
function fixture(content, dump = false, sourceRoot = "src") {
  const temp = fs.realpathSync(os.tmpdir());
  const workspace = fs.mkdtempSync(path.join(temp, "midnight-test-"));
  try {
    fs.cpSync(sourceRoot, path.join(workspace, "src"), { recursive: true });
    if (content.includes('requireFile("./tests/activation")')) {
      fs.mkdirSync(path.join(workspace, "tests"));
      fs.copyFileSync("tests/activation.luau", path.join(workspace,"tests/activation.luau"));
    }
    fs.writeFileSync(path.join(workspace, "fixture.luau"), content);
    let exe = process.argv.slice(2).find((arg) => !arg.startsWith("--")) || process.env.LUAU || "luau";
    if (fs.existsSync(exe)) exe = path.resolve(exe);
    const run = cp.spawnSync(exe, ["fixture.luau"], {
      cwd: workspace,
      maxBuffer: 256 * 1024 * 1024,
      encoding: "utf8",
      windowsHide: true,
    });
    if (run.error) throw run.error;
    if (dump) {
      fs.mkdirSync("tools", { recursive: true });
      fs.writeFileSync("tools/frames.tsv", run.stdout);
    }
    console.log(
      run.stdout
        .split("\n")
        .filter((line) => line.startsWith("PASS") || line.startsWith("WARN"))
        .join("\n"),
    );
    if (run.stderr) console.error(run.stderr);
    if (run.status && dump) console.error(run.stdout.slice(-620));
    process.exitCode = run.status ?? 1;
    return run.stdout;
  } finally {
    const target = fs.realpathSync(workspace);
    if (path.dirname(target) === temp && path.basename(target).startsWith("midnight-test-")) {
      fs.rmSync(target, { recursive: true, force: true, maxRetries: 2 });
    }
  }
}
module.exports = { fixture, read };
