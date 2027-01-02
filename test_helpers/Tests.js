const fs = require('fs');
const path = require('path');
const { getActiveBaseline } = require('./baseline');

//todo: this will not work when using testsuite in another project:
const TestConfig = require('../server.config.json');

function loadTestResults(testData) {
	var targetPath = path.join(testData.targetPath, "testData.json");
	if (!fs.existsSync(targetPath)) {
		expect(false).toBeTruthy();
		return;
	}
	let rawdata = fs.readFileSync(targetPath);
	testData.testData = JSON.parse(rawdata);
}

function isEndMessage(message) {
	if (message.type().toUpperCase() != "LOG") {
		return false;
	}
	const text = message.text();
	// if browser outputs "AWAYFLTEST END", the test is done
	return text == "AWAYFLTEST END" ||
		text == "%cAVM1 trace: %c AWAYFLTEST END  color: #054996 background: #eee; color: #054996";
}

function readSettings(testDir) {
	const settingsPath = path.join(testDir, "settings.json");
	if (!fs.existsSync(settingsPath)) return {};
	try {
		return JSON.parse(fs.readFileSync(settingsPath, "utf-8"));
	} catch (e) {
		return {};
	}
}

async function readStrokeTiming() {
	for (const frame of page.frames()) {
		try {
			const timing = await frame.evaluate(() => window.getStrokeTiming ? window.getStrokeTiming() : null);
			if (timing) return timing;
		} catch (e) {
			// A frame may have navigated; timing is informational.
		}
	}
	return null;
}

let runTestsOnFolder = function (testsRoot) {
	if (!fs.existsSync(testsRoot)) return;
	let entries = fs.readdirSync(testsRoot).sort();
	for (let i = 0; i < entries.length; i++) {
		const name = entries[i];
		if (name.startsWith('.') || name.startsWith('_')) continue;
		const testDir = path.join(testsRoot, name);
		if (!fs.lstatSync(testDir).isDirectory()) continue;

		const settings = readSettings(testDir);
		const baseline = getActiveBaseline(testDir, settings);
		if (!baseline) continue;

		const folderPath = path.join(testDir, baseline);
		const recordetDataPath = path.join(folderPath, "recordetData.json");
		const testData = {
			targetPath: folderPath,
			recordedData: JSON.parse(fs.readFileSync(recordetDataPath, "utf-8")),
		};

		describe(path.join(testsRoot, name, baseline), () => {
			test("run swf and compare output", async () => {
				expect(testData.recordedData.url != null).toBeTruthy();
				expect(testData.recordedData.swf != null).toBeTruthy();
				expect(testData.recordedData.test != null).toBeTruthy();
				const port = process.env.PORT || TestConfig.port;
				const jestPath = process.env.PORT ? `${port}/bin/` : TestConfig.jestPath;
				let url = `http://localhost:${jestPath}${testData.recordedData.url}.html?swf=${testData.recordedData.swf}&test=${baseline}&port=${port}`;
				// listen before loading, so fast tests can not finish unseen
				let onMessage;
				const finished = new Promise((done) => {
					onMessage = (message) => {
						if (isEndMessage(message)) {
							done();
						}
					};
					page.on('console', onMessage);
				});
				try {
					await page.goto(url);
					await finished;
				} finally {
					page.off('console', onMessage);
				}

				loadTestResults(testData);
				expect(testData.testData).toMatchObject({ result: "success" });

				if (name === "StrokeStressTest") {
					const mainPath = path.join(folderPath, "testData.json");
					const mainResult = fs.readFileSync(mainPath);
					const first = await readStrokeTiming();
					if (first) {
						console.log("StrokeStressTest " + first.mode.toUpperCase() + ": " + first.tessellationMs.toFixed(1) + " ms tessellation");
						if (first.supported) {
							let fallback;
							let fallbackDone;
							const fallbackFinished = new Promise((done) => { fallbackDone = done; });
							const listener = (message) => {
								if (isEndMessage(message)) fallbackDone();
							};
							page.on("console", listener);
							try {
								await page.goto(url + "&strokeTessellator=ts");
								await fallbackFinished;
								fallback = await readStrokeTiming();
								loadTestResults(testData);
								expect(testData.testData).toMatchObject({ result: "success" });
							} finally {
								page.off("console", listener);
								// Keep the default run's result unless the fallback output failed.
								let failed = false;
								try {
									failed = JSON.parse(fs.readFileSync(mainPath, "utf8")).result !== "success";
								} catch (e) {
									failed = true;
								}
								if (!failed) fs.writeFileSync(mainPath, mainResult);
							}
							if (fallback) {
								console.log("StrokeStressTest " + fallback.mode.toUpperCase() + ": " + fallback.tessellationMs.toFixed(1) + " ms tessellation");
								if (first.mode === "wasm" && fallback.mode === "ts" && first.tessellationMs > 0)
									console.log("StrokeStressTest speed-up: " + (fallback.tessellationMs / first.tessellationMs).toFixed(2) + "x");
							}
						} else {
							console.log("StrokeStressTest: installed graphics has no USE_WASM_STROKES setting; skipped TypeScript fallback run.");
						}
					}
				}
			});
		});
	}
};

module.exports = runTestsOnFolder;
