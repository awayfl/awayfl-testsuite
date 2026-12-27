const http = require('http');
const express = require('express');
const cors = require('cors');
const fs = require('fs');
const path = require('path');
const formidable = require('formidable');
const { PNG } = require('pngjs');
const { spawn, execFile } = require('child_process');
const { chunksToLinesAsync, chomp } = require('@rauschma/stringio');
const rimraf = require('rimraf');
const zlib = require('zlib');
const pixelmatch = require('pixelmatch');
const { getActiveBaseline, prepareRecordingFolder, setActiveBaseline } = require('./test_helpers/baseline');
const { getTestHistory } = require('./test_helpers/gitHistory');

let root_directory = process.env.INIT_CWD || process.cwd();
let TestConfig = require('./server.config.json');

const localConfigPath = path.join(root_directory, 'server.config.local.json');

function readJsonFile(file) {
	try {
		return JSON.parse(fs.readFileSync(file, 'utf8'));
	} catch (e) {
		return null;
	}
}

function getTestConfig() {
	let merged = readJsonFile(path.join(__dirname, 'server.config.json')) || {};
	let rootConfig = readJsonFile(path.join(root_directory, 'server.config.json'));
	if (rootConfig) {
		for (var key in rootConfig) merged[key] = rootConfig[key];
	}
	let localConfig = readJsonFile(localConfigPath);
	if (localConfig) {
		for (var key in localConfig) merged[key] = localConfig[key];
	}
	for (var key in TestConfig) delete TestConfig[key];
	for (var key in merged) TestConfig[key] = merged[key];
}
getTestConfig();

// Flash Player debug projector and flashlog.txt paths.
// Order: FP_DEBUGGER_PATH / FP_LOGS_PATH env vars, then server.config.json, then platform defaults.
function defaultFPDebuggerPath() {
	if (process.platform == "win32")
		return "test_helpers/flashplayer_32_sa_debug.exe";
	if (process.platform == "darwin")
		return "/Applications/Flash Player Debugger.app/Contents/MacOS/Flash Player Debugger";
	return "test_helpers/flashplayer_debugger";
}
function defaultFPLogsPath() {
	const home = require('os').homedir();
	if (process.platform == "win32")
		return path.join(process.env.APPDATA || path.join(home, "AppData", "Roaming"), "Macromedia", "Flash Player", "Logs", "flashlog.txt");
	if (process.platform == "darwin")
		return path.join(home, "Library", "Preferences", "Macromedia", "Flash Player", "Logs", "flashlog.txt");
	return path.join(home, ".macromedia", "Flash_Player", "Logs", "flashlog.txt");
}
function resolveFPPath(p) {
	return path.isAbsolute(p) ? p : path.join(root_directory, p);
}
function getFPDebuggerPath() {
	return resolveFPPath(process.env.FP_DEBUGGER_PATH || TestConfig.pathToFPDebugger || defaultFPDebuggerPath());
}
function getFPLogsPath() {
	return resolveFPPath(process.env.FP_LOGS_PATH || TestConfig.pathToFPLogs || defaultFPLogsPath());
}
let flashrecorder_swf_path = path.join(root_directory, TestConfig.pathToFlashRecorderSWF);

const testsDirectoryRoot = TestConfig.testsDirectoryRoot;
const testsDirectory = path.join(root_directory, testsDirectoryRoot);
const srcDirectoryRoot = TestConfig.srcDirectoryRoot;
const swfDirectory = path.join(root_directory, srcDirectoryRoot);
const testSourcesDirectory = path.join(root_directory, "test_sources");

// SWF header info, cached by mtime/size
const swfHeaderCache = {};

function readSwfRect(buf, offset) {
	let bit = 0;
	const readBits = (n, signed) => {
		let v = 0;
		for (let i = 0; i < n; i++) {
			const b = (buf[offset + (bit >> 3)] >> (7 - (bit & 7))) & 1;
			v = (v << 1) | b;
			bit++;
		}
		if (signed && n > 0 && v & (1 << (n - 1))) v -= 1 << n;
		return v;
	};
	const nbits = readBits(5, false);
	const xmin = readBits(nbits, true), xmax = readBits(nbits, true);
	const ymin = readBits(nbits, true), ymax = readBits(nbits, true);
	return { width: (xmax - xmin) / 20, height: (ymax - ymin) / 20, bytes: Math.ceil(bit / 8) };
}

function parseSWFHeader(file) {
	try {
		const st = fs.statSync(file);
		const cached = swfHeaderCache[file];
		if (cached && cached.mtimeMs == st.mtimeMs && cached.size == st.size)
			return cached.header;
		const raw = fs.readFileSync(file);
		const sig = raw.slice(0, 3).toString('latin1');
		const swfVersion = raw[3];
		let body = null;
		if (sig == 'FWS') body = raw.slice(8);
		else if (sig == 'CWS') body = zlib.inflateSync(raw.slice(8));
		let header = null;
		if (body) {
			const rect = readSwfRect(body, 0);
			let p = rect.bytes;
			const frameRate = body.readUInt16LE(p) / 256;
			p += 4;
			let asVersion = null;
			let sawFileAttributes = false;
			while (p + 2 <= body.length) {
				const rec = body.readUInt16LE(p);
				p += 2;
				const code = rec >> 6;
				let len = rec & 0x3f;
				if (len == 0x3f) {
					len = body.readUInt32LE(p);
					p += 4;
				}
				if (code == 69) {
					sawFileAttributes = true;
					asVersion = (body[p] & 0x08) ? 3 : 2;
					break;
				}
				if (code == 0) break;
				p += len;
			}
			if (!sawFileAttributes) asVersion = swfVersion < 9 ? 2 : null;
			header = { asVersion, swfVersion, frameRate, width: rect.width, height: rect.height };
		}
		swfHeaderCache[file] = { mtimeMs: st.mtimeMs, size: st.size, header };
		return header;
	} catch (e) {
		return null;
	}
}

