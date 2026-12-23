const fs = require('fs');
const path = require('path');
const { getActiveBaseline } = require('./baseline');

//todo: this will not work when using testsuite in another project:
const TestConfig = require('../viewer.config.json');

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
			});
		});
	}
};

module.exports = runTestsOnFolder;
