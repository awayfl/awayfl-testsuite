#!/usr/bin/env node
// Builds the static gh-pages bundle in dist-pages/ (schemaVersion 1).
//
//   node scripts/build-gh-pages.js [--jest-results <jest --json output>] [--clean]
//
// --clean deletes testData.json, testSnapshot_*.png and screenshotDiff_*.png before a run.
// --jest-results marks tests that timed out or crashed in Jest as "error".
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { execSync } = require('child_process');
const { getActiveBaseline, listRecordingFolders } = require('../test_helpers/baseline');
const { getAllHistory } = require('../test_helpers/gitHistory');

const root = path.join(__dirname, '..');
const out = path.join(root, 'dist-pages');
const testsRoot = path.join(root, 'tests');
const srcRoot = path.join(root, 'src', 'tests');

const args = process.argv.slice(2);
const opt = (name) => {
	const i = args.indexOf(name);
	return i >= 0 ? args[i + 1] : null;
};

function readJSON(file) {
	try {
		return JSON.parse(fs.readFileSync(file, 'utf-8'));
	} catch (e) {
		return null;
	}
}
function copyDir(from, to) {
	if (fs.existsSync(from)) fs.cpSync(from, to, { recursive: true });
}
function git(cmd) {
	try {
		return execSync('git ' + cmd, { cwd: root, stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim();
	} catch (e) {
		return '';
	}
}

// ---------- test discovery ----------

function listActiveBaselines() {
	const found = [];
	if (!fs.existsSync(testsRoot)) return found;
	for (const name of fs.readdirSync(testsRoot).sort()) {
		if (name.startsWith('.') || name.startsWith('_')) continue;
		const testDir = path.join(testsRoot, name);
		if (!fs.statSync(testDir).isDirectory()) continue;
		const swfSettings = readJSON(path.join(testDir, 'settings.json')) || {};
		const baseline = getActiveBaseline(testDir, unwrapSettings(swfSettings));
		if (!baseline) continue;
		found.push({ swfId: name, testName: baseline, dir: path.join(testDir, baseline), testDir });
	}
	return found;
}

function cleanOutputs() {
	let n = 0;
	if (!fs.existsSync(testsRoot)) return;
	for (const name of fs.readdirSync(testsRoot).sort()) {
		if (name.startsWith('.') || name.startsWith('_')) continue;
		const testDir = path.join(testsRoot, name);
		if (!fs.statSync(testDir).isDirectory()) continue;
		for (const rec of listRecordingFolders(testDir)) {
			const dir = path.join(testDir, rec);
			for (const f of fs.readdirSync(dir)) {
				if (f == 'testData.json' || /^(testSnapshot_|screenshotDiff_).*\.png$/.test(f)) {
					fs.unlinkSync(path.join(dir, f));
					n++;
				}
			}
		}
	}
	console.log('cleaned ' + n + ' test output files');
}

// ---------- SWF header ----------

function readRect(buf, offset) {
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
		const raw = fs.readFileSync(file);
		const sig = raw.slice(0, 3).toString('latin1');
		const swfVersion = raw[3];
		let body;
		if (sig == 'FWS') body = raw.slice(8);
		else if (sig == 'CWS') body = zlib.inflateSync(raw.slice(8));
		else if (sig == 'ZWS') body = null;
		if (!body) return null;
		const rect = readRect(body, 0);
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
		return { asVersion, swfVersion, frameRate, width: rect.width, height: rect.height };
	} catch (e) {
		return null;
	}
}

// ---------- helpers ----------

function unwrapSettings(s) {
	if (s && s.settings && typeof s.settings == 'object') return s.settings;
	return s || {};
}
function tagsFor(settings) {
	return Array.isArray(settings.tags) && settings.tags.length ? settings.tags.slice() : [];
}
function emptyCounts() {
	return { total: 0, passed: 0, failed: 0, error: 0, untested: 0 };
}
function addCount(c, status) {
	c.total++;
	c[status]++;
}
function isoDate(d) {
	if (!d) return undefined;
	const str = String(d).trim();
	const dottedMatch = /^(\d{1,2})\.(\d{1,2})\.(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?$/.exec(str);
	const m = dottedMatch || /^(\d{1,2})\/(\d{1,2})\/(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM)?$/i.exec(str);
	if (m) {
		const a = +m[1], b = +m[2];
		let day, month;
		if (dottedMatch) { day = a; month = b; }
		else if (m[7]) { month = a; day = b; }
		else if (b > 12) { month = a; day = b; }
		else { day = a; month = b; }
		let h = +m[4];
		if (m[7]) h = (h % 12) + (m[7].toUpperCase() == 'PM' ? 12 : 0);
		const t = new Date(+m[3], month - 1, day, h, +m[5], +(m[6] || 0));
		if (!isNaN(t.getTime())) return t.toISOString();
	}
	const t = Date.parse(d);
	return isNaN(t) ? d : new Date(t).toISOString();
}

// Jest --json results: map "<swf>/<test>" -> assertion status / failure
function readJestResults(file) {
	const map = {};
	const json = file ? readJSON(file) : null;
	if (!json) return map;
	for (const suite of json.testResults || []) {
		for (const a of suite.assertionResults || []) {
			const title = (a.ancestorTitles || []).find((t) => /[\\\/]tests[\\\/]/.test(t));
			if (!title) continue;
			const id = title.split(/[\\\/]tests[\\\/]/).pop().replace(/\\/g, '/');
			map[id] = { status: a.status, message: (a.failureMessages || [])[0] || '' };
		}
	}
	return map;
}

// ---------- frame diffs ----------

function frameDiffs(recorded, tested) {
	const rec = (recorded && recorded.frames) || [];
	const tst = (tested && tested.frames) || [];
	const n = Math.max(rec.length, tst.length);
	const frames = [];
	for (let i = 0; i < n; i++) {
		const rf = rec[i], tf = tst[i];
		const rm = (rf && rf.messages) || [], tm = (tf && tf.messages) || [];
		const messages = [];
		for (let m = 0; m < Math.max(rm.length, tm.length); m++) {
			const r = m < rm.length ? rm[m] : null;
			const t = m < tm.length ? tm[m] : null;
			const msg = { recorded: r, tested: t, match: r !== null && t !== null && r.replace(/#FAILED$/, '') == t };
			if (typeof r == 'string' && r.indexOf('AWAYFLTEST SNAPSHOT ') == 0)
				msg.snapshot = parseInt(r.replace('AWAYFLTEST SNAPSHOT ', ''), 10);
			messages.push(msg);
		}
		frames.push({
			recordedFrameIdx: rf ? rf.frameIdx : null,
			testedFrameIdx: tf ? tf.frameIdx : null,
			match: !!rf && !!tf && rf.frameIdx == tf.frameIdx && messages.every((x) => x.match),
			messages,
		});
	}
	return frames;
}

// ---------- main ----------

function build() {
	const started = Date.now();
	fs.rmSync(out, { recursive: true, force: true });
	fs.mkdirSync(path.join(out, 'data', 'tests'), { recursive: true });
	fs.writeFileSync(path.join(out, '.nojekyll'), '');

	// player
	copyDir(path.join(root, 'bin'), path.join(out, 'player'));

	// status UI: built ui/dist-status, otherwise fallback page
	const statusDir = path.join(root, 'ui', 'dist-status');
	if (fs.existsSync(path.join(statusDir, 'index.html'))) {
		copyDir(statusDir, out);
	} else {
		fs.writeFileSync(path.join(out, 'index.html'), fallbackHTML());
	}

	const jestResults = readJestResults(opt('--jest-results'));
	const summary = Object.assign(emptyCounts(), { swfs: 0, byCategory: {}, byAsVersion: {}, byTag: {} });
	const tags = {};
	const swfs = {};
	const tests = [];
	const historyStarted = Date.now();
	const history = getAllHistory(root);
	console.log('git history: ' + Object.keys(history).length + ' tests in ' + (Date.now() - historyStarted) + 'ms');

	for (const { swfId, testName, dir, testDir } of listActiveBaselines()) {
		const id = swfId + '/' + testName;
		const recorded = readJSON(path.join(dir, 'recordetData.json'));
		let tested = readJSON(path.join(dir, 'testData.json'));
		const swfSettings = readJSON(path.join(testDir, 'settings.json')) || {};
		const swfLevel = unwrapSettings(swfSettings);
		const settings = Object.assign({}, unwrapSettings(recorded.settings), swfLevel);
		const tagList = tagsFor(swfLevel);

		const swfFile = path.join(srcRoot, swfId + '.swf');
		const header = parseSWFHeader(swfFile);
		const recInfos = recorded.swfInfos || null;
		const asVersion = header && header.asVersion !== null ? header.asVersion : (recInfos ? recInfos.asVersion : null);

		// status
		let status, message;
		const jr = jestResults[id];
		const jestFailed = jr && jr.status == 'failed';
		const crashed = jestFailed && /Exceeded timeout|Protocol error|page crashed|Target closed|Session closed|Navigation/i.test(jr.message);
		if (crashed) {
			status = 'error';
			tested = null;
			message = /Exceeded timeout/i.test(jr.message) ? 'test timed out' : jr.message.split('\n')[0];
		} else if (tested) {
			status = tested.result == 'success' ? 'passed' : 'failed';
		} else {
			status = jestFailed ? 'error' : 'untested';
			if (jestFailed) message = jr.message.split('\n')[0];
		}
		if (!message && tested && tested.result != 'success') message = tested.message;
		if (!message && status == 'error' && jr) message = jr.message.split('\n')[0];

		// snapshots
		const snapshots = [];
		const recFrames = recorded.frames || [];
		const testedMessages = ((tested && tested.frames) || []).reduce((all, f) => all.concat(f.messages || []), []);
		for (const f of recFrames) {
			for (const m of f.messages || []) {
				if (typeof m != 'string' || m.indexOf('AWAYFLTEST SNAPSHOT ') != 0) continue;
				const idx = parseInt(m.replace('AWAYFLTEST SNAPSHOT ', ''), 10);
				const base = 'recordetSnapshot_' + idx + '.png';
				const actual = 'testSnapshot_' + idx + '.png';
				const diff = 'screenshotDiff_' + idx + '.png';
				const hasActual = !!tested && fs.existsSync(path.join(dir, actual));
				let st;
				if (!tested || !hasActual) st = 'missing';
				else if (testedMessages.indexOf('AWAYFLTEST SNAPSHOT ' + idx + '#FAILED') >= 0) st = 'failed';
				else st = 'passed';
				const failed = st == 'failed' && fs.existsSync(path.join(dir, diff));
				snapshots.push({
					index: idx,
					frameIdx: f.frameIdx,
					baseline: fs.existsSync(path.join(dir, base)) ? 'data/tests/' + id + '/' + base : null,
					actual: hasActual ? 'data/tests/' + id + '/' + actual : null,
					diff: failed ? 'data/tests/' + id + '/' + diff : null,
					status: st,
				});
				const destDir = path.join(out, 'data', 'tests', id);
				fs.mkdirSync(destDir, { recursive: true });
				for (const [src, keep] of [[base, true], [actual, true], [diff, failed]]) {
					if (keep && fs.existsSync(path.join(dir, src))) fs.copyFileSync(path.join(dir, src), path.join(destDir, src));
				}
			}
		}

		const preview = 'player/index.html?swf=' + swfId;
		const detail = {
			schemaVersion: 1,
			id,
			swfId,
			status,
			settings,
			recorded: { player: recorded.player, date: recorded.date, durationMs: recorded.duration, swfInfos: recInfos },
			tested: tested ? { player: tested.player, date: tested.date, durationMs: tested.duration, swfInfos: tested.swfInfos || null } : null,
			swfInfos: { recorded: recInfos, tested: tested ? (tested.swfInfos || null) : null, header },
			frames: frameDiffs(recorded, tested),
			snapshots,
			preview,
		};
		if (message) detail.message = message;
		if (recorded.events && Object.keys(recorded.events).length) detail.events = recorded.events;
		detail.history = history[swfId] || [];
		const detailPath = path.join(out, 'data', 'tests', id + '.json');
		fs.mkdirSync(path.dirname(detailPath), { recursive: true });
		fs.writeFileSync(detailPath, JSON.stringify(detail, null, '\t'));

		const t = {
			id,
			swfId,
			name: testName,
			category: '',
			tags: tagList,
			recordedWith: recorded.player == 'flashplayer' ? 'flashplayer' : 'awayfl',
			status,
			asVersion,
			onlyTraces: !!unwrapSettings(recorded.settings).onlyTraces,
			frames: { recorded: recFrames.length, tested: tested && tested.frames ? tested.frames.length : 0 },
			snapshots: { total: snapshots.length, failed: snapshots.filter((s) => s.status == 'failed').length },
			detail: 'data/tests/' + id + '.json',
			preview,
		};
		if (message) t.message = message;
		if (recorded.date) t.recordedAt = isoDate(recorded.date);
		if (tested && tested.date) t.testedAt = isoDate(tested.date);
		if (tested && typeof tested.duration == 'number') t.durationMs = tested.duration;
		tests.push(t);

		if (!swfs[swfId]) {
			const meta = header
				? Object.assign({}, header, { source: 'swfHeader' })
				: recInfos ? { asVersion: recInfos.asVersion, swfVersion: recInfos.swfVersion, frameRate: recInfos.frameRate, width: recInfos.width, height: recInfos.height, source: 'recorded' }
				: { asVersion: null, swfVersion: null, frameRate: null, width: null, height: null, source: 'recorded' };
			swfs[swfId] = {
				id: swfId,
				name: swfId,
				category: '',
				tags: tagList,
				swf: 'player/tests/' + swfId + '.swf',
				meta,
				settings: Object.assign({}, swfLevel),
				tests: [],
				activeBaseline: testName,
				preview,
				counts: emptyCounts(),
			};
			if (fs.existsSync(swfFile)) swfs[swfId].swfBytes = fs.statSync(swfFile).size;
		}
		swfs[swfId].tests.push(testName);
		addCount(swfs[swfId].counts, status);

		const av = asVersion === null ? 'unknown' : String(asVersion);
		if (!summary.byAsVersion[av]) summary.byAsVersion[av] = emptyCounts();
		addCount(summary.byAsVersion[av], status);
		for (const tag of tagList) {
			if (!tags[tag]) tags[tag] = { name: tag, counts: emptyCounts() };
			addCount(tags[tag].counts, status);
			if (!summary.byTag[tag]) summary.byTag[tag] = emptyCounts();
			addCount(summary.byTag[tag], status);
		}
		addCount(summary, status);
	}
	summary.swfs = Object.keys(swfs).length;

	const packages = {};
	const pkg = readJSON(path.join(root, 'package.json')) || {};
	for (const dep of Object.keys(pkg.dependencies || {})) {
		if (/^@(awayjs|awayfl)\//.test(dep)) {
			const d = readJSON(path.join(root, 'node_modules', dep, 'package.json'));
			if (d) packages[dep] = d.version;
		}
	}

	const manifest = {
		schemaVersion: 1,
		generatedAt: new Date().toISOString(),
		run: {
			id: process.env.GITHUB_RUN_ID || String(started),
			branch: process.env.GITHUB_REF_NAME || git('rev-parse --abbrev-ref HEAD'),
			commit: process.env.GITHUB_SHA || git('rev-parse HEAD'),
			trigger: process.env.GITHUB_EVENT_NAME || 'local',
			durationMs: Date.now() - started,
			packages,
		},
		summary,
		categories: [],
		tags: Object.values(tags).sort((a, b) => a.name < b.name ? -1 : 1),
		swfs: Object.values(swfs),
		tests,
		player: { url: 'player/index.html' },
	};
	if (process.env.GITHUB_SERVER_URL && process.env.GITHUB_REPOSITORY && process.env.GITHUB_RUN_ID)
		manifest.run.url = process.env.GITHUB_SERVER_URL + '/' + process.env.GITHUB_REPOSITORY + '/actions/runs/' + process.env.GITHUB_RUN_ID;
	fs.writeFileSync(path.join(out, 'data', 'manifest.json'), JSON.stringify(manifest));
	console.log('wrote dist-pages: ' + tests.length + ' tests, ' + summary.swfs + ' swfs', JSON.stringify({ passed: summary.passed, failed: summary.failed, error: summary.error, untested: summary.untested }));
}

function fallbackHTML() {
	return '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">\n<title>AwayFL TestSuite status</title>\n<style>\nbody{font-family:sans-serif;margin:20px;color:#222}table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #ddd;padding:4px 8px;text-align:left}\n.passed{color:#090}.failed,.error{color:#c00}.untested{color:#888}\n</style>\n</head>\n<body>\n<h1>AwayFL TestSuite status</h1>\n<div id="summary"></div>\n<p><input id="q" placeholder="filter tests" style="width:300px"></p>\n<table><thead><tr><th>test</th><th>status</th><th>tags</th><th>message</th><th></th></tr></thead><tbody id="rows"></tbody></table>\n<script>\nfetch("data/manifest.json").then(r => r.json()).then(m => {\n  const s = m.summary;\n  document.getElementById("summary").textContent = s.total + " tests: " + s.passed + " passed, " + s.failed + " failed, " + s.error + " error, " + s.untested + " untested (commit " + m.run.commit.slice(0, 8) + ")";\n  const rows = document.getElementById("rows");\n  const render = (q) => {\n    rows.innerHTML = "";\n    for (const t of m.tests) {\n      const hay = (t.id + " " + t.tags.join(" ") + " " + t.status).toLowerCase();\n      if (q && !hay.includes(q)) continue;\n      const tr = document.createElement("tr");\n      tr.innerHTML = "<td></td><td class=\\"" + t.status + "\\"></td><td></td><td></td><td><a>preview</a></td>";\n      const td = tr.children;\n      td[0].textContent = t.id; td[1].textContent = t.status; td[2].textContent = t.tags.join(", "); td[3].textContent = t.message || "";\n      td[4].firstChild.href = t.preview;\n      rows.appendChild(tr);\n    }\n  };\n  document.getElementById("q").oninput = (e) => render(e.target.value.toLowerCase());\n  render("");\n});\n</script>\n</body>\n</html>\n';
}

if (args.includes('--clean')) cleanOutputs();
else build();