function readSrcDirectory(dir, data) {
	if (!fs.existsSync(dir)) {
		fs.mkdirSync(dir, { recursive: true });
	}
	let files = fs.readdirSync(dir);
	for (let i = 0; i < files.length; i++) {
		let filePath = path.join(dir, files[i]);
		if (fs.lstatSync(filePath).isDirectory()) {
			readSrcDirectory(filePath, data);
		} else if (path.extname(filePath) == ".swf") {
			let swfPath = path.relative(swfDirectory, filePath).replace(/\.swf$/i, "").replace(/\\/g, "/");
			const testDir = path.join(testsDirectory, swfPath);
			const settings = getTestsSettingsNoMerge(testDir);
			data.swfs[swfPath] = {
				name: swfPath,
				header: parseSWFHeader(filePath),
				swfPath: swfPath,
				awayflPlayer: TestConfig.awayflEntryHtml,
				tests: {},
				activeBaseline: getActiveBaseline(testDir, settings),
				settings: settings,
			};
		}
	}
}

function readTestDirectory2(dir, data, name) {
	let files = fs.readdirSync(dir);
	for (let i = 0; i < files.length; i++) {
		let filePath = path.join(dir, files[i]);
		if (fs.lstatSync(filePath).isDirectory()) {
			let filePathJson = path.join(filePath, "recordetData.json");
			if (fs.existsSync(filePathJson)) {
				let obj = {};
				data.tests[files[i]] = obj;
				obj.name = name + "/" + files[i];
				obj.swfPath = data.swfPath;
				obj.test = files[i];
				obj.awayflPlayer = data.awayflPlayer;
				obj.recordetData = JSON.parse(fs.readFileSync(filePathJson, "utf-8"));
				filePathJson = path.join(filePath, "testData.json");
				if (fs.existsSync(filePathJson)) {
					obj.testData = JSON.parse(fs.readFileSync(filePathJson, "utf-8"));
				}
			}
		}
	}
	data.activeBaseline = getActiveBaseline(dir, data.settings);
}

function readTestDirectory(dir, data) {
	if (!fs.existsSync(dir)) {
		fs.mkdirSync(dir, { recursive: true });
	}
	let files = fs.readdirSync(dir);
	for (let i = 0; i < files.length; i++) {
		if (files[i].startsWith(".") || files[i].startsWith("_")) continue;
		let filePath = path.join(dir, files[i]);
		if (fs.lstatSync(filePath).isDirectory()) {
			let name = path.relative(testsDirectory, filePath).replace(/\\/g, "/");
			if (data.swfs[name]) {
				readTestDirectory2(filePath, data.swfs[name], name);
			} else {
				readTestDirectory(filePath, data);
			}
		}
	}
}

function getAllTestsData() {
	getTestConfig();
	let data = {
		swfs: {},
		name: path.basename(root_directory),
		invalidTests: {},
		tree: {
			dirs: {},
			swfs: {}
		},
		config: Object.assign({}, TestConfig),
		defaultSettings: TestConfig.defaultSettings
	};

	if (TestConfig.useGameConfigForSrc) {
		try {
			const gameConfigPath = path.join(root_directory, "pokiGame.config.js");
			let rootObj = require(gameConfigPath);
			for (var i = 0; i < rootObj.fileconfigs.length; i++) {
				const fn = rootObj.fileconfigs[i].rt_filename;
				const testDir = path.join(testsDirectory, fn);
				const settings = getTestsSettingsNoMerge(testDir);
				data.swfs[fn] = {
					swfPath: fn,
					awayflPlayer: fn,
					activeBaseline: getActiveBaseline(testDir, settings),
					settings: settings,
					tests: {}
				};
			}
		} catch (e) {
			console.log("error reading pokiGame.config.js", e);
		}
	} else {
		readSrcDirectory(swfDirectory, data);
	}

	readTestDirectory(testsDirectory, data);

	for (var key in data.swfs) {
		let directories = key.split("/");
		let treeNode = data.tree;
		for (let i = 0; i < directories.length - 1; i++) {
			if (directories[i] != "") {
				if (!treeNode.dirs[directories[i]]) {
					treeNode.dirs[directories[i]] = {
						dirs: {},
						swfs: {}
					};
				}
				treeNode = treeNode.dirs[directories[i]];
			}
		}
		treeNode.swfs[directories[directories.length - 1]] = data.swfs[key];
	}
	delete data.swfs;
	delete data.config.defaultSettings;

	// PORT overrides the configured port
	if (process.env.PORT) {
		const port = String(process.env.PORT);
		const swap = (p) => typeof p == "string" ? p.replace(/^\d+/, port) : p;
		data.config.port = port;
		data.config.jestPath = swap(data.config.jestPath);
		data.config.awayjsPath = swap(data.config.awayjsPath);
	}

	return data;
}

function getTestsSettingsNoMerge(pathToTest) {
	const pathToTestSetting = path.join(pathToTest, "settings.json");
	if (fs.existsSync(pathToTestSetting)) {
		return JSON.parse(fs.readFileSync(pathToTestSetting, "utf-8"));
	}
	return {};
}

