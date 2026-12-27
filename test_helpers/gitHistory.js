// Per-test run history read from committed tests/<swf>/<baseline>/testData.json files.
const { spawnSync } = require('child_process');

const MAX_ENTRIES = 50;
const TESTDATA_RE = /^tests\/([^\/]+)\/((?:FP|AwayFL)_\d+)\/testData\.json$/;

function git(root, args, input) {
	const r = spawnSync('git', args, { cwd: root, input, maxBuffer: 512 * 1024 * 1024 });
	if (r.error || r.status !== 0) return null;
	return r.stdout;
}

function isRepo(root) {
	const out = git(root, ['rev-parse', '--is-inside-work-tree']);
	return !!out && out.toString().trim() === 'true';
}

// Reads blobs by "<commit>:<path>" or sha. Returns array of Buffers or null.
function readBlobs(root, specs) {
	const out = [];
	if (!specs.length) return out;
	const buf = git(root, ['cat-file', '--batch'], specs.join('\n') + '\n');
	if (!buf) return specs.map(() => null);
	let p = 0;
	for (let i = 0; i < specs.length; i++) {
		const nl = buf.indexOf(10, p);
		if (nl < 0) { out.push(null); continue; }
		const header = buf.slice(p, nl).toString('utf-8');
		p = nl + 1;
		const m = / blob (\d+)$/.exec(header);
		if (!m) { out.push(null); continue; }
		const size = parseInt(m[1], 10);
		out.push(buf.slice(p, p + size));
		p += size + 1;
	}
	return out;
}

function parseJSON(buf) {
	if (!buf) return null;
	try {
		return JSON.parse(buf.toString('utf-8'));
	} catch (e) {
		return null;
	}
}

// Version tags (vX.Y.Z) with the commits reachable from each, oldest tag first.
function loadTags(root) {
	const out = git(root, ['for-each-ref', '--format=%(refname:short) %(*objectname) %(objectname)', 'refs/tags/v*']);
	const tags = [];
	if (!out) return tags;
	for (const line of out.toString('utf-8').split('\n')) {
		const parts = line.trim().split(' ');
		if (!/^v\d+(\.\d+)*$/.test(parts[0])) continue;
		tags.push({ name: parts[0], sha: parts[1] || parts[2] });
	}
	for (const t of tags) {
		const list = git(root, ['rev-list', t.sha]);
		t.commits = {};
		if (list) for (const sha of list.toString('utf-8').split('\n')) if (sha) t.commits[sha] = true;
	}
	tags.sort((a, b) => {
		const pa = a.name.slice(1).split('.').map(Number);
		const pb = b.name.slice(1).split('.').map(Number);
		for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
			const d = (pa[i] || 0) - (pb[i] || 0);
			if (d) return d;
		}
		return 0;
	});
	return tags;
}

// Oldest version tag containing the commit (the release this result shipped in).
function tagFor(tags, sha) {
	for (const t of tags) if (t.commits[sha]) return t.name;
	return null;
}

