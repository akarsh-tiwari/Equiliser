import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const safariDir = path.resolve(__dirname, "..");
const repoRoot = path.resolve(safariDir, "..");
const winRequire = createRequire(path.join(repoRoot, "windows", "package.json"));

const esbuild = winRequire("esbuild");
const JavaScriptObfuscator = winRequire("javascript-obfuscator");

const srcDir = path.join(safariDir, "src");
const extDir = path.join(safariDir, "extension");
const studioDir = path.join(safariDir, "studio");

function obfuscateCode(code, { isModule = false, selfDefend = false } = {}) {
  const result = JavaScriptObfuscator.obfuscate(code, {
    compact: true,
    identifierNamesGenerator: "hexadecimal",
    renameGlobals: false,
    controlFlowFlattening: true,
    controlFlowFlatteningThreshold: 0.4,
    deadCodeInjection: true,
    deadCodeInjectionThreshold: 0.15,
    stringArray: true,
    stringArrayEncoding: ["base64"],
    stringArrayRotate: true,
    stringArrayShuffle: true,
    stringArrayThreshold: 0.75,
    selfDefending: selfDefend,
    disableConsoleOutput: true,
    sourceMap: false,
    target: "browser-no-eval",
    ignoreImports: isModule
  });
  return result.getObfuscatedCode();
}

async function bundleAndObfuscate({ entry, outFile, format = "esm", selfDefend = false }) {
  const bundled = await esbuild.build({
    entryPoints: [entry],
    bundle: true,
    format,
    platform: "browser",
    target: ["safari17"],
    minify: true,
    sourcemap: false,
    legalComments: "none",
    drop: ["console", "debugger"],
    write: false
  });
  const minifiedJs = bundled.outputFiles[0].text;
  const obfuscatedJs = obfuscateCode(minifiedJs, { isModule: format === "esm", selfDefend });
  fs.writeFileSync(outFile, obfuscatedJs, "utf8");
  execFileSync(process.execPath, ["--check", outFile], { stdio: "pipe" });
}

async function main() {
  for (const dir of [extDir, studioDir]) {
    for (const f of fs.readdirSync(dir)) {
      if (f.endsWith(".map")) {
        fs.unlinkSync(path.join(dir, f));
      }
    }
  }

  await bundleAndObfuscate({
    entry: path.join(srcDir, "content_dsp.js"),
    outFile: path.join(extDir, "content_dsp.js"),
    format: "iife",
    selfDefend: true
  });

  await bundleAndObfuscate({
    entry: path.join(srcDir, "popup.js"),
    outFile: path.join(extDir, "popup.js"),
    format: "esm",
    selfDefend: false
  });

  await bundleAndObfuscate({
    entry: path.join(srcDir, "background.js"),
    outFile: path.join(extDir, "background.js"),
    format: "esm",
    selfDefend: false
  });

  await bundleAndObfuscate({
    entry: path.join(safariDir, "shared", "dsp_core.mjs"),
    outFile: path.join(extDir, "dsp_core.mjs"),
    format: "esm",
    selfDefend: false
  });

  await bundleAndObfuscate({
    entry: path.join(studioDir, "studio.src.js"),
    outFile: path.join(studioDir, "studio.min.js"),
    format: "iife",
    selfDefend: true
  });

  const cssRaw = fs.readFileSync(path.join(srcDir, "popup.css"), "utf8");
  const cssMin = await esbuild.transform(cssRaw, {
    loader: "css",
    minify: true,
    sourcemap: false,
    legalComments: "none"
  });
  fs.writeFileSync(path.join(extDir, "popup.css"), cssMin.code, "utf8");
  fs.copyFileSync(path.join(srcDir, "popup.html"), path.join(extDir, "popup.html"));

  const mapFiles = [];
  function scanMaps(dir) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) scanMaps(full);
      else if (entry.name.endsWith(".map")) mapFiles.push(full);
    }
  }
  scanMaps(safariDir);
  if (mapFiles.length > 0) {
    throw new Error(`Unexpected source map files generated: ${mapFiles.join(", ")}`);
  }

  console.log(JSON.stringify({
    status: "OK",
    extensionBundles: ["background.js", "content_dsp.js", "popup.js", "dsp_core.mjs", "popup.css", "popup.html"],
    studioBundle: "studio/studio.min.js",
    sourceMaps: 0
  }));
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
