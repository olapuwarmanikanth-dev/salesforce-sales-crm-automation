// Checks that every metadata XML file is well-formed and that flows/metadata use the project API version.
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";
import { XMLValidator } from "fast-xml-parser";

const apiVersion = JSON.parse(
  readFileSync("sfdx-project.json", "utf8")
).sourceApiVersion;
const roots = JSON.parse(
  readFileSync("sfdx-project.json", "utf8")
).packageDirectories.map((p) => p.path);
const walk = (dir) =>
  readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? walk(path) : [path];
  });

let failed = 0;
const files = roots.flatMap(walk).filter((f) => f.endsWith(".xml"));
for (const file of files) {
  const text = readFileSync(file, "utf8");
  const result = XMLValidator.validate(text);
  if (result !== true) {
    failed++;
    console.error(`${file}: ${result.err.msg} (line ${result.err.line})`);
    continue;
  }
  const version = text.match(/<apiVersion>([\d.]+)<\/apiVersion>/);
  if (version && version[1] !== apiVersion) {
    failed++;
    console.error(
      `${file}: apiVersion ${version[1]} differs from sourceApiVersion ${apiVersion}`
    );
  }
}
console.log(`Metadata XML: ${files.length - failed}/${files.length} files OK`);
process.exit(failed ? 1 : 0);