function getTestsSettings(pathToTest) {
	const settings = Object.assign({}, TestConfig.defaultSettings);
	const pathToTestSetting = path.join(pathToTest, "settings.json");
	if (fs.existsSync(pathToTestSetting)) {
		const testSettings = JSON.parse(fs.readFileSync(pathToTestSetting, "utf-8"));
		for (var key in testSettings) {
			settings[key] = testSettings[key];
		}
	}
	return settings;
}


function evaluateTest(testData, recordetData, dir) {
	if (!testData) {
		testData = {
			result: "failed",
			message: "no valid testData"
		};
		console.log("ERROR: can evaluateTest when testData is undefined");
		return;
	}
	if (!recordetData) {
		testData.result = "failed";
		testData.message = "no valid recordetData";
		return;
	}
	if (!testData.frames || testData.frames.length == 0) {
		testData.result = "failed";
		testData.message = "no test frames on testData";
		return;
	}
	if (!recordetData.settings.onlyTraces) {
		if (!recordetData.swfInfos) {
			testData.result = "failed";
			testData.message = "no recordet swf-info";
			return;
		}
		if (!testData.swfInfos) {
			testData.result = "failed";
			testData.message = "no test swf-info";
			return;
		}
		if (recordetData.swfInfos.frameRate != testData.swfInfos.frameRate) {
			testData.result = "failed";
			testData.message = "reported frameRate does not match";
			return;
		}
		if (recordetData.swfInfos.swfVersion != testData.swfInfos.swfVersion) {
			testData.result = "failed";
			testData.message = "reported swfVersion does not match";
			return;
		}
		if (recordetData.swfInfos.asVersion != testData.swfInfos.asVersion) {
			testData.result = "failed";
			testData.message = "reported asVersion does not match";
			return;
		}
		if (recordetData.swfInfos.width != testData.swfInfos.width) {
			testData.result = "failed";
			testData.message = "reported width does not match";
			return;
		}
		if (recordetData.swfInfos.height != testData.swfInfos.height) {
			testData.result = "failed";
			testData.message = "reported height does not match";
			return;
		}
	}
	if (!recordetData.frames || testData.frames.length == 0) {
		testData.result = "failed";
		testData.message = "no test frames on recordetData";
		return;
	}
	testData.result = "success";
	if (recordetData.frames.length != testData.frames.length) {
		testData.result = "failed";
		testData.message = "number of recordet frames do not match";
		return;
	}
	for (let i = 0; i < recordetData.frames.length; i++) {
		let frame_rec = recordetData.frames[i];
		let frame_test = testData.frames[i];
		if (!frame_test) {
			testData.result = "failed";
			testData.message = "testData has no frame for frameIdx " + frame_rec.frameIdx;
			return;
		}
		if (frame_rec.frameIdx != frame_test.frameIdx) {
			testData.result = "failed";
			testData.message = "frameIdx of frame " + frame_rec.frameIdx + " does not match";
			return;
		}
		if (frame_rec.messages.length != frame_test.messages.length) {
			testData.result = "failed";
			testData.message = "number of messages for frame " + i + " does not match";
			return;
		}
		for (var m = 0; m < frame_rec.messages.length; m++) {
			if (frame_rec.messages[m] != frame_test.messages[m]) {
				testData.result = "failed";
				testData.message = "messages " + m + " for frame " + frame_rec.frameIdx + " does not match";
				return;
			}
			if (frame_rec.messages[m].indexOf("AWAYFLTEST SNAPSHOT ") == 0) {
				let snapshotResult = compareSnapshot(dir, frame_rec.messages[m].replace("AWAYFLTEST SNAPSHOT ", ""));
				if (snapshotResult != "") {
					frame_test.messages[m] = frame_test.messages[m] + "#FAILED";
					testData.result = "failed";
					testData.message = " frame " + i + " " + snapshotResult;
					return;
				}
			}
		}
	}
}

function compareSnapshot(dir, snapshot) {
	let recordetSnapshotPath = path.join(dir, "recordetSnapshot_" + snapshot + ".png");
	let testSnapshotPath = path.join(dir, "testSnapshot_" + snapshot + ".png");
	if (!fs.existsSync(recordetSnapshotPath))
		return "recordet snapshot " + snapshot + " not found";
	if (!fs.existsSync(testSnapshotPath))
		return "test snapshot " + snapshot + " not found";

	let recSnapShot = PNG.sync.read(fs.readFileSync(recordetSnapshotPath));
	let testSnapShot = PNG.sync.read(fs.readFileSync(testSnapshotPath));

	if (recSnapShot.width !== testSnapShot.width || recSnapShot.height !== testSnapShot.height) {
		return "snapshot " + snapshot + " size mismatch (expected " + recSnapShot.width + "x" + recSnapShot.height + ", got " + testSnapShot.width + "x" + testSnapShot.height + ")";
	}

	const { width, height } = recSnapShot;
	const diff = new PNG({ width, height });
	var numDiffPixels = pixelmatch(recSnapShot.data, testSnapShot.data, diff.data, width, height, { threshold: 0.1 });

	if (numDiffPixels != 0) {
		var pngFilePath = path.join(dir, "screenshotDiff_" + snapshot + ".png");
		fs.writeFileSync(pngFilePath, PNG.sync.write(diff));
		return numDiffPixels + " pixels in snapshot " + snapshot + " do not match ";
	}
	return "";
}

const app = express();
app.use(express.urlencoded({ extended: false }));
app.use(cors());
app.use(express.json({ limit: '50mb' }));

// local authoring UI build
const authorDir = path.join(root_directory, "ui", "dist-author");
app.use("/author", express.static(authorDir));
app.use(express.static('./'));

