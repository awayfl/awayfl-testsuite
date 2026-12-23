#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { execSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const UI_DIR = path.resolve(__dirname, '..');
const REPO_ROOT = path.resolve(UI_DIR, '..');

function parseArgs(argv) {
  const args = { out: path.join(UI_DIR, 'public', 'data'), synthetic: 0 };
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === '--out' && argv[i + 1]) {
      args.out = path.resolve(argv[++i]);
    } else if (argv[i] === '--synthetic' && argv[i + 1]) {
      args.synthetic = parseInt(argv[++i], 10) || 0;
    }
  }
  return args;
}

function emptyCounts() {
  return { total: 0, passed: 0, failed: 0, error: 0, untested: 0 };
}

function addCount(c, status) {
  c.total += 1;
  c[status] += 1;
}

// Same rule as test_helpers/baseline.js: settings.baseline if present, else latest FP_*, else latest AwayFL_*.
function pickActiveBaseline(testDir, settings) {
  if (!fs.existsSync(testDir)) return null;
  const folders = fs
    .readdirSync(testDir)
    .filter((n) => !n.startsWith('.') && !n.startsWith('_'))
    .filter((n) => {
      const p = path.join(testDir, n);
      return fs.lstatSync(p).isDirectory() && fs.existsSync(path.join(p, 'recordetData.json'));
    })
    .sort();
  if (!folders.length) return null;
  const explicit = typeof settings.baseline === 'string' ? settings.baseline.trim() : '';
  if (explicit && folders.includes(explicit)) return explicit;
  const latest = (prefix) => {
    const m = folders.filter((n) => n.startsWith(prefix));
    if (!m.length) return null;
    m.sort((a, b) => (parseInt(a.slice(prefix.length), 10) || 0) - (parseInt(b.slice(prefix.length), 10) || 0) || a.localeCompare(b));
    return m[m.length - 1];
  };
  return latest('FP_') || latest('AwayFL_') || folders[0];
}

function unwrapSettings(raw) {
  if (!raw || typeof raw !== 'object') return {};
  if (raw.settings && typeof raw.settings === 'object' && !Array.isArray(raw.settings)) {
    return { ...raw.settings };
  }
  return { ...raw };
}

function normalizeTagSlug(raw) {
  return String(raw)
    .trim()
    .toLowerCase()
    .replace(/[\s\-]+/g, '_')
    .replace(/[^a-z0-9_]/g, '')
    .replace(/_+/g, '_')
    .replace(/^_+|_+$/g, '');
}

function normalizeTags(raw) {
  if (!Array.isArray(raw)) return [];
  const seen = new Set();
  const out = [];
  for (const item of raw) {
    if (typeof item !== 'string') continue;
    const slug = normalizeTagSlug(item);
    if (slug && !seen.has(slug)) {
      seen.add(slug);
      out.push(slug);
    }
  }
  return out;
}

function parseSwfHeader(filePath) {
  try {
    const buf = fs.readFileSync(filePath);
    if (buf.length < 8) return null;
    const sig = buf.subarray(0, 3).toString('ascii');
    const swfVersion = buf[3];
    let body;
    if (sig === 'FWS') {
      body = buf.subarray(8);
    } else if (sig === 'CWS') {
      body = zlib.inflateSync(buf.subarray(8));
    } else {
      return null;
    }

    const nbits = body[0] >> 3;
    const readBits = (bitPos, count) => {
      let val = 0;
      for (let k = 0; k < count; k++) {
        const byteIdx = (bitPos + k) >> 3;
        const bitIdx = 7 - ((bitPos + k) & 7);
        val = (val << 1) | ((body[byteIdx] >> bitIdx) & 1);
      }
      // signed
      if (count > 0 && (val & (1 << (count - 1)))) {
        val -= 1 << count;
      }
      return val;
    };

    const xmin = readBits(5, nbits);
    const xmax = readBits(5 + nbits, nbits);
    const ymin = readBits(5 + nbits * 2, nbits);
    const ymax = readBits(5 + nbits * 3, nbits);
    const rectBytes = Math.ceil((5 + nbits * 4) / 8);
    const frameRate = body[rectBytes + 1];

    let as3 = false;
    let offset = rectBytes + 4;
    while (offset + 2 <= body.length) {
      const header = body.readUInt16LE(offset);
      offset += 2;
      const code = header >> 6;
      let len = header & 0x3f;
      if (len === 0x3f) {
        if (offset + 4 > body.length) break;
        len = body.readUInt32LE(offset);
        offset += 4;
      }
      if (code === 69 && offset < body.length) {
        as3 = Boolean(body[offset] & 0x08);
        break;
      }
      if (code === 0) break;
      offset += len;
    }

    return {
      swfVersion,
      frameRate,
      width: Math.round((xmax - xmin) / 20),
      height: Math.round((ymax - ymin) / 20),
      asVersion: as3 ? 3 : 2,
    };
  } catch {
    return null;
  }
}

