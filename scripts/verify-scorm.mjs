import JSZip from "jszip";
import vm from "node:vm";
import { buildScorm12Package } from "../lib/publish-export.ts";

const cards = [
  { id: "text-1", type: "text", title: "Text", body: "Body" },
  { id: "image-1", type: "image", title: "Image", image: "data:image/png;base64,iVBORw0KGgo=", mobileAppearance: { background: "#17241e", alignment: "center", spacing: "compact", radius: "none" } },
  { id: "video-1", type: "video", title: "Video", videoProvider: "upload", videoData: "data:video/mp4;base64,AAAA", mediaName: "clip.mp4" },
  { id: "audio-1", type: "audio", title: "Audio", body: "Transcript", audioSource: "upload", audioData: "data:audio/mpeg;base64,SUQz" },
  { id: "quiz-1", type: "quiz", title: "Quiz", question: "Question", choices: ["A", "B", "C"], correctChoice: 1, desktopAppearance: { alignment: "right", spacing: "spacious", radius: "soft" } },
  { id: "poll-1", type: "poll", title: "Poll", question: "Poll?", choices: ["One", "Two"] },
  { id: "done-1", type: "completion", title: "Done", body: "Complete" },
];

const blob = await buildScorm12Package("Verification course", cards);
const zip = await JSZip.loadAsync(await blob.arrayBuffer());
const required = ["imsmanifest.xml", "index.html", "course.json", "assets/image-1-image.png", "assets/video-1-video.mp4", "assets/audio-1-audio.mp3"];
for (const path of required) if (!zip.file(path)) throw new Error(`Missing SCORM file: ${path}`);
const manifest = await zip.file("imsmanifest.xml").async("string");
if (!manifest.includes('adlcp:scormtype="sco"') || !manifest.includes('href="index.html"') || !manifest.includes("<adlcp:masteryscore>70</adlcp:masteryscore>")) throw new Error("Invalid SCORM launch resource");
const course = JSON.parse(await zip.file("course.json").async("string"));
for (const type of ["text","image","video","audio","quiz","poll","completion"]) if (!course.cards.some(card => card.type === type)) throw new Error(`Missing card type: ${type}`);
const html = await zip.file("index.html").async("string");
if (!html.includes("EMBEDDED_COURSE") || !html.includes("LMSInitialize") || !html.includes("cmi.interactions")) throw new Error("SCORM runtime is incomplete");
const script = html.match(/<script>([\s\S]*)<\/script>/)?.[1];
if (!script) throw new Error("Missing SCORM runtime script");
try {
  new Function(script);
} catch (error) {
  console.error(script.split(/\r?\n/).map((line, index) => `${index + 1}: ${line}`).join("\n"));
  throw error;
}

function assert(condition, message) {
  if (!condition) throw new Error(message);
}

function findElement(root, selector) {
  if (!root) return null;
  const matches = selector.startsWith(".")
    ? root.className.split(/\s+/).includes(selector.slice(1))
    : root.tagName.toLowerCase() === selector.toLowerCase();
  if (matches) return root;
  for (const child of root.children) {
    const match = findElement(child, selector);
    if (match) return match;
  }
  return null;
}

class MockElement {
  constructor(tagName, id = "") {
    this.tagName = tagName.toUpperCase();
    this.id = id;
    this.children = [];
    this.className = "";
    this.style = {};
    this.textContent = "";
    this.disabled = false;
  }
  append(...children) { this.children.push(...children); }
  replaceChildren(...children) { this.children = [...children]; }
  querySelector(selector) { return findElement(this, selector); }
}

function runRuntime(values = {}, innerWidth = 1024) {
  const calls = [];
  const events = {};
  const elements = Object.fromEntries(["card", "counter", "bar", "prev", "next"].map(id => [id, new MockElement(id === "card" ? "article" : "div", id)]));
  const shell = new MockElement("main");
  shell.className = "shell";
  const api = {
    LMSInitialize(value) { calls.push(["LMSInitialize", value]); return "true"; },
    LMSGetValue(key) { calls.push(["LMSGetValue", key]); return values[key] ?? ""; },
    LMSSetValue(key, value) { calls.push(["LMSSetValue", key, value]); values[key] = String(value); return "true"; },
    LMSCommit(value) { calls.push(["LMSCommit", value]); return "true"; },
    LMSFinish(value) { calls.push(["LMSFinish", value]); return "true"; },
  };
  const document = {
    createElement(tagName) { return new MockElement(tagName); },
    getElementById(id) { return elements[id] ?? null; },
    querySelector(selector) { return selector === ".shell" ? shell : null; },
  };
  const window = { API: api, opener: null };
  window.parent = window;
  const context = {
    window,
    document,
    location: { search: "", href: "https://lms.example.test/course/index.html" },
    URL,
    URLSearchParams,
    innerWidth,
    addEventListener(type, listener) { events[type] = listener; },
    fetch() { return Promise.resolve({ ok: true }); },
    console,
  };
  vm.runInNewContext(script, context);
  return { calls, context, elements, events, shell, values };
}