app.get("/all", function (req, res) {
	res.writeHead(200, { 'Content-Type': 'text/html' });
	res.end(JSON.stringify(getAllTestsData()), 'utf-8');
	return;
});

// Committed run history of a test from git: /testHistory?swf=<name>[&baseline=FP_0]
app.get("/testHistory", function (req, res) {
	const swf = String(req.query.swf || req.query.test || "").trim();
	const baseline = typeof req.query.baseline === "string" ? req.query.baseline.trim() : "";
	if (!isSafeSegment(swf) || (baseline && (!isSafeSegment(baseline) || !/^(FP|AwayFL)_\d+$/.test(baseline)))) {
		fail(res, 400, "invalid swf or baseline");
		return;
	}
	const dir = path.resolve(testsDirectory, swf);
	if (!dir.startsWith(path.resolve(testsDirectory) + path.sep)) {
		fail(res, 400, "invalid swf");
		return;
	}
	res.json(getTestHistory(root_directory, swf, baseline || null));
});

app.get("/deleteTest", function (req, res) {
	console.log("delete test", req.query.test);
	let pathSplit = String(req.query.test || "").split("__");
	let pathToFolder = testsDirectory;
	for (let i = 0; i < pathSplit.length; i++) {
		if (pathSplit[i] == "dirs" || pathSplit[i] == "tree" || pathSplit[i] == "swfs" || pathSplit[i] == "tests" || pathSplit[i] == "") {
			continue;
		}
		pathToFolder = path.join(pathToFolder, pathSplit[i]);
	}
	try {
		rimraf.sync(pathToFolder);
	} catch (e) {
		console.log("could not delete test", pathToFolder);
	}
	res.end();
});

app.get("/FlashRecorder", function (req, res) {
	getTestConfig();
	let fp_player_path = getFPDebuggerPath();
	let fp_logs_path = getFPLogsPath();
	if (!fs.existsSync(fp_player_path)) {
		console.log("### Flash Player debugger not found:", fp_player_path, "(set FP_DEBUGGER_PATH)");
		res.status(500).end("Flash Player debugger not found: " + fp_player_path + ". Set FP_DEBUGGER_PATH or pathToFPDebugger in server.config.json.");
		return;
	}

	try {
		fs.unlinkSync(fp_logs_path);
	} catch (e) {
		console.log("COULD NOT DELETE FLASHLOG.txt");
	}
	console.log("### open FP Player to record test:", fp_player_path);

	let swfName = String(req.query.swf || "").replace(/\\/g, "/").replace(/^\/+/, "");
	let swfUrl = path.posix.join(srcDirectoryRoot.replace(/\\/g, "/"), swfName);
	let swfPath = "http://localhost:" + req.query.port + "/" + swfUrl + ".swf";

	let testDir = path.join(testsDirectory, swfName);
	let settings = getTestsSettings(testDir);
	let startRecTime = Date.now();
	if (!settings.onlyTraces) {
		console.log("use swf-shell:", flashrecorder_swf_path);
		swfPath = flashrecorder_swf_path + "?swf=" + swfUrl + "&port=" + req.query.port;
		swfPath += "&settings=" + JSON.stringify(settings);
	}

	console.log("load swf:", swfPath);
	async function main() {
		const childProcess = spawn(fp_player_path, [swfPath],
			{ stdio: ['ignore', 'pipe', process.stderr] });
		childProcess.on('error', (e) => console.log("COULD NOT START FLASH PLAYER", e.message));

		await echoReadable(childProcess.stdout);

		try {
			let log = fs.readFileSync(fp_logs_path, "utf-8");
			let logSplit = log.split(/\r\n|\n|\r/);
			let lastFrameIdx = 0;
			let frames = [];
			let events = {};
			let swfInfos = null;
			for (let i = 0; i < logSplit.length; i++) {
				if (!logSplit[i] || logSplit[i] == "")
					continue;
				if (logSplit[i].indexOf("SWFFRAME") == 0) {
					lastFrameIdx = parseInt(logSplit[i].split(" ")[1]);
				} else if (logSplit[i].indexOf("SWFTestInfos:") == 0) {
					swfInfos = JSON.parse(logSplit[i].replace("SWFTestInfos:", ""));
				} else if (logSplit[i].indexOf("AWAYFL_KEYEVENT") == 0) {
					if (!events[lastFrameIdx]) events[lastFrameIdx] = [];
					events[lastFrameIdx].push(logSplit[i].replace("AWAYFL_KEYEVENT ", ""));
				} else if (logSplit[i].indexOf("AWAYFL_MOUSEEVENT") == 0) {
					if (!events[lastFrameIdx]) events[lastFrameIdx] = [];
					events[lastFrameIdx].push(logSplit[i].replace("AWAYFL_MOUSEEVENT ", ""));
				} else {
					if (frames.length == 0 || frames[frames.length - 1].frameIdx != lastFrameIdx) {
						frames.push({
							messages: [],
							frameIdx: lastFrameIdx
						});
					}
					frames[frames.length - 1].messages.push(logSplit[i]);
				}
			}
			let flashRecordetData = {
				player: "flashplayer",
				duration: Date.now() - startRecTime,
				date: new Date().toLocaleString(),
				url: req.query.testURL || "index",
				swf: swfName,
				settings: settings,
				frames: frames,
				events: events,
				swfInfos: swfInfos
			};
			try {
				const { folderName, folderPath } = prepareRecordingFolder(testDir, "FP_");
				flashRecordetData.test = folderName;
				fs.writeFileSync(path.join(folderPath, "recordetData.json"), JSON.stringify(flashRecordetData));
				setActiveBaseline(testDir, folderName);
			} catch (e) {
				console.log("COULD NOT WRITE RECORDING RESULT", e);
			}
		} catch (e) {
			console.log("COULD NOT READ FLASHLOG.txt", e);
		}
		console.log('### FP Player test recording done');
	}
	async function echoReadable(readable) {
		for await (const line of chunksToLinesAsync(readable)) {
			console.log('LINE: ' + chomp(line));
		}
	}
	res.end();
	main();
});

