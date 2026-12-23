const fs = require('fs');
const path = require('path');

function numericSuffix(name, prefix) {
	if (!name.startsWith(prefix)) return -1;
	const n = parseInt(name.slice(prefix.length), 10);
	return Number.isNaN(n) ? -1 : n;
}

function listRecordingFolders(testDir) {
	if (!fs.existsSync(testDir)) return [];
	return fs.readdirSync(testDir)
		.filter((name) => {
			if (name.startsWith('.') || name.startsWith('_')) return false;
			const p = path.join(testDir, name);
			return fs.lstatSync(p).isDirectory() && fs.existsSync(path.join(p, 'recordetData.json'));
		})
		.sort();
}

/**
 * Parses a recordetData.json date. Known formats:
 * ISO ("2026-12-22T19:00:00.000Z"), "23/12/2026, 01:28:37" (day/month),
 * "12/18/2026, 9:03:24 PM" (month/day), "13.7.2020, 03:47:40" (day.month).
 * Returns ms since epoch, or null if it cannot be parsed.
 */
function parseRecordedDate(value) {
	if (!value) return null;
	const str = String(value).trim();
	const dotted = /^(\d{1,2})\.(\d{1,2})\.(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?$/.exec(str);
	const m = dotted || /^(\d{1,2})\/(\d{1,2})\/(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM)?$/i.exec(str);
	if (m) {
		const a = +m[1], b = +m[2];
		let day, month;
		if (dotted || (!m[7] && a > 12)) { day = a; month = b; }
		else if (m[7] || b > 12) { month = a; day = b; }
		else { day = a; month = b; }
		let h = +m[4];
		if (m[7]) h = (h % 12) + (m[7].toUpperCase() === 'PM' ? 12 : 0);
		const t = new Date(+m[3], month - 1, day, h, +m[5], +(m[6] || 0)).getTime();
		return Number.isNaN(t) ? null : t;
	}
	const t = Date.parse(str);
	return Number.isNaN(t) ? null : t;
}

/** Recording time of a folder: parsed recordetData.json date, else its mtime. */
function recordingTime(testDir, folder) {
	const file = path.join(testDir, folder, 'recordetData.json');
	try {
		const t = parseRecordedDate(JSON.parse(fs.readFileSync(file, 'utf-8')).date);
		if (t !== null) return t;
	} catch (e) {}
	try {
		return fs.statSync(file).mtimeMs;
	} catch (e) {
		return 0;
	}
}

/**
 * Returns the active baseline folder name for a test directory:
 * 1. settings.baseline if set and valid (contains recordetData.json)
 * 2. The most recently recorded folder (FP_* or AwayFL_*), by recordetData.json date
 * 3. null if no recording exists
 * Recording a baseline writes settings.baseline, so a new recording of either
 * player becomes the active baseline.
 */
function getActiveBaseline(testDir, settings) {
	const folders = listRecordingFolders(testDir);
	if (!folders.length) return null;

	const explicit = settings && typeof settings.baseline === 'string' ? settings.baseline.trim() : '';
	if (explicit && folders.includes(explicit)) {
		return explicit;
	}

	let best = null;
	let bestTime = -Infinity;
	for (const folder of folders) {
		const t = recordingTime(testDir, folder);
		if (t > bestTime) {
			best = folder;
			bestTime = t;
		}
	}
	return best;
}

/**
 * Sets settings.baseline in testDir/settings.json to folderName, keeping other settings.
 * Keeps tab indentation and the trailing newline of an existing file.
 */
function setActiveBaseline(testDir, folderName) {
	const settingsPath = path.join(testDir, 'settings.json');
	let raw = null;
	let settings = {};
	if (fs.existsSync(settingsPath)) {
		raw = fs.readFileSync(settingsPath, 'utf-8');
		try {
			settings = JSON.parse(raw);
		} catch (e) {
			console.log('could not parse settings, not updating baseline', settingsPath, e.message);
			return false;
		}
		if (!settings || typeof settings !== 'object' || Array.isArray(settings)) return false;
		if (settings.baseline === folderName) return true;
	}
	settings.baseline = folderName;
	let indent = '\t';
	const m = raw && /\n([ \t]+)"/.exec(raw);
	if (m) indent = m[1];
	let out = JSON.stringify(settings, null, indent);
	if (!raw || /\n$/.test(raw)) out += '\n';
	fs.writeFileSync(settingsPath, out);
	return true;
}

/**
 * Returns the recording folder name to write to for a given prefix ("FP_" or "AwayFL_").
 * Re-recording overwrites the existing folder for that player type (preserving its name,
 * e.g. FP_0 / FP_1 / AwayFL_0 / AwayFL_1) instead of creating FP_N+1 / AwayFL_N+1.
 * Clears stale files inside the reused folder so old testData.json or snapshots never linger.
 * The other player's recording folder is kept.
 */
function prepareRecordingFolder(testDir, prefix) {
	fs.mkdirSync(testDir, { recursive: true });
	const existing = fs.readdirSync(testDir)
		.filter((name) => {
			if (!name.startsWith(prefix)) return false;
			const p = path.join(testDir, name);
			return fs.lstatSync(p).isDirectory();
		})
		.sort((a, b) => {
			const diff = numericSuffix(b, prefix) - numericSuffix(a, prefix);
			return diff !== 0 ? diff : (a < b ? 1 : -1);
		});

	const folderName = existing.length ? existing[0] : prefix + '0';
	const folderPath = path.join(testDir, folderName);

	if (fs.existsSync(folderPath)) {
		for (const f of fs.readdirSync(folderPath)) {
			fs.rmSync(path.join(folderPath, f), { recursive: true, force: true });
		}
	} else {
		fs.mkdirSync(folderPath, { recursive: true });
	}
	return { folderName, folderPath };
}

module.exports = {
	listRecordingFolders,
	getActiveBaseline,
	setActiveBaseline,
	prepareRecordingFolder,
	parseRecordedDate,
};