function walkSwfs(dir, rootDir, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const name of fs.readdirSync(dir)) {
    const full = path.join(dir, name);
    const stat = fs.lstatSync(full);
    if (stat.isDirectory()) {
      walkSwfs(full, rootDir, out);
    } else if (name.endsWith('.swf')) {
      const rel = path.relative(rootDir, full).replace(/\\/g, '/').replace(/\.swf$/, '');
      out.push({ id: rel, fullPath: full, size: stat.size });
    }
  }
  return out;
}

function buildFrameDiffs(recFrames, testFrames, relAssetPrefix, testDir, outAssetDir) {
  const maxLen = Math.max(recFrames.length, testFrames ? testFrames.length : 0);
  const frames = [];
  const snapshots = new Map();

  for (let i = 0; i < maxLen; i++) {
    const rf = recFrames[i];
    const tf = testFrames ? testFrames[i] : undefined;
    const recMsgs = rf?.messages || [];
    const testMsgs = tf?.messages || [];
    const mLen = Math.max(recMsgs.length, testMsgs.length);
    const messages = [];
    let frameMatch = Boolean(rf && tf && rf.frameIdx === tf.frameIdx && recMsgs.length === testMsgs.length);

    for (let m = 0; m < mLen; m++) {
      const rm = m < recMsgs.length ? recMsgs[m] : null;
      const tm = m < testMsgs.length ? testMsgs[m] : null;
      let snapIdx;

      if (rm && rm.startsWith('AWAYFLTEST SNAPSHOT ')) {
        const idx = Number(rm.replace('AWAYFLTEST SNAPSHOT ', '').replace('#FAILED', ''));
        if (!Number.isNaN(idx)) {
          snapIdx = idx;
          const failed = Boolean(tm && tm.includes('#FAILED'));
          const baseSrc = path.join(testDir, `recordetSnapshot_${idx}.png`);
          const actSrc = path.join(testDir, `testSnapshot_${idx}.png`);
          const diffSrc = path.join(testDir, `screenshotDiff_${idx}.png`);

          let baseline = null;
          let actual = null;
          let diff = null;

          if (fs.existsSync(baseSrc)) {
            fs.mkdirSync(outAssetDir, { recursive: true });
            fs.copyFileSync(baseSrc, path.join(outAssetDir, `recordetSnapshot_${idx}.png`));
            baseline = `${relAssetPrefix}/recordetSnapshot_${idx}.png`;
          }
          if (fs.existsSync(actSrc)) {
            fs.mkdirSync(outAssetDir, { recursive: true });
            fs.copyFileSync(actSrc, path.join(outAssetDir, `testSnapshot_${idx}.png`));
            actual = `${relAssetPrefix}/testSnapshot_${idx}.png`;
          }
          if (failed && fs.existsSync(diffSrc)) {
            fs.mkdirSync(outAssetDir, { recursive: true });
            fs.copyFileSync(diffSrc, path.join(outAssetDir, `screenshotDiff_${idx}.png`));
            diff = `${relAssetPrefix}/screenshotDiff_${idx}.png`;
          }

          snapshots.set(idx, {
            index: idx,
            frameIdx: rf?.frameIdx ?? null,
            baseline,
            actual,
            diff,
            status: !actual ? 'missing' : failed ? 'failed' : 'passed',
          });
        }
      }

      const msgMatch = rm !== null && tm !== null && rm === tm && !tm.includes('#FAILED');
      if (!msgMatch) frameMatch = false;
      messages.push({
        recorded: rm,
        tested: tm,
        match: msgMatch,
        ...(snapIdx !== undefined ? { snapshot: snapIdx } : {}),
      });
    }

    frames.push({
      recordedFrameIdx: rf ? rf.frameIdx : null,
      testedFrameIdx: tf ? tf.frameIdx : null,
      match: frameMatch,
      messages,
    });
  }

  return {
    frames,
    snapshots: Array.from(snapshots.values()).sort((a, b) => a.index - b.index),
  };
}