app.get("/getSettings", function (req, res) {
	const swf = String(req.query.swf || "").replace(/\\/g, "/").replace(/^\/+/, "");
	const testDir = path.join(testsDirectory, swf);
	if (!req.query.test) {
		res.writeHead(200, { 'Content-Type': 'application/json' });
		res.end(JSON.stringify(getTestsSettings(testDir)), 'utf-8');
		return;
	}
	let recName = String(req.query.test);
	if (recName == "active" || recName == "baseline") {
		recName = getActiveBaseline(testDir, getTestsSettingsNoMerge(testDir));
		if (!recName) {
			fail(res, 404, "no active baseline found for " + swf);
			return;
		}
	}
	const recPath = path.join(testDir, recName, "recordetData.json");
	if (!fs.existsSync(recPath)) {
		fail(res, 404, "recording not found: " + swf + "/" + recName);
		return;
	}
	res.writeHead(200, { 'Content-Type': 'application/json' });
	res.end(fs.readFileSync(recPath), 'utf-8');
});

app.get("/", function (req, res) {
	if (fs.existsSync(path.join(authorDir, "index.html"))) {
		res.redirect("/author/");
		return;
	}
	res.status(404).type('text/plain').send("Authoring UI not built. Run `yarn build:author`.\n");
});

// a single path segment: no separators, no "..", no leading dot
function isSafeSegment(seg) {
	return typeof seg == "string" && /^[A-Za-z0-9_][A-Za-z0-9_.\- ]*$/.test(seg) && seg.indexOf("..") == -1;
}
function isValidAs3Name(name) {
	return typeof name == "string" && /^[A-Za-z_][A-Za-z0-9_]*$/.test(name);
}
function isValidTags(tags) {
	return Array.isArray(tags) && tags.every((t) => typeof t == "string" && /^[a-z0-9][a-z0-9_\-]*$/.test(t));
}
function fail(res, status, error, extra) {
	res.status(status).json(Object.assign({ ok: false, error: error }, extra || {}));
}

const localConfigKeys = ["pathToFPDebugger", "pathToFPLogs"];

function localConfigResponse() {
	getTestConfig();
	let local = readJsonFile(localConfigPath) || {};
	let out = { ok: true, localFile: path.basename(localConfigPath), exists: fs.existsSync(localConfigPath) };
	for (let key of localConfigKeys) {
		out[key] = typeof local[key] == "string" ? local[key] : "";
		out[key + "Effective"] = key == "pathToFPDebugger" ? getFPDebuggerPath() : getFPLogsPath();
	}
	return out;
}

app.get("/localConfig", function (req, res) {
	res.json(localConfigResponse());
});

app.post("/saveLocalConfig", function (req, res) {
	const body = req.body || {};
	let local = readJsonFile(localConfigPath) || {};
	for (let key of localConfigKeys) {
		if (body[key] === undefined) continue;
		if (typeof body[key] != "string") {
			fail(res, 400, key + " must be a string");
			return;
		}
		let value = body[key].trim();
		if (value) local[key] = value;
		else delete local[key];
	}
	try {
		fs.writeFileSync(localConfigPath, JSON.stringify(local, null, "\t") + "\n");
	} catch (e) {
		fail(res, 500, "could not write " + localConfigPath);
		return;
	}
	res.json(localConfigResponse());
});

app.post("/saveSettings", function (req, res) {
	const body = req.body || {};
	const swf = typeof body.swf == "string" ? body.swf.replace(/\\/g, "/").replace(/^\/+/, "") : "";
	if (!isSafeSegment(swf)) {
		fail(res, 400, "invalid swf id (expected flat test name)");
		return;
	}
	if (!body.settings || typeof body.settings != "object" || Array.isArray(body.settings)) {
		fail(res, 400, "settings must be an object");
		return;
	}
	if (body.settings.tags !== undefined && !isValidTags(body.settings.tags)) {
		fail(res, 400, "settings.tags must be an array of lowercase slug strings");
		return;
	}
	if (body.settings.baseline !== undefined && body.settings.baseline !== null && body.settings.baseline !== "" && !isSafeSegment(body.settings.baseline)) {
		fail(res, 400, "settings.baseline must be a valid recording folder name or empty");
		return;
	}
	try {
		const dir = path.join(testsDirectory, swf);
		fs.mkdirSync(dir, { recursive: true });
		fs.writeFileSync(path.join(dir, "settings.json"), JSON.stringify(body.settings, null, "\t") + "\n");
		res.json({
			ok: true,
			swf: swf,
			settings: body.settings,
			activeBaseline: getActiveBaseline(dir, body.settings),
		});
	} catch (e) {
		fail(res, 500, "could not write settings: " + e.message);
	}
});

