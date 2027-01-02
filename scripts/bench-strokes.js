#!/usr/bin/env node
// Compare StrokeStressTest on WASM and on the TypeScript fallback.
// Usage: yarn build:dev && node scripts/bench-strokes.js [--runs 3] [--out timing.json]
const fs = require("fs");
const path = require("path");
const net = require("net");
const { spawn } = require("child_process");
const puppeteer = require("puppeteer");
const { PNG } = require("pngjs");
const { getActiveBaseline } = require("../test_helpers/baseline");

const root = path.resolve(__dirname, "..");
const name = "StrokeStressTest";

function arg(key, fallback) {
	const i = process.argv.indexOf(key);
	return i >= 0 && process.argv[i + 1] !== undefined ? process.argv[i + 1] : fallback;
}

function median(values) {
	const a = values.slice().sort((x, y) => x - y);
	const m = Math.floor(a.length / 2);
	return a.length % 2 ? a[m] : (a[m - 1] + a[m]) / 2;
}

function freePort() {
	return new Promise((resolve, reject) => {
		const s = net.createServer();
		s.on("error", reject);
		s.listen(0, () => {
			const port = s.address().port;
			s.close(() => resolve(port));
		});
	});
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function messages(data) {
	return data.frames.reduce((all, f) => all.concat(f.messages), []);
}

async function startServer(port) {
	const child = spawn(process.execPath, [path.join(root, "server.js")], {
		cwd: root,
		env: Object.assign({}, process.env, { PORT: String(port) }),
		stdio: ["ignore", "pipe", "inherit"]
	});
	await new Promise((resolve, reject) => {
		const timer = setTimeout(() => reject(new Error("Timed out starting server")), 15000);
		child.stdout.on("data", (d) => {
			if (String(d).includes("Server running")) {
				clearTimeout(timer);
				resolve();
			}
		});
		child.on("error", (e) => { clearTimeout(timer); reject(e); });
		child.on("exit", (code) => { clearTimeout(timer); reject(new Error("Server exited with code " + code)); });
	});
	return child;
}

async function run(browser, port, baseline, mode) {
	const page = await browser.newPage();
	try {
		await page.setViewport({ width: 720, height: 480 });
		let resolveUpload;
		const uploaded = new Promise((resolve) => { resolveUpload = resolve; });
		// Capture uploads here so benchmark runs never change committed results.
		await page.exposeFunction("captureStrokeTestUpload", (text) => resolveUpload(JSON.parse(text)));
		await page.evaluateOnNewDocument(() => {
			const open = XMLHttpRequest.prototype.open;
			const send = XMLHttpRequest.prototype.send;
			XMLHttpRequest.prototype.open = function (method, url) {
				this._strokePost = String(method).toUpperCase() === "POST";
				this._strokeUpload = String(url).indexOf("/upload") >= 0 && String(url).indexOf("/uploadImage") < 0;
				return open.apply(this, arguments);
			};
			XMLHttpRequest.prototype.send = function (body) {
				if (!this._strokePost) return send.apply(this, arguments);
				const xhr = this;
				const finish = async () => {
					if (xhr._strokeUpload && body instanceof FormData) {
						const file = body.get("file");
						const text = file instanceof Blob ? await file.text() : String(file);
						await window["captureStrokeTestUpload"](text);
					}
					if (typeof xhr.onreadystatechange === "function") {
						Object.defineProperty(xhr, "readyState", { value: 4 });
						Object.defineProperty(xhr, "status", { value: 200 });
						xhr.onreadystatechange(new Event("readystatechange"));
					}
				};
				finish();
			};
		});

		let timer;
		const timeout = new Promise((_, reject) => {
			timer = setTimeout(() => reject(new Error("Timed out running " + name + " (" + mode + ")")), 60000);
		});
		let data;
		try {
			const url = "http://localhost:" + port + "/bin/player.html?swf=" + name + "&test=" + baseline
				+ "&port=" + port + (mode ? "&strokeTessellator=" + mode : "");
			await Promise.race([page.goto(url), timeout]);
			data = await Promise.race([uploaded, timeout]);
		} finally {
			clearTimeout(timer);
		}
		await sleep(200);
		const timing = await page.evaluate(() => window.getStrokeTiming ? window.getStrokeTiming() : null);
		if (!timing) throw new Error("No stroke timing reported. Rebuild with yarn build:dev.");
		const screenshot = PNG.sync.read(await page.screenshot());
		return { timing, messages: messages(data), screenshot };
	} finally {
		await page.close();
	}
}

async function main() {
	const runs = Number(arg("--runs", "3"));
	if (!Number.isInteger(runs) || runs < 1) throw new Error("--runs must be a positive integer");
	const out = arg("--out", "");
	const testDir = path.join(root, "tests", name);
	const settings = JSON.parse(fs.readFileSync(path.join(testDir, "settings.json"), "utf8"));
	const baseline = getActiveBaseline(testDir, settings);
	if (!baseline) throw new Error("No baseline for " + name);
	const recorded = JSON.parse(fs.readFileSync(path.join(testDir, baseline, "recordetData.json"), "utf8"));
	if (!fs.existsSync(path.join(root, "bin", "player.html")))
		throw new Error("Missing bin/. Run yarn build:dev first.");

	const port = await freePort();
	let server = null;
	let browser = null;
	try {
		server = await startServer(port);
		const args = [
			...((process.platform === "linux") ? ["--no-sandbox", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--enable-webgl", "--ignore-gpu-blocklist"] : [])
		];
		browser = await puppeteer.launch({ headless: process.env.HEADLESS !== "false", args });

		let canSwitch = true;
		const results = { wasm: [], ts: [] };
		const images = {};
		let outputOk = true;
		for (let i = 0; i < runs && canSwitch; i++) {
			// Alternate the order to reduce warm-up bias.
			const order = i % 2 === 0 ? ["wasm", "ts"] : ["ts", "wasm"];
			for (const mode of order) {
				const r = await run(browser, port, baseline, mode);
				const t = r.timing;
				if (!t.supported) {
					console.log("The installed @awayjs/graphics has no USE_WASM_STROKES setting; cannot force the TypeScript fallback.");
					console.log("WASM-only check: " + t.tessellationMs.toFixed(1) + " ms (" + t.wasmCalls + " WASM calls, " + t.tsCalls + " TS calls)");
					canSwitch = false;
					if (JSON.stringify(r.messages) !== JSON.stringify(messages(recorded))) outputOk = false;
					break;
				}
				if ((mode === "wasm" && (t.wasmCalls === 0 || t.tsCalls !== 0))
					|| (mode === "ts" && (t.tsCalls === 0 || t.wasmCalls !== 0))) {
					console.error("Unexpected tessellation path for " + mode + ": " + JSON.stringify(t));
					outputOk = false;
				}
				const match = JSON.stringify(r.messages) === JSON.stringify(messages(recorded));
				if (!match) {
					console.error(mode + " output differs from " + baseline);
					outputOk = false;
				}
				console.log(name + " run " + (i + 1) + " " + (mode === "wasm" ? "WASM" : "TS") + ": "
					+ t.tessellationMs.toFixed(1) + " ms tessellation, " + t.wasmCalls + " WASM calls, "
					+ t.tsCalls + " TS calls, " + (match ? "output matches " + baseline : "output differs"));
				results[mode].push({ tessellationMs: t.tessellationMs, calls: t.calls, wasmCalls: t.wasmCalls, tsCalls: t.tsCalls, match });
				if (!images[mode]) images[mode] = r.screenshot;
			}
		}

		if (!canSwitch) {
			process.exitCode = 1;
			return;
		}

		const wasm = median(results.wasm.map((r) => r.tessellationMs));
		const ts = median(results.ts.map((r) => r.tessellationMs));
		const speedup = wasm > 0 ? ts / wasm : null;
		let diffPixels = 0;
		const a = images.wasm, b = images.ts;
		if (a.width !== b.width || a.height !== b.height) {
			diffPixels = -1;
		} else {
			for (let i = 0; i < a.data.length; i += 4) {
				if (a.data[i] !== b.data[i] || a.data[i + 1] !== b.data[i + 1]
					|| a.data[i + 2] !== b.data[i + 2] || a.data[i + 3] !== b.data[i + 3])
					diffPixels++;
			}
		}
		console.log(name + " median of " + runs + ": WASM " + wasm.toFixed(1) + " ms, TS " + ts.toFixed(1)
			+ " ms, speed-up " + (speedup === null ? "n/a" : speedup.toFixed(2) + "x")
			+ "; WASM/TS screenshot difference: " + diffPixels + " pixels");
		if (diffPixels !== 0) outputOk = false;
		if (out) {
			fs.writeFileSync(path.resolve(out), JSON.stringify({
				test: name, baseline, runs, medianWasmMs: wasm, medianTsMs: ts,
				speedup, diffPixels, results
			}, null, 2) + String.fromCharCode(10));
			console.log("Wrote " + path.resolve(out));
		}
		if (!outputOk) process.exitCode = 1;
	} finally {
		if (browser) await browser.close();
		if (server) server.kill();
	}
}

main().catch((e) => {
	console.error(e);
	process.exit(1);
});