const first = runRuntime({ "cmi.core.lesson_status": "not attempted" }, 375);
assert(first.calls.some(call => call[0] === "LMSInitialize"), "SCORM did not initialize");
assert(findElement(first.elements.card, "h1")?.textContent === "Text", "Text card did not render");
first.elements.next.onclick();
assert(findElement(first.elements.card, "img")?.src === "assets/image-1-image.png", "Packaged image did not render");
assert(first.elements.card.className.includes("align-center"), "Mobile appearance settings were not applied");
assert(first.elements.card.style.background === "#17241e", "Mobile background setting was not applied");
first.elements.next.onclick();
assert(findElement(first.elements.card, "video")?.src === "assets/video-1-video.mp4", "Packaged video did not render");
first.elements.next.onclick();
assert(findElement(first.elements.card, "audio")?.src === "assets/audio-1-audio.mp3", "Packaged audio did not render");
assert(findElement(first.elements.card, ".transcript")?.textContent === "Transcript", "Audio transcript did not render");
first.elements.next.onclick();
const quizChoices = findElement(first.elements.card, ".choices");
assert(quizChoices?.children.length === 3, "Quiz choices did not render");
quizChoices.children[1].onclick();
assert(first.values["cmi.core.score.raw"] === "100", "Quiz score was not reported");
assert(first.values["cmi.interactions.0.result"] === "correct", "Quiz interaction was not reported");
first.events.pagehide();
assert(first.values["cmi.core.exit"] === "suspend", "Incomplete SCORM session was not suspended");
assert(first.values["cmi.core.lesson_location"] === "4", "SCORM location was not saved");
assert(first.calls.some(call => call[0] === "LMSFinish"), "SCORM session did not finish");

const resumed = runRuntime(first.values, 1024);
assert(findElement(resumed.elements.card, "h1")?.textContent === "Quiz", "SCORM did not resume at the saved card");
assert(resumed.elements.card.className.includes("align-right"), "Browser appearance settings were not applied");
assert(resumed.shell.style.borderRadius === "12px", "Browser radius setting was not applied");
assert(findElement(resumed.elements.card, ".choices")?.children[1].className === "selected", "Saved quiz answer was not restored");
resumed.elements.next.onclick();
const pollChoices = findElement(resumed.elements.card, ".choices");
assert(pollChoices?.children.length === 2, "Poll choices did not render");
pollChoices.children[0].onclick();
assert(resumed.values["cmi.interactions.1.result"] === "neutral", "Poll interaction was not reported");
resumed.elements.next.onclick();
const completion = findElement(resumed.elements.card, ".complete");
assert(completion && !completion.disabled, "Completion action did not render");
completion.onclick();
assert(resumed.values["cmi.core.lesson_status"] === "passed", "Passing completion status was not reported");
assert(resumed.values["cmi.core.exit"] === "", "Completed SCORM session remained suspended");
assert(findElement(resumed.elements.card, ".complete")?.disabled === true, "Completed state was not reflected in the player");
resumed.events.pagehide();
assert(resumed.calls.some(call => call[0] === "LMSFinish"), "Resumed SCORM session did not finish");

let missingMediaError = "";
try {
  await buildScorm12Package("Broken upload", [{ id: "missing-video", type: "video", title: "Missing video", videoProvider: "upload" }]);
} catch (error) {
  missingMediaError = error instanceof Error ? error.message : String(error);
}
assert(missingMediaError.includes("Re-upload the video"), "Missing uploaded media was silently omitted");
console.log(`SCORM verified: ${Object.keys(zip.files).length} files, all card types present.`);
