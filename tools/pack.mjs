// Pack the MV3 directory and validate it without an account or network calls.
import "./build-script.mjs";
import fs from "node:fs";
import path from "node:path";
import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import vm from "node:vm";

const spec = JSON.parse(fs.readFileSync("extension/manifest.json","utf8"));
assert.equal(spec.manifest_version, 3);
assert.deepEqual(spec.permissions,["storage"]);
assert.deepEqual(spec.host_permissions,["https://returnyoutubedislikeapi.com/*"]);
assert.deepEqual(spec.background,{service_worker:"ratings-api.js"});
assert(!spec.externally_connectable);
assert.equal(spec.content_scripts.length,1);
const [inject] = spec.content_scripts;
assert.deepEqual(inject.matches,["https://www.youtube.com/*","https://youtube.com/*"]);
assert.equal(inject.all_frames,false);
const files = ["manifest.json",spec.background.service_worker,...inject.js, ...inject.css,"popup.js","popup.css",
  spec.action.default_popup,...Object.values(spec.icons),...Object.values(spec.action.default_icon)];
fs.mkdirSync("dist",{recursive:true});
const temp = fs.mkdtempSync(path.resolve("dist/.pack-"));
const output="dist/Tube2015-Chrome-Opera.zip";
try {
  const zip=path.join(temp,"Tube2015-Chrome-Opera.zip");
  for(const name of files) {
    const bytes=fs.readFileSync(path.join("extension",name));
    if(name.endsWith(".js")) {
      new vm.Script(bytes.toString(),{filename:name});
      const source=bytes.toString();
      assert.doesNotMatch(source,/\b(WebSocket|eval|sendBeacon)\s*\(/);
      if(name===spec.background.service_worker) {
        assert.deepEqual(source.match(/https:\/\/[^"]+/g),["https://returnyoutubedislikeapi.com/votes?videoId="]);
      } else if (name==="content.js") {
        const readWatch='fetch(location.origin+"/watch?v="+state.id,';
        assert.ok(source.includes(readWatch));
        assert.match(source,/credentials:"omit",mode:"same-origin",redirect:"error",referrerPolicy:"no-referrer"/);
        assert.doesNotMatch(source.replace(readWatch,""),/\b(fetch|xmlHttpRequest)\s*\(/i);
      } else assert.doesNotMatch(source,/\b(fetch|xmlHttpRequest)\s*\(/i);
    }
    if(name.endsWith(".css")) assert.doesNotMatch(bytes.toString(),/@import|url\s*\(/i);
    if(name.endsWith(".png")){
      const px=Number(name.match(/-(\d+)\.png$/)[1]);
      assert.equal(bytes.readUInt32BE(16),px);
      assert.equal(bytes.readUInt32BE(20),px);
    }
  }
  execFileSync("zip",["-qX",zip,...files],{cwd:"extension"});
  execFileSync("unzip",["-tq",zip]);
  for (const name of files) assert(fs.readFileSync("extension/"+name).equals(execFileSync("unzip",["-p",zip,name],{maxBuffer: 8*1024*1024})));
  fs.renameSync(zip,output);
  console.log("Verified",output, spec.version,files.length,"files");
} finally {fs.rmSync(temp,{recursive:true,force:true});}