// Upload an existing compiled SWF (separate from /createTest)
app.post("/addSwf", function (req, res) {
	const body = req.body || {};
	let name = typeof body.name == "string" ? body.name.replace(/\.swf$/i, "") : body.name;
	if (!isSafeSegment(name)) {
		fail(res, 400, "invalid name");
		return;
	}
	if (typeof body.dataBase64 != "string" || !body.dataBase64.length) {
		fail(res, 400, "dataBase64 is required");
		return;
	}
	if (body.tags !== undefined && !isValidTags(body.tags)) {
		fail(res, 400, "tags must be an array of lowercase slug strings");
		return;
	}
	const data = Buffer.from(body.dataBase64, "base64");
	const sig = data.slice(0, 3).toString("latin1");
	if (data.length < 8 || !["FWS", "CWS", "ZWS"].includes(sig)) {
		fail(res, 400, "dataBase64 is not a SWF file");
		return;
	}
	try {
		fs.mkdirSync(swfDirectory, { recursive: true });
		fs.writeFileSync(path.join(swfDirectory, name + ".swf"), data);
		if (body.tags !== undefined) {
			const testDir = path.join(testsDirectory, name);
			fs.mkdirSync(testDir, { recursive: true });
			const settingsPath = path.join(testDir, "settings.json");
			const settings = fs.existsSync(settingsPath) ? JSON.parse(fs.readFileSync(settingsPath, "utf-8")) : {};
			settings.tags = body.tags;
			fs.writeFileSync(settingsPath, JSON.stringify(settings, null, "\t") + "\n");
		}
		res.json({ ok: true, swf: name, path: path.posix.join(srcDirectoryRoot.replace(/\\/g, "/"), name + ".swf") });
	} catch (e) {
		fail(res, 500, "could not write swf: " + e.message);
	}
});

// Create a new AS3 test using scripts/new_test.py (GridTestBase template + mxmlc build)
app.post("/createTest", function (req, res) {
	const body = req.body || {};
	const name = typeof body.name == "string" ? body.name.trim() : "";
	if (!isValidAs3Name(name)) {
		fail(res, 400, "invalid test name (must be a valid AS3 class identifier)");
		return;
	}
	if (!isValidTags(body.tags) || body.tags.length === 0) {
		fail(res, 400, "tags must be a non-empty array of lowercase slug strings");
		return;
	}
	const asVersion = body.asVersion === undefined ? 3 : Number(body.asVersion);
	if (asVersion !== 3) {
		fail(res, 400, "only asVersion 3 is supported by mxmlc");
		return;
	}
	const scriptPath = path.join(root_directory, "scripts", "new_test.py");
	const args = [scriptPath, name, "--tags", body.tags.join(","), "--as", String(asVersion), "--json"];
	if (body.build === false) args.push("--no-build");
	if (body.force === true) args.push("--force");

	execFile("python3", args, { cwd: root_directory, maxBuffer: 10 * 1024 * 1024 }, (err, stdout, stderr) => {
		let parsed = null;
		try {
			parsed = JSON.parse((stdout || "").trim());
		} catch (e) {}

		if (err) {
			const status = err.code === 2 ? 400 : 500;
			const errorMsg = (parsed && parsed.error) || (stderr || err.message || "createTest failed").trim();
			fail(res, status, errorMsg, parsed ? {
				swf: parsed.swf,
				sourcePath: parsed.sourcePath,
				compilerOutput: parsed.compilerOutput || (stderr || "").trim(),
			} : { compilerOutput: (stdout + "\n" + stderr).trim() });
			return;
		}
		if (parsed && parsed.ok) {
			res.json(parsed);
			return;
		}
		fail(res, 500, "unexpected response from new_test.py", { compilerOutput: (stdout + "\n" + stderr).trim() });
	});
});

// List and read AS3 source files for a test
app.get("/source", function (req, res) {
	const swf = String(req.query.swf || "").trim();
	if (!isSafeSegment(swf)) {
		fail(res, 400, "invalid swf id");
		return;
	}
	const dir = path.join(testSourcesDirectory, swf);
	const singleFile = path.join(testSourcesDirectory, swf + ".as");
	let files = [];
	let baseDir = dir;
	if (fs.existsSync(dir) && fs.lstatSync(dir).isDirectory()) {
		files = fs.readdirSync(dir)
			.filter((f) => f.endsWith(".as"))
			.sort()
			.map((f) => ({ name: f, path: path.posix.join("test_sources", swf, f) }));
	} else if (fs.existsSync(singleFile)) {
		baseDir = testSourcesDirectory;
		files = [{ name: swf + ".as", path: path.posix.join("test_sources", swf + ".as") }];
	}
	if (!files.length) {
		fail(res, 404, "no editable AS3 source found for " + swf);
		return;
	}
	const preferred = files.find((f) => f.name === swf + ".as") || files[0];
	const requested = typeof req.query.file === "string" && req.query.file ? req.query.file : preferred.name;
	if (!isSafeSegment(requested) || !files.some((f) => f.name === requested)) {
		fail(res, 404, "source file not found: " + requested);
		return;
	}
	const content = fs.readFileSync(path.join(baseDir, requested), "utf-8");
	const hasBuildScript = fs.existsSync(path.join(dir, "build.sh"));
	res.json({
		ok: true,
		swf: swf,
		files: files,
		mainFile: preferred.name,
		file: requested,
		content: content,
		hasBuildScript: hasBuildScript,
	});
});