function awayflVersionFromLock(buf) {
	if (!buf) return null;
	const m = /"?@awayfl\/awayfl-player@[^:\n]*:\n\s+version:?\s+"?([^"\n]+)"?/.exec(buf.toString('utf-8'));
	return m ? m[1].trim() : null;
}

function summarize(data) {
	if (!data || typeof data !== 'object') return { result: 'unknown' };
	const result = data.result === 'success' ? 'success' : data.result === 'failed' ? 'failed' : 'unknown';
	const entry = { result };
	if (result !== 'success') {
		let error = typeof data.message === 'string' ? data.message.trim() : '';
		if (!error) {
			const failed = [];
			for (const f of data.frames || []) {
				for (const m of f.messages || []) {
					if (typeof m === 'string' && /#FAILED$/.test(m)) failed.push(m.replace(/#FAILED$/, ''));
				}
			}
			if (failed.length) error = failed.join(', ') + ' failed';
		}
		if (error) entry.error = error.length > 200 ? error.slice(0, 197) + '...' : error;
	}
	return entry;
}

// Commits (newest first) on HEAD that touched testData.json, with the changed files.
function listCommits(root, pathspecs, limit) {
	const args = ['log', '--format=%x01%H%x09%cI%x09%s', '--name-status', '--no-renames', '-m', '--first-parent'];
	if (limit) args.push('-n', String(limit));
	args.push('HEAD', '--', ...pathspecs);
	const out = git(root, args);
	if (!out) return [];
	const commits = [];
	let cur = null;
	for (const line of out.toString('utf-8').split('\n')) {
		if (line.startsWith('\x01')) {
			const [sha, date, ...rest] = line.slice(1).split('\t');
			cur = { sha, date, subject: rest.join('\t'), files: [] };
			commits.push(cur);
			continue;
		}
		const m = /^([AMD])\t(.+)$/.exec(line);
		if (cur && m && m[1] !== 'D') cur.files.push(m[2]);
	}
	return commits;
}

function buildEntries(root, commits, filter) {
	const tags = loadTags(root);
	const specs = [];
	const wanted = [];
	for (const c of commits) {
		for (const f of c.files) {
			const m = TESTDATA_RE.exec(f);
			if (!m) continue;
			if (filter && !filter(m[1], m[2])) continue;
			specs.push(c.sha + ':' + f);
			wanted.push({ commit: c, swf: m[1], baseline: m[2] });
		}
	}
	const blobs = readBlobs(root, specs);
	const lockSpecs = [];
	const lockCommits = [];
	for (const c of commits) {
		if (lockCommits.indexOf(c) < 0) lockCommits.push(c);
	}
	for (const c of lockCommits) lockSpecs.push(c.sha + ':yarn.lock');
	const locks = readBlobs(root, lockSpecs);
	const versions = {};
	lockCommits.forEach((c, i) => { versions[c.sha] = awayflVersionFromLock(locks[i]); });

	const bySwf = {};
	wanted.forEach((w, i) => {
		const data = parseJSON(blobs[i]);
		if (!data) return;
		const c = w.commit;
		const entry = {
			commit: c.sha.slice(0, 7),
			date: c.date,
			version: tagFor(tags, c.sha),
			awayflVersion: versions[c.sha] || null,
			commitMessage: c.subject,
			baseline: w.baseline,
			...summarize(data),
		};
		if (!bySwf[w.swf]) bySwf[w.swf] = [];
		bySwf[w.swf].push(entry);
	});
	return bySwf;
}

/**
 * History for one test, newest first. baseline is optional (all baselines if omitted).
 * Returns [] outside a git repo or on git errors.
 */
function getTestHistory(root, swf, baseline, limit) {
	try {
		if (!isRepo(root)) return [];
		const specs = baseline
			? ['tests/' + swf + '/' + baseline + '/testData.json']
			: ['tests/' + swf + '/'];
		// extra commits so deletions/other files in the folder do not cut the list short
		const commits = listCommits(root, specs, (limit || MAX_ENTRIES) * 3);
		const bySwf = buildEntries(root, commits, (s, b) => s === swf && (!baseline || b === baseline));
		return (bySwf[swf] || []).slice(0, limit || MAX_ENTRIES);
	} catch (e) {
		return [];
	}
}

/**
 * History for every test in one pass: { [swf]: entry[] }, newest first.
 */
function getAllHistory(root, limit) {
	try {
		if (!isRepo(root)) return {};
		const commits = listCommits(root, ['tests/'], 0);
		const bySwf = buildEntries(root, commits, null);
		for (const swf of Object.keys(bySwf)) bySwf[swf] = bySwf[swf].slice(0, limit || MAX_ENTRIES);
		return bySwf;
	} catch (e) {
		return {};
	}
}

module.exports = { getTestHistory, getAllHistory };
