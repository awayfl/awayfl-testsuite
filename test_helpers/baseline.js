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

function latestWithPrefix(folders, prefix) {
	const matching = folders.filter((n) => n.startsWith(prefix));
	if (!matching.length) return null;
	matching.sort((a, b) => {
		const diff = numericSuffix(b, prefix) - numericSuffix(a, prefix);
		return diff !== 0 ? diff : (a < b ? 1 : -1);
	});
	return matching[0];
}

/**
 * Returns the active baseline folder name for a test directory:
 * 1. settings.baseline if set and valid (contains recordetData.json)
 * 2. Latest FP_* recording if present
 * 3. Latest AwayFL_* recording if present
 * 4. First remaining recording folder, or null if none exist
 */
function getActiveBaseline(testDir, settings) {
	const folders = listRecordingFolders(testDir);
	if (!folders.length) return null;

	const explicit = settings && typeof settings.baseline === 'string' ? settings.baseline.trim() : '';
	if (explicit && folders.includes(explicit)) {
		return explicit;
	}

	return latestWithPrefix(folders, 'FP_')
		|| latestWithPrefix(folders, 'AwayFL_')
		|| folders[0];
}

/**
 * Returns the recording folder name to write to for a given prefix ("FP_" or "AwayFL_").
 * Re-recording overwrites the existing folder for that player type (preserving its name,
 * e.g. FP_0 / FP_1 / AwayFL_0 / AwayFL_1) instead of creating FP_N+1 / AwayFL_N+1.
 * Clears stale files inside the reused folder so old testData.json or snapshots never linger.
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
	prepareRecordingFolder,
};