// Save edits to an AS3 source file
app.post("/saveSource", function (req, res) {
	const body = req.body || {};
	const swf = typeof body.swf === "string" ? body.swf.trim() : "";
	if (!isSafeSegment(swf)) {
		fail(res, 400, "invalid swf id");
		return;
	}
	if (typeof body.content !== "string") {
		fail(res, 400, "content must be a string");
		return;
	}
	const file = typeof body.file === "string" && body.file.trim() ? body.file.trim() : swf + ".as";
	if (!isSafeSegment(file) || !file.endsWith(".as")) {
		fail(res, 400, "file must be a valid .as filename");
		return;
	}
	const dir = path.join(testSourcesDirectory, swf);
	const singleFile = path.join(testSourcesDirectory, swf + ".as");
	let target, relPath;
	if (fs.existsSync(dir) && fs.lstatSync(dir).isDirectory()) {
		target = path.join(dir, file);
		relPath = path.posix.join("test_sources", swf, file);
	} else if (file === swf + ".as" && fs.existsSync(singleFile)) {
		target = singleFile;
		relPath = path.posix.join("test_sources", swf + ".as");
	} else {
		fail(res, 404, "source file not found: test_sources/" + swf + "/" + file);
		return;
	}
	try {
		fs.writeFileSync(target, body.content, "utf-8");
		res.json({ ok: true, swf: swf, file: file, path: relPath });
	} catch (e) {
		fail(res, 500, "could not write source: " + e.message);
	}
});

// Compile a test's AS3 source with its build.sh (mxmlc)
app.post("/buildTest", function (req, res) {
	const body = req.body || {};
	const swf = typeof body.swf === "string" ? body.swf.trim() : "";
	if (!isSafeSegment(swf)) {
		fail(res, 400, "invalid swf id");
		return;
	}
	const dir = path.join(testSourcesDirectory, swf);
	const buildSh = path.join(dir, "build.sh");
	if (!fs.existsSync(buildSh)) {
		fail(res, 404, "build script not found: test_sources/" + swf + "/build.sh");
		return;
	}
	execFile("bash", [buildSh], { cwd: dir, maxBuffer: 10 * 1024 * 1024 }, (err, stdout, stderr) => {
		const output = ((stdout || "") + (stderr ? "\n" + stderr : "")).trim();
		if (err) {
			fail(res, 500, "Build failed (exit " + (err.code || 1) + ")", { swf: swf, output: output });
			return;
		}
		res.json({
			ok: true,
			swf: swf,
			swfPath: path.posix.join(srcDirectoryRoot.replace(/\\/g, "/"), swf + ".swf"),
			output: output,
		});
	});
});

// Copy a test SWF from src/tests to bin/tests (authoring UI button)
app.post("/copySwfToBin", function (req, res) {
	const body = req.body || {};
	const swf = typeof body.swf === "string" ? body.swf.trim().replace(/\.swf$/i, "") : "";
	if (!isSafeSegment(swf)) {
		fail(res, 400, "invalid swf id");
		return;
	}
	const srcSwf = path.join(swfDirectory, swf + ".swf");
	if (!fs.existsSync(srcSwf)) {
		fail(res, 404, "swf not found: src/tests/" + swf + ".swf");
		return;
	}
	const binDir = path.join(root_directory, "bin");
	if (!fs.existsSync(binDir)) {
		fail(res, 404, "bin/ not found, run yarn build:dev first");
		return;
	}
	try {
		const binTests = path.join(binDir, "tests");
		fs.mkdirSync(binTests, { recursive: true });
		fs.copyFileSync(srcSwf, path.join(binTests, swf + ".swf"));
		res.json({ ok: true, swf: swf, path: "bin/tests/" + swf + ".swf" });
	} catch (e) {
		fail(res, 500, "could not copy swf: " + e.message);
	}
});

app.post('/uploadImage', function (req, res) {
	console.log("uploadImage");
	var form = new formidable.IncomingForm();
	form.parse(req, function (err, fields, files) {
		var oldpath = files.file.path;
		var newpath = path.join(testsDirectory, "_temp");
		fs.mkdirSync(newpath, { recursive: true });
		newpath = path.join(newpath, files.file.name);
		console.log("saved screenshot", newpath);
		let screenshotData = fs.readFileSync(oldpath);
		fs.writeFileSync(newpath, screenshotData);
		fs.unlinkSync(oldpath);
		res.end();
	});
});

