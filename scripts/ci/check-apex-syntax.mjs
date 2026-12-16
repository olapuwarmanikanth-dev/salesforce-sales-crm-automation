// Offline syntax check for Apex classes, triggers and anonymous scripts.
// This catches parse errors only; type checking and compilation need an org (see README).
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, extname } from "node:path";
import {
  ApexParserFactory,
  ApexErrorListener
} from "@apexdevtools/apex-parser";

class Collect extends ApexErrorListener {
  errors = [];
  apexSyntaxError(line, column, msg) {
    this.errors.push(`${line}:${column} ${msg}`);
  }
}

const walk = (dir) =>
  readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (name === "node_modules" || name.startsWith(".")) return [];
    return statSync(path).isDirectory() ? walk(path) : [path];
  });

const files = [...walk("force-app"), ...walk("scripts")].filter((f) =>
  [".cls", ".trigger", ".apex"].includes(extname(f))
);
let failed = 0;
for (const file of files) {
  const listener = new Collect();
  const { parser } = ApexParserFactory.createLexerAndParser(
    readFileSync(file, "utf8"),
    listener
  );
  const ext = extname(file);
  if (ext === ".cls") parser.compilationUnit();
  else if (ext === ".trigger") parser.triggerUnit();
  else parser.anonymousUnit();
  if (listener.errors.length) {
    failed++;
    console.error(`${file}\n  ${listener.errors.join("\n  ")}`);
  }
}
console.log(
  `Apex syntax: ${files.length - failed}/${files.length} files parsed cleanly`
);
process.exit(failed ? 1 : 0);
