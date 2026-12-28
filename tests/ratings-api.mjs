// Run with node tests/ratings-api.mjs. All transports and the clock are local.
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import vm from "node:vm";

const source = readFileSync(new URL("../extension/ratings-api.js", import.meta.url), "utf8");
const base = "https://returnyoutubedislikeapi.com/votes?videoId=";
const id = "aZ_0-123456", other = "yT_0-654321";
const totals = {likes: 10001, dislikes: 217};
const video = {id, ...totals, viewCount: 40000, deleted: false};

function fixture(transport, worker) {
  const calls = [];
  let now = 0, listener;
  const response = {status: 200, body: video};
  async function request(via, options) {
    calls.push({via, ...options});
    const {status, body, error} = response;
    if (error) throw error;
    const responseText = typeof body === "string" ? body : JSON.stringify(body);
    return {status, responseText, json: async () => JSON.parse(responseText)};
  }
  const env = {
    Date: {now: () => now}, AbortSignal,
    fetch: (url, options) => request("fetch", {url, ...options})
  };
  if (worker) {
    env[worker] = {runtime: {id: "extension-id", onMessage: {
      addListener(fn) { assert.equal(listener, undefined); listener = fn; }
    }}};
  } else {
    env.document = {};
    env.window = env;
    if (transport === "GM") env.GM = {xmlHttpRequest: options => request("GM", options)};
    if (transport === "native") env.webkit = {messageHandlers: {
      tube2015Votes: {postMessage: videoId => request("native", {videoId})}
    }};
  }
  const load = vm.runInNewContext(source + "\ntube2015LoadVotes", env, {filename: "ratings-api.js"});
  // Check *after* load resolves. Exceptions in a transport intentionally yield null.
  function checkCalls(...ids) {
    assert.equal(calls.length, ids.length);
    calls.forEach((call, i) => {
      assert.equal(call.via, transport);
      if (transport === "native") {
        assert.deepEqual(call, {via: "native", videoId: ids[i]});
        return;
      }
      assert.equal(call.url, base + ids[i]);
      assert.equal(call.method ?? "GET", "GET");
      for (const field of ["body", "data", "headers", "cookie", "user", "password"])
        assert.equal(call[field], undefined, field);
      if (transport === "GM") {
        assert.equal(call.anonymous, true);
        assert.ok(call.timeout > 0);
      } else {
        assert.equal(call.credentials, "omit");
        assert.equal(call.referrerPolicy, "no-referrer");
        assert.equal(call.redirect, "error");
        assert.ok(call.signal instanceof AbortSignal);
      }
    });
  }
  return {response, listener, checkCalls, advance(ms) { now += ms; },
    load: async value => structuredClone(await load(value))};
}

for (const via of ["fetch", "GM", "native"]) {
  const f = fixture(via);
  for (const bad of ["", "short", id + "x", "1234567890&", "1234567890/", null, 12345678901, [id]])
    assert.equal(await f.load(bad), null);
  f.checkCalls();
  assert.deepEqual(await Promise.all([f.load(id), f.load(id)]), [totals, totals]);
  f.advance(299999);
  assert.deepEqual(await f.load(id), totals);
  f.checkCalls(id);
  f.advance(1);
  f.response.body = {...video, likes: 0, dislikes: 0};
  assert.deepEqual(await f.load(id), {likes: 0, dislikes: 0});
  f.checkCalls(id, id);

  for (const badResponse of [
    {body: {...video, id: other}}, {body: {...video, deleted: true}},
    {body: {...video, likesDisabled: true}}, {body: {...video, likes: -1}},
    {body: {...video, dislikes: 2.5}}, {body: {...video, likes: "123"}},
    {body: {...video, dislikes: Number.MAX_SAFE_INTEGER + 1}},
    {body: {id, likes: 5}}, {body: null}, {body: "<not JSON>"},
    {status: 404}, {status: 500}, {error: new Error("offline")}
  ]) {
    const bad = fixture(via);
    Object.assign(bad.response, badResponse);
    assert.equal(await bad.load(id), null);
    bad.advance(29999);
    assert.equal(await bad.load(id), null);
    bad.checkCalls(id);
    bad.advance(1);
    Object.assign(bad.response, {status: 200, body: video, error: null});
    assert.deepEqual(await bad.load(id), totals);
    bad.checkCalls(id, id);
  }

  const limited = fixture(via);
  limited.response.status = 429;
  assert.equal(await limited.load(id), null);
  Object.assign(limited.response, {status: 200, body: {...video, id: other}});
  limited.advance(119999);
  assert.equal(await limited.load(other), null);
  limited.checkCalls(id);
  limited.advance(1);
  assert.deepEqual(await limited.load(other), totals);
  limited.checkCalls(id, other);
  console.log(via, "passed · GET only, deduplication, expiry, validation, zeroes, offline, backoff");
}

for (const worker of ["chrome", "browser"]) {
  const {listener, checkCalls} = fixture("fetch", worker);
  const message = {type: "tube2015.votes", videoId: id};
  const sender = {id: "extension-id", frameId: 0, url: "https://www.youtube.com/watch?v=" + id};
  for (const invalid of [
    {id: "another-extension"}, {frameId: 1}, {url: undefined},
    {url: "http://youtube.com/"}, {url: "https://youtube.com.example.org/"},
    {url: "https://youtube.com@example.org/"}, {url: "https://music.youtube.com/"}
  ]) assert.equal(listener(message, {...sender, ...invalid}, assert.fail), false);
  for (const invalid of [null, {}, {...message, type: "vote"}])
    assert.equal(listener(invalid, sender, assert.fail), false);
  const send = (msg, src) => new Promise(resolve => {
    assert.equal(listener(msg, src, resolve), true);
  });
  assert.equal(await send({...message, videoId: "bad&id=1"}, sender), null);
  checkCalls();
  // A caller cannot substitute its own request or cast a vote.
  const extra = {url: "https://example.org/", method: "POST", body: "vote=1"};
  assert.deepEqual(structuredClone(await send({...message, ...extra}, sender)), totals);
  assert.deepEqual(structuredClone(await send(message, {...sender, url: "https://youtube.com/"})), totals);
  checkCalls(id);
  console.log(worker, "passed · sender, top frame, origin, message, fixed endpoint");
}