app.post('/upload', function (req, res) {
	var form = new formidable.IncomingForm();
	form.parse(req, function (err, fields, files) {
		var oldpath = files.file.path;
		let record = fields["record"];
		let fileName = String(files.file.name || "").replace(/\\/g, "/").replace(/^\/+/, "");
		if (record == "true") {
			// Overwrite existing AwayFL_* recording (or create AwayFL_0).
			// Never fabricate testData.json; the caller runs the test once if it is the active baseline.
			const testDir = path.join(testsDirectory, fileName);
			const { folderName, folderPath } = prepareRecordingFolder(testDir, "AwayFL_");
			let data = JSON.parse(fs.readFileSync(oldpath, "utf-8"));
			for (let i = 0; i < data.frames.length; i++) {
				for (let m = 0; m < data.frames[i].messages.length; m++) {
					if (data.frames[i].messages[m].indexOf("AWAYFLTEST SNAPSHOT ") == 0) {
						let snapShotIdx = data.frames[i].messages[m].replace("AWAYFLTEST SNAPSHOT ", "");
						try {
							let tmpPath = path.join(testsDirectory, "_temp", "snapshot_" + snapShotIdx + ".png");
							let snapShotPath = path.join(folderPath, "recordetSnapshot_" + snapShotIdx + ".png");
							fs.writeFileSync(snapShotPath, fs.readFileSync(tmpPath));
						} catch (e) {
							console.log("error saving recordet-snapshot");
						}
					}
				}
			}
			try {
				rimraf.sync(path.join(testsDirectory, "_temp"));
			} catch (e) {
				console.log("could not delete temp folder");
			}
			data.swf = fileName;
			data.test = folderName;
			const outJson = path.join(folderPath, "recordetData.json");
			fs.writeFileSync(outJson, JSON.stringify(data));
			setActiveBaseline(testDir, folderName);
			fs.unlinkSync(oldpath);
			res.end();
			console.log("saved recorded data", outJson);
		} else {
			// testrun: compare received data with recordetData.json and save as testData.json
			let parts = fileName.split("/").filter(Boolean);
			let swfName = parts[0];
			let recName = parts.slice(1).join("/");
			const testDir = path.join(testsDirectory, swfName);
			if (!recName || recName == "active" || recName == "baseline") {
				recName = getActiveBaseline(testDir, getTestsSettingsNoMerge(testDir));
			}
			var targetDir = path.join(testDir, recName);
			let recordetData = JSON.parse(fs.readFileSync(path.join(targetDir, "recordetData.json"), "utf-8"));
			let testData = JSON.parse(fs.readFileSync(oldpath, "utf-8"));

			for (let i = 0; i < testData.frames.length; i++) {
				for (let m = 0; m < testData.frames[i].messages.length; m++) {
					if (testData.frames[i].messages[m].indexOf("AWAYFLTEST SNAPSHOT ") == 0) {
						let snapShotIdx = testData.frames[i].messages[m].replace("AWAYFLTEST SNAPSHOT ", "");
						try {
							let tmpPath = path.join(testsDirectory, "_temp", "snapshot_" + snapShotIdx + ".png");
							let snapShotPath = path.join(targetDir, "testSnapshot_" + snapShotIdx + ".png");
							try {
								fs.unlinkSync(snapShotPath);
							} catch (e) {}
							fs.writeFileSync(snapShotPath, fs.readFileSync(tmpPath));
						} catch (e) {
							console.log("error saving test-snapshot");
						}
					}
				}
			}
			evaluateTest(testData, recordetData, targetDir);

			const outJson = path.join(targetDir, "testData.json");
			fs.writeFileSync(outJson, JSON.stringify(testData));
			fs.unlinkSync(oldpath);
			res.end();
			console.log("saved test data", outJson);
		}
	});
});

app.post('/uploadFromFlash', function (req, res) {
	var data = Buffer.alloc(0);
	req.on('data', chunk => {
		data = Buffer.concat([data, chunk]);
	});
	req.on('end', () => {
		var testDataPath = path.join(testsDirectory, req.query.filePath);
		fs.writeFileSync(testDataPath, data);
		res.writeHead(200, "OK", { 'Content-Type': 'application/json' });
		res.end();
	});
});

app.post("/saveTestData", function (req, res) {
	console.log("saveTestData");
	var body = "";
	req.on('data', chunk => {
		body += chunk.toString();
	});
	req.on('end', () => {
		body = JSON.parse(body);
		var testDataPath = path.join(testsDirectory, "testData.json");
		try {
			if (fs.existsSync(testDataPath)) {
				let rawdata = fs.readFileSync(testDataPath);
				var rootObj = JSON.parse(rawdata);
				var obj = rootObj;
				if (!body.path) {
					console.log("IPathAction provides no path!");
					return;
				}
				for (var i = 0; i < body.path.length - 1; i++) {
					if (!obj[body.path[i]]) {
						console.log("IPathAction provides no valid path!");
						obj[body.path[i]] = {};
					}
					obj = obj[body.path[i]];
				}
				obj[body.path[body.path.length - 1]] = body.value;
				fs.writeFileSync(testDataPath, JSON.stringify(rootObj));
			}
		} catch (e) {
			console.log("COULD NOT READ testData.json file");
		}
	});
	res.end();
});

const listenPort = process.env.PORT || TestConfig.port;

function startServer() {
	return app.listen(listenPort, function () {
		console.log('Server running at http://127.0.0.1:' + listenPort + '/');
	});
}

if (!process.argv.includes('--watch')) {
	startServer();
} else {
	// yarn start: watch-build the TestPlayer (bin/) and the Author UI (ui/dist-author/) with Vite,
	// then serve on port 8080.
	const vite = path.join(__dirname, 'node_modules', 'vite', 'bin', 'vite.js');
	const watchers = [];
	let stopping = false;

	const stopWatchers = (code) => {
		if (stopping) return;
		stopping = true;
		for (const w of watchers) w.kill('SIGTERM');
		process.exit(code);
	};

	const runWatcher = (args) => {
		const child = spawn(process.execPath, args, { cwd: __dirname, stdio: 'inherit' });
		watchers.push(child);
		child.on('exit', (code) => stopWatchers(code || 0));
	};

	process.on('SIGINT', () => stopWatchers(0));
	process.on('SIGTERM', () => stopWatchers(0));

	// start from a clean dev build, like prebuild:dev
	fs.rmSync(path.join(__dirname, 'bin'), { recursive: true, force: true });

	runWatcher([vite, 'build', '--config', 'vite.config.player.ts', '--mode', 'development', '--watch']);
	runWatcher([vite, 'build', '--config', 'ui/vite.config.author.ts', '--watch']);

	const playerReady = path.join(__dirname, 'bin', 'index.html');
	const authorReady = path.join(__dirname, 'ui', 'dist-author', 'index.html');
	const timer = setInterval(() => {
		if (fs.existsSync(playerReady) && fs.existsSync(authorReady)) {
			clearInterval(timer);
			const server = startServer();
			// a busy port stops the watchers too
			server.on('error', (err) => {
				console.error(err.message);
				stopWatchers(1);
			});
		}
	}, 250);
}