function getGitInfo() {
  try {
    const branch = execSync('git rev-parse --abbrev-ref HEAD', { cwd: REPO_ROOT }).toString().trim();
    const commit = execSync('git rev-parse HEAD', { cwd: REPO_ROOT }).toString().trim();
    return { branch, commit };
  } catch {
    return { branch: 'local', commit: '00000000' };
  }
}

function getAwayPackages() {
  const pkgPath = path.join(REPO_ROOT, 'package.json');
  const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
  const deps = pkg.dependencies || {};
  const out = {};
  for (const [k, v] of Object.entries(deps)) {
    if (k.startsWith('@awayfl/') || k.startsWith('@awayjs/')) {
      out[k] = String(v).replace(/^[\^~]/, '');
    }
  }
  return out;
}

function exportRealData(outDir) {
  fs.rmSync(outDir, { recursive: true, force: true });
  fs.mkdirSync(path.join(outDir, 'tests'), { recursive: true });

  const serverConfig = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, 'viewer.config.json'), 'utf8'));
  const defaultSettings = serverConfig.defaultSettings || {
    onlyTraces: true,
    snapShotFrames: 0,
    stopRecAfterFrame: 10,
  };

  const srcTestsDir = path.join(REPO_ROOT, 'src', 'tests');
  const testsRootDir = path.join(REPO_ROOT, 'tests');
  const swfFiles = walkSwfs(srcTestsDir, srcTestsDir);

  const swfs = [];
  const tests = [];
  const summary = emptyCounts();
  const byCategory = {};
  const byTag = {};
  const byAsVersion = { '2': emptyCounts(), '3': emptyCounts() };

  for (const swfFile of swfFiles) {
    const name = swfFile.id;

    const headerInfo = parseSwfHeader(swfFile.fullPath);
    const swfTestDir = path.join(testsRootDir, swfFile.id);
    const settingsPath = path.join(swfTestDir, 'settings.json');
    const localSettings = fs.existsSync(settingsPath)
      ? unwrapSettings(JSON.parse(fs.readFileSync(settingsPath, 'utf8')))
      : {};
    const mergedSettings = { ...defaultSettings, ...localSettings };
    // tags come only from settings.json; never fall back to a folder/category name
    const effectiveTags = normalizeTags(mergedSettings.tags);

    const swfCounts = emptyCounts();
    const swfTestIds = [];
    const preview = `player/index.html?swf=${encodeURIComponent(swfFile.id)}`;
    const activeBaseline = pickActiveBaseline(swfTestDir, mergedSettings);

    if (fs.existsSync(swfTestDir)) {
      for (const entryName of fs.readdirSync(swfTestDir).sort()) {
        const testDir = path.join(swfTestDir, entryName);
        const recPath = path.join(testDir, 'recordetData.json');
        if (!fs.lstatSync(testDir).isDirectory() || !fs.existsSync(recPath)) continue;

        const rec = JSON.parse(fs.readFileSync(recPath, 'utf8'));
        const tdPath = path.join(testDir, 'testData.json');
        const td = fs.existsSync(tdPath) ? JSON.parse(fs.readFileSync(tdPath, 'utf8')) : null;

        const testId = `${swfFile.id}/${entryName}`;
        swfTestIds.push(testId);

        let status = 'untested';
        if (td) {
          status = td.result === 'success' ? 'passed' : 'failed';
        }

        const relDetail = `data/tests/${testId}.json`;
        const relAssetPrefix = `data/tests/${testId}`;
        const outDetailPath = path.join(outDir, 'tests', `${testId}.json`);
        const outAssetDir = path.join(outDir, 'tests', testId);

        const recFrames = rec.frames || [];
        const testFrames = td?.frames;
        const { frames, snapshots } = buildFrameDiffs(
          recFrames,
          testFrames,
          relAssetPrefix,
          testDir,
          outAssetDir
        );

        const asVersion = headerInfo?.asVersion ?? rec.swfInfos?.asVersion ?? null;
        const recSettings = unwrapSettings(rec.settings);
        const recordedWith = rec.player === 'flashplayer' ? 'flashplayer' : 'awayfl';

        const testEntry = {
          id: testId,
          swfId: swfFile.id,
          name: entryName,
          category: '',
          recordedWith,
          tags: effectiveTags,
          status,
          ...(td?.message ? { message: td.message } : {}),
          asVersion,
          onlyTraces: Boolean(recSettings.onlyTraces ?? mergedSettings.onlyTraces),
          frames: {
            recorded: recFrames.length,
            tested: testFrames ? testFrames.length : null,
          },
          snapshots: {
            total: snapshots.length,
            failed: snapshots.filter((s) => s.status === 'failed').length,
          },
          ...(rec.date ? { recordedAt: rec.date } : {}),
          ...(td?.date ? { testedAt: td.date } : {}),
          ...(td?.duration != null ? { durationMs: td.duration } : {}),
          detail: relDetail,
          preview,
        };

        tests.push(testEntry);
        addCount(swfCounts, status);
        addCount(summary, status);


        for (const tg of effectiveTags) {
          if (!byTag[tg]) byTag[tg] = emptyCounts();
          addCount(byTag[tg], status);
        }

        if (asVersion === 2 || asVersion === 3) {
          addCount(byAsVersion[String(asVersion)], status);
        }

        const detail = {
          schemaVersion: 1,
          id: testId,
          swfId: swfFile.id,
          status,
          ...(td?.message ? { message: td.message } : {}),
          settings: { ...mergedSettings, ...recSettings },
          recorded: {
            player: rec.player || 'unknown',
            date: rec.date || '—',
            durationMs: rec.duration ?? 0,
            swfInfos: rec.swfInfos ?? null,
          },
          tested: td
            ? {
                player: td.player || 'awayflplayer',
                date: td.date || '—',
                durationMs: td.duration ?? 0,
                swfInfos: td.swfInfos ?? null,
              }
            : null,
          swfInfos: {
            recorded: rec.swfInfos ?? null,
            tested: td?.swfInfos ?? null,
            header: headerInfo,
          },
          frames,
          snapshots,
          preview,
        };

        fs.mkdirSync(path.dirname(outDetailPath), { recursive: true });
        fs.writeFileSync(outDetailPath, JSON.stringify(detail));
      }
    }


    swfs.push({
      id: swfFile.id,
      name,
      category: '',
      swf: `player/assets/${swfFile.id}.swf`,
      swfBytes: swfFile.size,
      meta: {
        asVersion: headerInfo?.asVersion ?? null,
        swfVersion: headerInfo?.swfVersion ?? null,
        frameRate: headerInfo?.frameRate ?? null,
        width: headerInfo?.width ?? null,
        height: headerInfo?.height ?? null,
        source: headerInfo ? 'swfHeader' : 'recorded',
      },
      settings: mergedSettings,
      tests: swfTestIds,
      tags: effectiveTags,
      activeBaseline,
      preview,
      counts: swfCounts,
    });
  }

  const git = getGitInfo();
  const manifest = {
    schemaVersion: 1,
    generatedAt: new Date().toISOString(),
    run: {
      id: 'local-sample',
      branch: git.branch,
      commit: git.commit,
      trigger: 'manual',
      packages: getAwayPackages(),
    },
    summary: {
      ...summary,
      swfs: swfs.length,
      byCategory,
      byTag,
      byAsVersion,
    },
    categories: Object.entries(byCategory)
      .map(([catPath, counts]) => ({
        path: catPath,
        name: catPath.split('/').pop() || catPath,
        counts,
      }))
      .sort((a, b) => a.path.localeCompare(b.path)),
    tags: Object.entries(byTag)
      .map(([name, counts]) => ({ name, counts }))
      .sort((a, b) => b.counts.total - a.counts.total || a.name.localeCompare(b.name)),
    swfs,
    tests,
    player: { url: 'player/index.html' },
  };

  fs.writeFileSync(path.join(outDir, 'manifest.json'), JSON.stringify(manifest));
  console.log(`Exported ${swfs.length} SWFs, ${tests.length} tests to ${outDir}`);
}

function exportSyntheticData(outDir, count) {
  fs.rmSync(outDir, { recursive: true, force: true });
  fs.mkdirSync(path.join(outDir, 'tests'), { recursive: true });

  const categories = [
    'shapes',
    'lines',
    'bitmaps',
    'filters',
    'filters/glow',
    'blendmodes',
    'timeline_playhead',
    'mouse_touch_handling',
    'order_of_execution',
    'text',
    'ui_components',
    'events',
    'geom',
  ];

  const tagPool = [
    'shapes',
    'lines',
    'bitmaps',
    'filters',
    'blendmodes',
    'timeline_playhead',
    'mouse_touch_handling',
    'order_of_execution',
    'text',
    'ui_components',
    'events',
    'geom',
  ];

  const statuses = ['passed', 'passed', 'passed', 'passed', 'passed', 'passed', 'passed', 'failed', 'error', 'untested'];
  const swfs = [];
  const tests = [];
  const summary = emptyCounts();
  const byCategory = {};
  const byTag = {};
  const byAsVersion = { '2': emptyCounts(), '3': emptyCounts() };

  // Write one shared sample detail file for synthetic inspection
  const sampleDetailRel = 'data/tests/synthetic_sample.json';
  const sampleDetail = {
    schemaVersion: 1,
    id: 'Synthetic_0/AwayFL_0',
    swfId: 'Synthetic_0',
    status: 'failed',
    message: 'messages 1 for frame 2 does not match',
    settings: { onlyTraces: false, snapShotFrames: 0, stopRecAfterFrame: 30, tags: ['shapes', 'lines'] },
    recorded: {
      player: 'flashplayer',
      date: '2026-12-18T02:00:00Z',
      durationMs: 412,
      swfInfos: { frameRate: 24, swfVersion: 15, asVersion: 3, width: 550, height: 400 },
    },
    tested: {
      player: 'awayflplayer',
      date: '2026-12-18T02:15:00Z',
      durationMs: 388,
      swfInfos: { frameRate: 24, swfVersion: 15, asVersion: 3, width: 550, height: 400 },
    },
    swfInfos: {
      recorded: { frameRate: 24, swfVersion: 15, asVersion: 3, width: 550, height: 400 },
      tested: { frameRate: 24, swfVersion: 15, asVersion: 3, width: 550, height: 400 },
      header: { frameRate: 24, swfVersion: 15, asVersion: 3, width: 550, height: 400 },
    },
    frames: Array.from({ length: 40 }, (_, i) => ({
      recordedFrameIdx: i,
      testedFrameIdx: i,
      match: i !== 2,
      messages: [
        { recorded: `Frame ${i} begin`, tested: `Frame ${i} begin`, match: true },
        {
          recorded: `Value=${i * 10}`,
          tested: i === 2 ? `Value=21 (drift)` : `Value=${i * 10}`,
          match: i !== 2,
        },
      ],
    })),
    snapshots: [],
    preview: 'player/index.html?swf=SimpleShapes',
  };
  fs.writeFileSync(path.join(outDir, 'tests', 'synthetic_sample.json'), JSON.stringify(sampleDetail));

  for (let i = 0; i < count; i++) {
    const category = categories[i % categories.length];
    const swfName = `TestCase_${String(i).padStart(4, '0')}`;
    const swfId = swfName;
    const testName = i % 3 === 0 ? 'FP_0' : 'AwayFL_0';
    const testId = `${swfId}/${testName}`;
    const status = statuses[i % statuses.length];
    const asVersion = i % 3 === 0 ? 2 : 3;
    const primaryTag = category.split('/')[0];
    const secondaryTag = tagPool[(i + 3) % tagPool.length];
    const itemTags = primaryTag === secondaryTag ? [primaryTag] : [primaryTag, secondaryTag];

    const swfCounts = emptyCounts();
    addCount(swfCounts, status);
    addCount(summary, status);

    
    for (const tg of itemTags) {
      if (!byTag[tg]) byTag[tg] = emptyCounts();
      addCount(byTag[tg], status);
    }
    addCount(byAsVersion[String(asVersion)], status);

    swfs.push({
      id: swfId,
      name: swfName,
      category: '',
      swf: `player/assets/${swfId}.swf`,
      swfBytes: 4096 + (i % 50) * 1024,
      meta: { asVersion, swfVersion: asVersion === 3 ? 32 : 15, frameRate: 24, width: 550, height: 400, source: 'swfHeader' },
      settings: { onlyTraces: true, snapShotFrames: 0, stopRecAfterFrame: 10, tags: itemTags },
      tests: [testId],
      tags: itemTags,
      preview: `player/index.html?swf=${encodeURIComponent(swfId)}`,
      counts: swfCounts,
    });

    tests.push({
      id: testId,
      swfId,
      name: testName,
      category: '',
      recordedWith: i % 3 === 0 ? 'flashplayer' : 'awayfl',
      tags: itemTags,
      status,
      ...(status === 'failed' ? { message: `messages 1 for frame ${i % 10} does not match` } : {}),
      ...(status === 'error' ? { message: 'Timed out waiting for AWAYFLTEST END (30000ms)' } : {}),
      asVersion,
      onlyTraces: i % 4 !== 0,
      frames: { recorded: 10 + (i % 30), tested: status === 'untested' ? null : 10 + (i % 30) },
      snapshots: { total: i % 4 === 0 ? 2 : 0, failed: status === 'failed' && i % 4 === 0 ? 1 : 0 },
      durationMs: 120 + (i % 900),
      detail: sampleDetailRel,
      preview: `player/index.html?swf=${encodeURIComponent(swfId)}`,
    });
  }

  const git = getGitInfo();
  const manifest = {
    schemaVersion: 1,
    generatedAt: new Date().toISOString(),
    run: {
      id: `stress-${count}`,
      branch: git.branch,
      commit: git.commit,
      trigger: 'manual',
      durationMs: 184200,
      packages: getAwayPackages(),
    },
    summary: {
      ...summary,
      swfs: swfs.length,
      byCategory,
      byTag,
      byAsVersion,
    },
    categories: Object.entries(byCategory)
      .map(([catPath, counts]) => ({
        path: catPath,
        name: catPath.split('/').pop() || catPath,
        counts,
      }))
      .sort((a, b) => a.path.localeCompare(b.path)),
    tags: Object.entries(byTag)
      .map(([name, counts]) => ({ name, counts }))
      .sort((a, b) => b.counts.total - a.counts.total || a.name.localeCompare(b.name)),
    swfs,
    tests,
    player: { url: 'player/index.html' },
  };

  fs.writeFileSync(path.join(outDir, 'manifest.json'), JSON.stringify(manifest));
  console.log(`Exported synthetic stress dataset: ${swfs.length} SWFs, ${tests.length} tests to ${outDir}`);
}

const args = parseArgs(process.argv);
if (args.synthetic > 0) {
  exportSyntheticData(args.out, args.synthetic);
} else {
  exportRealData(args.out);
}
